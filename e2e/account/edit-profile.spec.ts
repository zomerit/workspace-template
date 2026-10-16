import { expect, test, type Page } from '@playwright/test'
import fs from 'fs'
import path from 'path'

// The Account journeys: open Account from the user menu, change the profile, log off. Each test
// signs in as a test user of its own (`?dev-as`), so it never edits the owner's real name and
// none depends on another's data or on the order they run in.

// A project spends its Design stage with no api, and the account lives there.
const hasApi = fs.existsSync(path.resolve(__dirname, '../../api/package.json'))
test.skip(!hasApi, 'The account is kept by the api, which this project does not have yet.')

// The photo is kept by the Files service (RFC 0127). `api/src/services.json` is the file the api
// itself reads, so the journey asks it rather than the page; no file = legacy = on.
function filesOn(): boolean {
  try {
    const raw = fs.readFileSync(path.resolve(__dirname, '../../api/src/services.json'), 'utf8')
    const { services } = JSON.parse(raw) as { services?: string[] }
    return !!services?.includes('files')
  } catch {
    return true
  }
}

// The smallest valid PNG: one transparent pixel.
const PNG = Buffer.from(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==',
  'base64'
)

async function signInAsNewUser(page: Page): Promise<string> {
  const email = `account-${Date.now()}-${Math.floor(Math.random() * 1e6)}@example.test`
  await page.goto(`/?dev-as=${encodeURIComponent(email)}`)
  await expect(page.getByRole('button', { name: 'Account' })).toBeVisible()
  return email
}

async function openAccount(page: Page) {
  await page.getByRole('button', { name: 'Account' }).click()
  await page.getByRole('menuitem', { name: 'Account' }).click()
  const dialog = page.getByRole('dialog', { name: 'Account' })
  await expect(dialog).toBeVisible()
  return dialog
}

test('saves a name and phone number, and keeps them after a reload', async ({ page }) => {
  const email = await signInAsNewUser(page)

  const dialog = await openAccount(page)
  await expect(dialog).toContainText(email)
  await dialog.getByLabel('First name').fill('Ada')
  await dialog.getByLabel('Last name').fill('Lovelace')
  await dialog.getByLabel('Phone').fill('+31 6 1234 5678')
  await dialog.getByRole('button', { name: 'Save' }).click()
  await expect(dialog).toBeHidden()

  // The avatar in the user menu now shows the new initials.
  await expect(page.getByRole('button', { name: 'Account' })).toHaveText('AL')

  await page.reload()
  const reopened = await openAccount(page)
  await expect(reopened.getByLabel('First name')).toHaveValue('Ada')
  await expect(reopened.getByLabel('Last name')).toHaveValue('Lovelace')
  await expect(reopened.getByLabel('Phone')).toHaveValue('+31 6 1234 5678')
})

test('refuses a phone number that is not one, and keeps the dialog open', async ({ page }) => {
  await signInAsNewUser(page)

  const dialog = await openAccount(page)
  await dialog.getByLabel('Phone').fill('call me')
  await dialog.getByRole('button', { name: 'Save' }).click()

  await expect(dialog.getByText('Enter a phone number, e.g. +31 6 1234 5678.')).toBeVisible()
  await expect(dialog).toBeVisible()
})

test('offers no photo while the Files service is off', async ({ page }) => {
  test.skip(filesOn(), 'The Files service is on: the photo journey below covers it.')
  await signInAsNewUser(page)

  const dialog = await openAccount(page)
  await expect(dialog.getByLabel('First name')).toBeVisible()
  await expect(dialog.getByRole('button', { name: 'Add photo' })).toHaveCount(0)
})

test('adds a profile photo and removes it again', async ({ page }) => {
  test.skip(!filesOn(), 'The Files service is off, so there is no photo to change.')
  await signInAsNewUser(page)

  const dialog = await openAccount(page)
  await dialog.getByLabel('Profile photo').setInputFiles({ name: 'me.png', mimeType: 'image/png', buffer: PNG })
  await expect(dialog.getByRole('button', { name: 'Change photo' })).toBeVisible()
  await dialog.getByRole('button', { name: 'Save' }).click()
  await expect(dialog).toBeHidden()

  const withPhoto = await openAccount(page)
  await expect(withPhoto.getByRole('button', { name: 'Change photo' })).toBeVisible()
  await withPhoto.getByRole('button', { name: 'Remove photo' }).click()
  await withPhoto.getByRole('button', { name: 'Save' }).click()
  await expect(withPhoto).toBeHidden()

  const withoutPhoto = await openAccount(page)
  await expect(withoutPhoto.getByRole('button', { name: 'Add photo' })).toBeVisible()
})

test('logs off to the sign-in page', async ({ page }) => {
  await signInAsNewUser(page)

  await page.getByRole('button', { name: 'Account' }).click()
  await page.getByRole('menuitem', { name: 'Log off' }).click()

  // Under dev sign-in (the Build Server, local dev) logging off lands on the test-user page.
  // The real sign-in screen first runs on the Rehearsal Server.
  await expect(page.getByRole('heading', { name: 'Sign in to the Build Server preview' })).toBeVisible()
})
