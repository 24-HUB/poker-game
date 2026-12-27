import { a1Signup } from '../src/modules/identity/a1Signup';

const email = 'probe+test@example.com';
const start = '2026-12-27T03:00:00Z';
const env = { A1_SIGNUP_EMAIL: email, A1_SIGNUP_START_UTC: start };
const now = Date.parse(start);

it('limits the exception to one address for 90 minutes across restarts', () => {
  const probe = a1Signup(env, true);
  expect(probe.active(now - 1)).toBe(false);
  expect(probe.allows(email.toUpperCase(), now)).toBe(true);
  expect(probe.allows('probe@example.com', now)).toBe(false);
  expect(probe.allows(email, now + 90 * 60_000 - 1)).toBe(true);
  expect(a1Signup(env, true).allows(email, now + 90 * 60_000)).toBe(false);
});

it('requires verification and valid explicit configuration', () => {
  expect(a1Signup(env, false).active(now)).toBe(false);
  for (const config of [{}, { ...env, A1_SIGNUP_EMAIL: '*' }, { ...env, A1_SIGNUP_START_UTC: '2026-12-27' }]) {
    expect(a1Signup(config, true).active(now)).toBe(false);
  }
});
