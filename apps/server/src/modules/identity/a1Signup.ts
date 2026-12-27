import { z } from 'zod';

const windowMs = 90 * 60_000;

// Absolute UTC time keeps a cold start or redeploy from extending admission.
export function a1Signup(env: NodeJS.ProcessEnv, verificationRequired: boolean) {
  const email = z.email().safeParse(env.A1_SIGNUP_EMAIL?.trim().toLowerCase());
  const start = z.iso.datetime().safeParse(env.A1_SIGNUP_START_UTC);
  const startMs = start.success ? Date.parse(start.data) : NaN;
  const address = verificationRequired && email.success ? email.data : undefined;
  function active(now: number) {
    return address !== undefined && now >= startMs && now < startMs + windowMs;
  }
  return {
    active,
    allows(value: unknown, now: number) {
      return active(now) && typeof value === 'string' && value.trim().toLowerCase() === address;
    },
  };
}
