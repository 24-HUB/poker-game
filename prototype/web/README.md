# Looking Glass Club web preview

This isolated Worker serves the Godot sign-in demo, lobby and scripted table. It has no custom routes,
API bindings, account data or connection to the live application. The web
client uses the single-threaded Compatibility renderer and needs WebGL 2.

The [G7.1 playtest audit](../../docs/releases/2026-12-26-godot-playtest-audit.md)
records the baseline before the [local multiplayer test](#local-multiplayer-test).

## Build and test

Use Godot 4.5.1 with matching export templates, Node 22.16 and pnpm 10.33.0.
From the repository root in PowerShell, with Godot on PATH, run

```powershell
pnpm install --frozen-lockfile
pnpm --dir apps/web exec playwright install chromium webkit
New-Item -ItemType Directory -Force prototype/web/dist
node prototype/web/stage-cosmetics.mjs
godot --headless --path prototype/godot --import
godot --headless --path prototype/godot --script res://smoke.gd
godot --headless --path prototype/godot --script res://club_smoke.gd
godot --headless --path prototype/godot --export-release Web
node prototype/web/prepare.mjs
pnpm --dir apps/web exec wrangler dev --local --config ../../prototype/web/wrangler.jsonc --port 8791
```

Stop if any step fails or Godot reports script errors. Check for zero
failures in both headless suites. In another terminal at the repository root run

```powershell
node prototype/web/smoke.mjs
node prototype/web/mobile-smoke.mjs
node prototype/web/auth-smoke.mjs
node prototype/web/pulls.test.mjs
node prototype/web/rooms.test.mjs
pnpm --filter @poker/contracts build
node prototype/web/rooms-smoke.mjs
pnpm --dir apps/web exec wrangler deploy --dry-run --config ../../prototype/web/wrangler.jsonc
```

The smoke test compares the decoded WASM and game pack against the local
build. It signs in with the sample account, enters practice, steps the bet,
raises, replays and signs out using mouse and emulated touch. Inspect screenshots in
`prototype/web/dist`. The control timing includes browser polling and the
initial deal takes another 1.3 seconds. Local timing cannot predict network
performance or physical phone compatibility.

### Mobile checks

With the local preview running on port 8791, `mobile-smoke.mjs` uses
Playwright's iPhone 13 (WebKit) and Pixel 5 (Chromium) profiles. It checks
the displayed controls during a portrait deal, a landscape call and a
return to portrait for replay and sign-out. An invisible canvas, a missed
tap or a WebGL error fails the run. Inspect the portrait and landscape
screenshots in `prototype/web/dist`.

The test reports milliseconds to the first visible sign-in action,
CSS and drawing dimensions, device pixel ratio and a two-second sample
of browser animation callbacks during play. The p95 is the 95th percentile
gap between callbacks in milliseconds. These timings include local machine
load and browser emulation. They cannot establish GPU frame rate on a phone.

The prepared page limits high-density touch rendering to 2× per axis.
Mobile WebKit uses antialiasing and a fixed square drawing buffer with a
pixel budget equivalent to at most 1.5× per axis at startup. Resizing the
WebGL buffer made the table disappear in Playwright WebKit on Windows.
Godot instead tracks the displayed canvas dimensions so touches follow
the layout through rotation. This trades some sharpness for fewer pixels.

Before mobile sign-off, repeat on physical iOS Safari and Android Chrome.
Record the device, OS, browser, network and cold load time. Check keyboard
entry, tap targets near screen edges, rotation during a hand, background
and resume, and a second hand without a reload. Keep private cards,
invites and credentials out of the record.

## Session integration

By default the demo uses local sample values and sends no API requests.
Only a host serving the existing authenticated API on the same origin should
set `data-club-auth="same-origin"` on the exported HTML root. This switches
the client to `GET /api/me`, `POST /api/auth/sign-in/email` and
`POST /api/auth/sign-out`. The browser manages the HttpOnly cookie.
The isolated Worker has no API proxy. The auth smoke test sets the attribute
in Playwright and intercepts all API requests with local fixtures to verify
rejection, sign-in, cookie restoration after reload and sign-out.
With only this attribute, rooms still use the local practice flow.

## Tickets

Choose **Tickets** in the signed-in lobby before joining a room. The
wallet shows the spendable balance, tickets earned on the displayed UTC
date, the daily limit and the remaining allowance. **Refresh** reads
`GET /api/wallet` again and checks `/api/me` before displaying the result.
Opening the wallet can initialize a new zero balance. If a read fails
or the account changes, the wallet offers **Retry**.

In a completed standard hand, take at least one manual action to earn
one ticket. Folding counts. Finishing with a net chip gain earns one
extra ticket. Participation takes priority when only one ticket remains
under the daily limit. Spending tickets never resets the allowance.
Practice hands earn no tickets.

The live table shows the signed-in player's grant from the current
hand receipt. A missing receipt leaves the reward unconfirmed. The
client never calculates a grant from the winner or updates the wallet
from a socket message. Reopen Tickets for the latest balance.

## Collection

Choose **Collection** in the signed-in lobby, including the online lobby
before joining a room. Each visit reads `GET /api/wallet` and follows
`GET /api/collection?after=…` from the first page (no cursor) to the last.
The wallet read can initialize a new zero balance. The list shows owned
artwork, names, types and rarities, four at a time. Equipped names come from the
inventory and the two selections included in the collection response.
A null avatar uses Alice and a null card back uses Club default.

An incomplete read offers **Retry**. Returning to the lobby or signing
out discards the visit. The client rechecks `/api/me` before displaying
the results. Reopen Collection to refresh. The standalone demo stays
offline with sample labels and has no equipment controls.

Choose **Equip** next to an owned item or **Default** beside the current
avatar or card back. Changes apply next hand. The game checks the account,
then sends the item ID (null for a default) and the displayed slot’s
revision to `PUT /api/equipment/:slot`. Other equipment buttons are locked
while saving. A conflict or interrupted reply refreshes the collection.
Review the current selection before choosing again. The game never retries
a write automatically. No tickets are spent.

## Cosmetic pulls

Choose **Cosmetic pulls** from the signed-in lobby before joining a room.
Review the current banner, prices, odds and guarantees. Opening 1 or 10
spends earned tickets immediately. Once the server confirms the receipt,
the first item appears with its name, rarity and new or duplicate status.
For ten pulls, select any thumbnail to inspect it in the original order.
Reviewing a result never submits another purchase. Reduced motion skips
the entrance animation. If artwork is missing, the receipt remains readable
and the affected thumbnail shows its draw number.
Duplicates grant no extra item or refund. **Continue** acknowledges the
receipt and refreshes the balance. Visit Collection to equip new items.

Before importing the Godot project, run the staging step in the build
instructions to copy the existing catalogue SVGs and generate the local
texture lookup. The game resolves artwork by item ID and slot. Receipt
and inventory URLs never trigger network requests.

The Web export reads `/api/banner` and `/api/wallet` and checks `/api/me`.
It saves the request ID, banner version and count in account-specific
session storage before posting to `/api/pulls`. If the reply is lost,
keep the same tab open. Reopen Cosmetic pulls and choose **Recover pull**.
This checks `GET /api/pulls/:requestId` and resubmits the same purchase
only if the server explicitly reports a missing receipt. Recovery can
therefore spend tickets if the first attempt never reached the server.
Closing the tab or clearing storage can lose the recovery ID.
Unavailable or invalid storage blocks new purchases. The offline demo
has no purchase controls.

### Local purchase integration test

With the prepared Web build above and the repository's disposable test
replica set running on loopback port 27018, run these from the root.

```powershell
pnpm build:server
node prototype/web/pulls-integration.mjs
```

The test creates a random test database, publishes the catalogue there
and seeds a new player's wallet for one single and one ten-pull. Chromium
loses the first committed response, reloads the game and recovers the
receipt. The test checks the POST count, receipts, wallet, ledger, owned
items and an equipment selection after reload. It drops the test database
on exit. Ticket earning and hosted services are outside this check.

### Fixture coverage

The Godot lobby smoke covers account changes with a pending page, defaults,
errors and list navigation. The room smoke exercises a failed wallet read,
retry, two contract-checked inventory pages, a revision conflict, manual
retry, a default reset and return to multiplayer with
mouse and emulated touch.

## Local multiplayer test

Prepare the Web export as above and install Playwright Chromium. From
the repository root, start the disposable replica set on loopback port
27018. Skip the Compose startup if that service is already running.

```powershell
docker compose up -d --wait mongodb
pnpm db:init
pnpm build:server
node prototype/web/multiplayer-integration.mjs
```

Allow several minutes and enough memory for six Godot Web clients.
Run within one UTC day for the daily cap check. If you started the
database for this test, stop it with `docker compose stop mongodb`.

The test serves the export on a random loopback port and forwards
HTTP and Socket.IO to one NestJS application. Each player uses a separate
Chromium context. The script creates disposable accounts through the
local auth API, keeps invites off the system clipboard and drops its
random test database on exit. It requires no Wrangler server.

- Create a room, reject a rotated invite, move seats and transfer control
  between tabs. Play 17 heads-up hands to reach the daily ticket cap
  without seeding either wallet.
- Spend earned tickets on a single pull, equip the item and sign in again.
  Play a bot session and verify it creates no reward receipt or wallet change.
- Restore room membership and take control if needed. Play a fold and a
  showdown with six accounts. Check distinct private cards, showdown
  reveals, equipment, chip totals, standings, history, receipts and wallets.

Poker actions, purchases and equipment changes use Godot controls. The
test also calls the game's room bridge for setup and session commands,
observes updates as Godot reads them and checks history and wallets over
authenticated HTTP. The first guest uses a 360×640 touch viewport at 3×
device scale for seat changes and betting. Other players use desktop
Chromium. Physical phones,
hosted services and server restart drills need separate checks.

### Local reconnect and restart drill

With the same export, server build and disposable replica set, run
`node prototype/web/multiplayer-integration.mjs --recovery`. This shorter
scenario earns and spends tickets, then closes the touch guest's live
WebSocket. It checks that reconnect preserves the hand, private cards,
seats, stacks and original turn deadline. The guest reclaims control.

After one committed hand the harness closes the NestJS application
during the next deal and starts a new instance against the same test
database. Both browsers stay open. The test checks that startup closes
the stale room, aborts the unfinished hand without receipts or credits,
preserves the committed hand, wallets and equipment, and permits a fresh
session under a new authority. This exercises application restart within
one Node process. Hosted process crashes and provider sleep remain untested.

## Private rooms

On a secure host with the session API, `GET /api/rooms/current` and WebSocket
upgrades at `/socket.io/` on the same origin, enable both attributes on the
prepared page.

```html
<html lang="en" data-club-auth="same-origin" data-club-rooms="same-origin">
```

Create a room and copy its private invite code to share with a friend.
Choose **New invite** to replace an old code, including after a reload.
Join with the code, pick an open seat or choose **Use this tab** to take
control. **Leave room** ends membership. Sign-out closes the connection.
While waiting, the host can choose **Manage bots** on the controlling tab.
Select an empty seat to add a bot or **Remove Bot** followed by its number
to free that seat. Human seats stay locked in this mode. Choose **Done**
to resume picking your own seat. Bot changes require server confirmation
and are locked during play. Sessions with any bots are practice games
and earn no tickets. Remove all bots before starting to play for tickets.

The browser verifies the account on connection and restores membership
from the server. An interrupted command stays in memory for retry with
the same ID on the same authority. A reload or server restart instead
checks current membership. The invite is never written to browser storage.
The room smoke test serves the prepared build on loopback with fixture
HTTP responses and a real Socket.IO server. It checks command schemas,
lost acknowledgements, reconnect, snapshot ordering and room controls in
desktop and mobile Chromium. It does not contact a hosted service.

## Live poker

With at least two occupied seats, the host can select **Start game**.
The table opens for each participant. On your turn, use the available
Fold, Check, Call or Bet/Raise controls. The amount is the total for
the street. The server supplies legal limits, the action deadline, pot
amounts, stacks and your private cards.

Seat badges identify the dealer (**D**), small blind (**SB**) and big
blind (**BB**). When two players are dealt in, the dealer posts the
small blind and wears **D/SB**, even if eliminated players are watching.

During betting, **Current bet** below the pot shows the highest street
bet, including for spectators. **Call** shows only the extra chips you
owe. For example, if you posted 10 and the current bet is 20, you can
call for 10. The label disappears when the street has no bet or play
pauses or ends.

When several raise totals are legal, **Min**, **½ pot**, **Pot** and
**Max** fill in the amount. A pot raise adds the call to the combined
pots before sizing the raise above the current bet. The client rounds
down to a legal step and respects the server’s limits. Review the total
or edit it, then choose **Bet** or **Raise to** to submit. Selecting a
size alone never sends an action.

The turn clock keeps counting while you visit the room or hand history.
When you control the table and it’s your turn, the return button shows
**Your turn** with the seconds left if the server supplied a deadline.
At zero the button reads **Back to table** again. The client locks the
action controls and waits for the server. It never
folds locally. Once a result is confirmed, the table shows the server’s
countdown to the next hand or the end of the session when available.
A paused result or practice game takes priority over the countdown.
At showdown the table shows only the cards the server reveals publicly.
Gold rings mark the winning seats after settlement. The result panel
shows the winner and hand name or fold, your net chips (payout minus
contribution) and your ticket receipt. A split pot and separate side-pot
winners have distinct labels. The panel clears on the next hand.
The server advances hands and settles the session.

Players who ran out of chips in an earlier hand stay at the table marked
**Out**, without card backs. They can watch the session and open history.
An **All-in** player with zero chips is still in the current hand and
keeps their cards until the hand ends.

Each seat uses the avatar in the server's hand snapshot. Opponents still
in the hand show two card backs until their cards are revealed. Equipment
changes take effect on the next hand. Reconnecting restores the same hand
appearance. Missing or unknown items use the seat portrait and club back.
The staging script copies the twelve catalogue SVGs and generates a local
texture lookup under `prototype/godot/cosmetics/` before Godot imports them.
The client never fetches an image URL supplied by a player or snapshot.

Choose **Room** to manage control, leave, or request **End after this hand**
as host. **Back to table** resumes play. Reconnecting restores the room
and synchronizes its active game before enabling actions. An uncertain
action keeps the original hand, version and command ID for reconciliation.
The room smoke test also exercises game commands, disconnects after a bet,
stale and unrelated game snapshots, and input gating outside the turn.

### Final standings

When a session ends, participants see the final chip counts in descending
order. Tied stacks share a place. Blue rows identify the leaders reported
by the server. **Net chips** shows the change from each player's equal
starting stack across the entire session, including players who finished
with zero chips. A dash means the final totals don't give a valid equal
starting stack. Choose **Hand history** to review the completed session
or **Room** to return to the waiting room. **Standings** reopens the result.

Choose **Session recap** to see the number of completed hands, how many
you won (including shared wins), and the tickets you earned. It reads
all pages of the completed session and checks the signed-in account
before displaying totals. Missing or mismatched receipts show **Tickets
unconfirmed**. Practice awards no tickets. **Retry recap** starts over
after a failed read. Leaving standings clears the recap.

Choose **Details** to separate sole wins from hands where you and another
player both won chips, including separate side pots. The largest gain
and loss use payouts minus contributions and show the most recent hand
when amounts tie. Break-even hands count toward neither. Participation
and bonus tickets appear separately only when all receipts are verified.
Select a gain or loss by hand number to review that exact hand. **Retry**
requests the same hand if it was unavailable. **Older** continues from
that hand and **Refresh** returns to the latest result.
**Standings** returns without fetching history again. **Hand history**
opens the completed session and clears the recap.

This view lasts until the next session starts, you leave the room, or the
connection closes. Reloading clears the summary. The client keeps only the
standings and session details for this view. Chips reset next session.

### Hand history

During a session, choose **History** beside **Room** on the table, or
**Room** then **Hand history**, to review completed
hands. Winners appear in blue. Net chips are payouts minus contributions.
Stack is the balance after the hand. The ticket line uses your own receipt.
Practice hands earn no tickets.

Choose **Cards** to review the community cards and how the hand ended.
At showdown, the results list each revealed pair of cards and its hand
name. Folded cards stay hidden. A preflop fold shows **No board**.
**Cards** requires a consistent public result from the server.

At showdown choose **Best five** from **Cards**. Each page shows one
winner’s share of one pot. Use **Next** and **Previous** for tied winners
and side pots. The outlined cards form the combination. The remaining
cards are kickers, compared from highest to lowest when combinations
tie. **Board** marks shared cards and **Hole** marks the player’s public
cards. A board-only hand uses no hole cards. The view requires a saved
selection that matches the public cards and reconciled payouts.

Choose **Pots** to see who could win the main pot and how many chips
each player received. **Next pot** and **Previous** move between pots.
The main pot screen lists any uncalled chips separately from winnings.
**Summary** returns to the same hand. These views use the loaded results
without another request. **Pots** stays disabled when the record lacks
a breakdown or the amounts do not match the committed payouts.

**Older** loads earlier results when needed. **Newer** revisits results
already loaded. If earlier results are unavailable, you can still review
verified hands. Choose **Retry** on the oldest loaded hand to request
the same page again. **Refresh** returns to the latest completed hand.
When a newer result arrives, **New hand** replaces **Refresh** without
changing your selection. Choose it to load the latest results. If the
refresh fails and your account is still verified, **Retry** repeats the
refresh while keeping the hands you already loaded available for review.
Play continues while you browse. Choose **Back to table** (or **Your turn**)
to resume. Leaving history clears the results. The client checks the
signed-in account after each read and discards replies for a closed view.

## Free-tier packaging

The [Workers static asset limit](https://developers.cloudflare.com/workers/platform/limits/)
is 25 MiB per file. The raw WASM is 38,034,280 bytes. Preparation writes only
the twelve expected files into `dist/site`, including the workspace Socket.IO
browser client, room and purchase bridges, a 9,331,566-byte gzip module and
a game pack containing the catalogue textures. It rejects oversized
assets. The Worker streams the precompressed module at /index.wasm with
the WebAssembly MIME type and gzip encoding. This request invokes the Worker
and counts against its request quota. All other game files are static.
Keep the raw export, screenshots and generated site out of Git.

## Hosted playtest candidate

G7.5 adds an opt-in build at `/club/` on the same origin as the account
pages. Use `/` for invite-only account setup and `/reset-password` for
recovery, then open `/club/` to play. The existing app Worker still handles
`/api/`, `/socket.io/` and Next.js pages. Only the candidate sets both
same-origin flags. The regular build and isolated G1 preview stay separate.

### Local rehearsal

Use a fresh Web export from the steps above. On Linux with the pinned
workspace installed and shared packages built, run from the repository root.

```sh
pnpm --filter @poker/web build:worker
node prototype/web/prepare.mjs --club
pnpm --dir apps/web exec wrangler deploy --dry-run --config wrangler.club.jsonc
pnpm --dir apps/web exec wrangler dev --local --config wrangler.club.jsonc \
  --port 8795 --compatibility-date 2026-08-27 \
  --var BACKEND_ORIGIN:https://backend.invalid --var PUBLIC_ORIGIN:https://club.invalid \
  --var PROXY_SECRET:local-fixture
```

Start Wrangler after staging. Repeat from the OpenNext build for each new
export so the static asset index is fresh. Preparation copies the app assets
and adds only the allowlisted game files in `.open-next/club-assets`.
The pinned local runtime needs the August date override. The candidate
keeps the app's September 26 compatibility date.

In a second terminal run `node prototype/web/club-smoke.mjs`. This checks
account routes, rejection of foreign origins, decoded engine and pack bytes,
the directory redirect and desktop/mobile Chromium startup with a mocked
signed-out response. Use the separate [multiplayer test](#local-multiplayer-test)
for real local sessions and sockets.

### Before inviting friends

**Release hold (2026-12-27).** The operator requires mail delivery and
backup checks to pass before publication. A verified sender and local
restore tests alone do not satisfy this decision. See the
[G7.5 preflight](../../docs/releases/2026-10-19-m5-completion.md#g75-worker-preflight--2026-12-27-utc).

**Stop after rehearsal.** The [candidate configuration](../../apps/web/wrangler.club.jsonc)
names `poker-anime-gacha-web`. The [P1 inventory](../../docs/releases/2026-10-19-m5-completion.md#compatibility-and-recovery)
identifies the existing app Worker as `poker-game`. Removing `--dry-run`
from the rehearsal command could publish to the wrong Worker. Obtain separate
approval for provider access, deployment and any disruptive drills. Follow the
[deployment guide](../../docs/deployment.md) and
[M5 gates](../../docs/releases/2026-10-19-m5-completion.md#gate-status).

1. With read access approved, confirm the account, Worker name, public origin
   and effective name override. Stop if they differ from the approved target.
   Capture the full active version ID and traffic allocation for rollback.
   Confirm the release and rollback window before changing traffic.
   Record the approved commit, export checksums,
   matching backend revision and free-tier headroom. Verify the public
   and backend HTTPS origins, encrypted proxy secret, registration controls,
   mail delivery and backup readiness privately. Keep credentials out of assets.
2. After an authorized release, check that `/club` leads to `/club/` and the
   final HTML returns 200 with both `data-club-auth="same-origin"` and
   `data-club-rooms="same-origin"`. A redirect to a 404 or an account page
   fails this check. Verify root sign-in, recovery, logout and
   cached reload. Check the engine and pack against the candidate and test
   physical phones. Use two approved accounts in isolated contexts to verify
   HttpOnly session restore, WebSocket upgrades, invite rotation, takeover,
   private hands, reward totals, one purchase and equipment after reconnect.
3. Check cold wake and recovery under the agreed drill window. Record only
   sanitized results. Stop invitations on origin, privacy, balance, recovery
   or quota failures. Drain play and restore the recorded Worker version
   under the approved rollback procedure. Recheck account and session paths.
   Keep G7.6 feedback on hold until the hosted gates pass. For the separately
   approved friends window, use the [operator worksheet](../../docs/releases/g76-friends-session.md)
   and [player questionnaire](../../docs/releases/g76-player-feedback.md).

## Hosted verification

The [G1 preview](https://looking-glass-g1-preview.nearyou1474.workers.dev/)
was deployed on 2026-12-13. Chromium passed at 1280 × 720 and 360 × 640
with the same WASM and pack bytes as the release. Playwright WebKit with
iPhone 13 emulation displayed the river after Call and returned to the turn
after Replay, but reported repeated WebGL `glBlitFramebuffer` errors.
Verify on physical devices before treating mobile support as complete.

Use a Free account and the dedicated preview configuration below. Confirm
the target name is available for this prototype. A deployment publishes
the mock table publicly on workers.dev. Do not deploy the main app config.

```powershell
pnpm --dir apps/web exec wrangler login
pnpm --dir apps/web exec wrangler deploy --config ../../prototype/web/wrangler.jsonc
node prototype/web/smoke.mjs https://looking-glass-g1-preview.YOUR-SUBDOMAIN.workers.dev/
```

Use the URL returned by Wrangler. Repeat with a physical phone to check
download time, rotation and touch controls before making a migration decision.
