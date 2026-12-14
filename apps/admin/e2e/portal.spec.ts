import { expect, test } from '@playwright/test';

// ADMIN_E2E_BASE_URL points to the Worker origin. Intercept all mail requests,
// including in a release smoke test, so tests never send an email.
test.skip(
  process.env.STUDIO_PORTAL_TEST !== '1' || !process.env.ADMIN_E2E_BASE_URL,
  'Requires the path-mounted portal Worker',
);

test('Studio protects account data and offers email and password sign-in on a phone', async ({
  page,
}) => {
  await page.setViewportSize({ width: 390, height: 844 });
  const adminCalls: string[] = [];
  page.on('request', (request) => {
    if (new URL(request.url()).pathname.startsWith('/v1/admin/')) adminCalls.push(request.method());
  });
  await page.route('**/auth/v1/otp**', async (route) => {
    await route.fulfill({ status: 200, json: {} });
  });
  const res = await page.goto('/admin');
  expect(res?.ok()).toBe(true);
  expect(res?.headers()['cache-control']).toContain('no-store');
  await expect(page.getByRole('heading', { name: 'LangQuest Studio' })).toBeVisible();
  await page.getByRole('button', { name: 'Use a password' }).click();
  await expect(page.getByLabel('Password')).toBeVisible();
  await page.getByRole('button', { name: 'Use an email link' }).click();
  await page.getByLabel('Email', { exact: true }).fill('staff@example.test');
  const pending = page.waitForRequest(
    (req) => req.method() === 'POST' && new URL(req.url()).pathname === '/auth/v1/otp',
  );
  await page.getByRole('button', { name: 'Email me a sign-in link' }).click();
  const otp = await pending;
  expect(otp.postDataJSON()).toMatchObject({ create_user: false, code_challenge_method: 's256' });
  expect(new URL(otp.url()).searchParams.get('redirect_to')).toBe(
    new URL('/admin/', page.url()).href,
  );
  await expect(page.getByText(/If your account exists/)).toBeVisible();
  await page.getByRole('button', { name: 'FR', exact: true }).click();
  await expect(page.getByRole('button', { name: 'Recevoir un lien de connexion' })).toBeVisible();
  expect(await page.evaluate(() => document.body.scrollWidth <= innerWidth)).toBe(true);
  expect(adminCalls).toHaveLength(0);
});
