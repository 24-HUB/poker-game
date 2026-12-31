import { expect, test } from '@playwright/test';
import { observeRevocation } from '../../scripts/operators/socket-revocation.mjs';
import { createAccountThroughNativeApi, prepareFixtureClient, readAccountEmail } from './support/accounts';

for (const reload of [false, true]) {
  const title = reload ? 'losing the original document makes the reset inconclusive'
    : 'the original socket rejects a protected event after an isolated reset';
  test(title, async ({ page }) => {
    test.setTimeout(90000);
    const email = 'socket-' + crypto.randomUUID() + '@example.com';
    await createAccountThroughNativeApi(page.context(), { displayName: 'Verification Probe C', email });
    await page.goto('/collection');
    await expect(page.getByRole('button', { name: 'Sign out' })).toBeVisible();
    let opened = false;
    const unexpected = () => { opened = true; throw new Error(); };
    expect(await observeRevocation(page, { mode: 'hosted', alias: 'C', onReady: unexpected })).toBe('target-rejected');
    expect(await observeRevocation(page, { mode: 'fixture', alias: 'D', onReady: unexpected })).toBe('baseline-unconfirmed');
    expect(opened).toBe(false);

    const result = await observeRevocation(page, {
      mode: 'fixture', alias: 'C',
      async onReady(reset) {
        reset.setDefaultTimeout(10000);
        await prepareFixtureClient(reset.context());
        expect((await reset.context().request.get('http://127.0.0.1:3100/api/me')).status()).toBe(401);
        await reset.getByLabel('Email', { exact: true }).fill(email);
        await reset.getByRole('button', { name: 'Send reset code' }).click();
        await expect(reset.getByLabel('Email code')).toBeVisible();
        await reset.getByLabel('Email code').fill(await readAccountEmail(page.context(), email, 'reset'));
        await reset.getByLabel('New password', { exact: true }).fill('changed-fixture-password');
        await reset.getByLabel('Confirm new password').fill('changed-fixture-password');
        if (reload) await page.reload();
        await reset.getByRole('button', { name: 'Change password' }).click();
        await expect(reset.getByRole('dialog')).toBeVisible();
      },
    });
    expect(result).toBe(reload ? 'observation-incomplete' : 'revoked');
    expect((await page.context().request.get('/api/me')).status()).toBe(401);
  });
}
