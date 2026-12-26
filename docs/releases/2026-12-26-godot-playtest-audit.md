# G7.1 Godot playtest audit

26 December 2026 · [dev at #73](https://github.com/24-HUB/poker-game/commit/9467b86d755803e29e5923cc42af22104c0815d5) · local Windows run

**Proceed to G7.2 locally. Keep the friends playtest on hold.** The Godot
client covers the flow from sign-in through final standings. The current tests exercise
room play and purchases through different servers. They cannot show that
two players can earn, spend and retain rewards together in the exported game.

G6 closes at G6.26. [PR #70](https://github.com/24-HUB/poker-game/pull/70)
was open at inspection. Recap details list the largest gain and loss on this
baseline. Opening a hand directly from those rows is outside this baseline.

## What the checks establish

Rows follow [plan section 16](../../plan.md#16-verification-and-delivery-milestones).
A pass covers the setup named in that row. The
[hosted M5 gates](2026-10-19-m5-completion.md#gate-status) remain separate.

| Area | Passed locally | Evidence still needed |
| --- | --- | --- |
| M0 · Sign-in | Demo login and logout at both sizes. Mock HTTP rejection, sign-in, HttpOnly session restore and sign-out. | Two independent accounts entering the same room through real session cookies. Godot offers sign-in. Plan account onboarding and recovery outside that screen. |
| M1 · Private rooms | Desktop created a room and rotated the invite. Mobile joined with a fixture code and claimed control. Both exercised seat retry, reconnect, bot controls and leaving. | Exchange one real invite between isolated browser contexts. Verify rotation invalidates the old code and a second tab loses control after takeover. |
| M2 · Poker | Fixture Socket.IO flows exercised legal actions, retry, result display, history, standings and recap. Native checks covered clocks, eliminated seats and shared dealer/blind roles. | Compare both recipients’ snapshots through a live deal, fold, showdown and next hand. Six rows in standings do not exercise six simultaneous clients. |
| M3 · Tickets | Wallet refresh, reward presentation and recap receipt validation passed with fixtures. | Reconcile a real eligible hand with each wallet, check the daily cap and verify a bot session leaves balances unchanged. |
| M4 · Collection | A disposable NestJS account recovered a committed purchase after a lost reply. Single and ten pulls produced two receipts and matching debits. Ownership and equipment survived reload. | The test seeds the wallet. Earn the balance in play, equip an item, sign in again and verify its next-hand appearance from both seats. |
| M5 · Delivery | Local Worker served matching decoded WASM and pack bytes. Wrangler dry run passed. | Physical phones, hosted same-origin routing, provider recovery drills and real friends acceptance remain open. |

## Regression record

- Godot 4.5.1 import, [table](../../prototype/godot/smoke.gd) and
  [club](../../prototype/godot/club_smoke.gd) headless suites, Web release
  export and preparation passed. Both suites reported zero failures.
- [Demo](../../prototype/web/smoke.mjs) and [room](../../prototype/web/rooms-smoke.mjs)
  Chromium runs passed at 1280×720 and 360×640. Inspected the mobile bet
  controls, best five, six-player standings and recap details. Mobile here
  means emulated touch. The [earlier WebKit errors](../../prototype/web/README.md#hosted-verification)
  still need a device check.
- [Mock auth](../../prototype/web/auth-smoke.mjs) and all eight room and
  purchase bridge tests passed. The room test runs a real Socket.IO server
  with scripted replies. The [purchase test](../../prototype/web/pulls-integration.mjs)
  uses real NestJS and an isolated loopback MongoDB replica set.
- Frozen install and `pnpm check` passed with Node 22.16.0 and pnpm 10.33.0.
  Typechecks, nine restore checks, 499 package tests (21 engine, 19 contracts,
  177 web, 282 server) and production builds passed. No lint script is configured.
- The [workspace CI workflow](../../.github/workflows/ci.yml) does not run
  these Godot checks. Keep running the [Web instructions](../../prototype/web/README.md#build-and-test)
  and [purchase integration](../../prototype/web/README.md#local-purchase-integration-test)
  on candidate builds. This audit did not repeat the separate Next.js browser
  suite, encrypted backup rehearsal or hosted tests.

## G7.2 acceptance sequence

1. Serve the fresh export on loopback. Enable both [same-origin flags](../../prototype/web/README.md#private-rooms)
   only in the local harness. Forward HTTP and Socket.IO upgrades to the
   same NestJS instance. The [preview Worker](../../prototype/web/worker.mjs)
   only handles the engine download alongside static assets. The purchase
   proxy forwards HTTP only.
2. Use disposable accounts in separate browser contexts. Exercise invite,
   seats and control as above. Play consecutive hands, check private-card
   isolation and chip conservation, then end the session and compare
   history and standings. Repeat with six seats. Record counts and outcomes
   without storing tokens, raw sessions or private cards.
3. Complete the ticket and equipment checks above. Record any unexercised
   boundary explicitly. Fail on leaked cards, unauthorized actions, lost
   balances or duplicate debits. Clean up the disposable database and clients.
4. Carry device performance into G7.3 and network interruption and restart
   drills into G7.4. G7.5 prepares hosted play. G7.6 collects feedback after
   hosted prerequisites and authorization. No deployment is part of this audit.
