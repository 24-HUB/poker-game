import { createRequire } from 'node:module';
import { resolve } from 'node:path';
import { HOSTED_ORIGIN } from './pull-response-loss.mjs';

const client = createRequire(resolve('package.json')).resolve('socket.io-client/dist/socket.io.js');
const fixtureOrigin = 'http://127.0.0.1:3100';

// This handle stays in the original document. No cookies, socket identifiers,
// account identifiers or frame contents are copied into the operator report.
async function openProbe({ origin, name }) {
  if (location.origin !== origin) throw new Error();
  const me = () => fetch('/api/me', { cache: 'no-store', redirect: 'error', signal: AbortSignal.timeout(15000) });
  const response = await me();
  const identity = response.ok && (await response.json()).data;
  if (!identity?.accountId || identity.displayName !== name) throw new Error();
  const socket = window.io(origin, {
    path: '/socket.io', transports: ['websocket'], withCredentials: true,
    autoConnect: false, forceNew: true, reconnection: false,
  });
  const check = () => socket.timeout(10000).emitWithAck('connection:check', {});
  try {
    await new Promise((resolve, reject) => {
      const timer = setTimeout(reject, 15000);
      socket.once('connection:ready', () => { clearTimeout(timer); resolve(); });
      socket.once('connect_error', () => { clearTimeout(timer); reject(); });
      socket.connect();
    });
    const id = socket.id;
    const before = await check();
    if (!id || before?.error !== null || before.data?.accountId !== identity.accountId) throw new Error();
    return {
      close: () => socket.close(),
      async finish() {
        // A disconnect after the rejection is expected. Check continuity
        // immediately before sending, and require an explicit rejection.
        if (!socket.connected || socket.id !== id) return 'connection-lost';
        const after = await check();
        if (after?.data?.accountId) return 'socket-still-authorized';
        if (after?.error?.code !== 'UNAUTHENTICATED') return 'unexpected-ack';
        const http = await me();
        if (http.ok) return 'http-still-authorized';
        if (http.status !== 401 || (await http.json()).error?.code !== 'UNAUTHENTICATED') return 'unexpected-http';
        return 'revoked';
      },
    };
  } catch {
    socket.close();
    throw new Error();
  }
}

export async function observeRevocation(page, { alias, mode, onReady }) {
  const origin = mode === 'hosted' ? HOSTED_ORIGIN : mode === 'fixture' ? fixtureOrigin : null;
  if (!origin || !['C', 'D'].includes(alias) || new URL(page.url()).origin !== origin) return 'target-rejected';
  let probe, recovery;
  try {
    await page.addScriptTag({ path: client });
    probe = await page.evaluateHandle(openProbe, { origin, name: 'Verification Probe ' + alias });
    recovery = await page.context().browser().newContext({ serviceWorkers: 'block', acceptDownloads: false });
    const reset = await recovery.newPage();
    const url = origin + '/reset-password';
    await reset.goto(url);
    if (reset.url() !== url) return 'target-rejected';
    const completed = reset.waitForResponse(response =>
      response.url() === origin + '/api/auth/email-otp/reset-password' && response.request().method() === 'POST',
    { timeout: mode === 'hosted' ? 600000 : 30000 });
    completed.catch(() => {});
    await onReady(reset);
    const response = await completed;
    if (reset.url() !== url || response.status() !== 200) return 'reset-unconfirmed';
    await reset.getByRole('dialog').getByText('Password changed. All previous sessions have been signed out.', {
      exact: true,
    }).waitFor({ timeout: 10000 });
    return await probe.evaluate(handle => handle.finish()).catch(() => 'observation-incomplete');
  } catch (error) {
    if (mode === 'fixture' && probe) throw error;
    return probe ? 'observation-incomplete' : 'baseline-unconfirmed';
  } finally {
    await probe?.evaluate(handle => { handle.close(); }).catch(() => {});
    await probe?.dispose().catch(() => {});
    await recovery?.close().catch(() => {});
  }
}
