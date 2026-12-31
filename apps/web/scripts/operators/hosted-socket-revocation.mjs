import { createInterface } from 'node:readline/promises';
import { chromium } from '@playwright/test';
import { HOSTED_ORIGIN } from './pull-response-loss.mjs';
import { observeRevocation } from './socket-revocation.mjs';

// Human-operated only. Never request an email or submit credentials from here.
async function main() {
  if (!process.stdin.isTTY || process.argv.length !== 2 || process.env.DEBUG || process.env.PWDEBUG) {
    throw new Error();
  }
  const terminal = createInterface({ input: process.stdin, output: process.stdout });
  let browser;
  try {
    console.log('Separate hosted reset approval required for ' + HOSTED_ORIGIN);
    const alias = await terminal.question('Approved probe (C or D): ');
    if (!['C', 'D'].includes(alias)) throw new Error();
    const phrase = 'OBSERVE RESET ' + alias;
    if (await terminal.question('Type ' + phrase + ' to proceed: ') !== phrase) throw new Error();
    browser = await chromium.launch({ headless: false });
    const context = await browser.newContext({ serviceWorkers: 'block', acceptDownloads: false });
    const page = await context.newPage();
    await page.goto(HOSTED_ORIGIN + '/collection');
    await terminal.question('Sign in privately as Probe ' + alias + '. When signed in press Enter here. Leave this page open. ');
    const result = await observeRevocation(page, {
      mode: 'hosted', alias,
      onReady() {
        console.log('Original socket authorized. Use only the new window to reset Probe ' + alias + ' once within 10 minutes.');
      },
    });
    console.log(JSON.stringify({ alias, result }));
    if (result !== 'revoked') process.exitCode = 1;
    await terminal.question('If still signed in, sign out in the original window. Press Enter to close. ');
  } finally {
    terminal.close();
    await browser?.close();
  }
}

main().catch(() => { console.error('OBSERVATION_BLOCKED'); process.exitCode = 1; });
