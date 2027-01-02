# Remaining M5 execution — 2026-10-19

## Playtest E/F hosted baseline — 2027-01-02 UTC

[PR #91](https://github.com/24-HUB/poker-game/pull/91) merged at `cf2575e8`
after [CI passed](https://github.com/24-HUB/poker-game/actions/runs/53264969921).
This identifies the reviewed tools, not the running deployment.

- The pre-creation read-only audit passed with 7 wallets, 22 ledger entries,
  28 reward receipts, 15 hands, 3 daily earnings rows and one banner version.
  Pulls, ownership, banner progress and equipment were empty.
- After an availability check and operator confirmation, the transaction
  reported two preverified users, two credentials and zero provisioning
  emails. Both logins share one recovery inbox. Do not provision them again.
  The initial readback looked up a string instead of an ObjectId for
  `account.userId`. Corrected checks found one linked credential per player.
- After an initial rejected login, the operator reported resetting E's
  password. This is separate from provisioning and does not establish
  provider send counts or a new recovery certification.
- Chrome showed the expected display name before and after reload for each
  player. E signed out and a reload showed no player details before F signed
  in. Each had 0 tickets, 20 available to earn, Alice and Club default equipped,
  and all six collectible avatars and six card backs marked unowned.
  F remained signed in. Public smoke at 08:02 UTC returned 200 and ready.
- At 08:02 UTC the read-only economy snapshot passed with zero mismatches.
  Wallet count rose from 7 to 9. All other audited counts were unchanged.
  A separate snapshot found one verified user per name, each with wallet
  balance and revision zero and no daily earnings, ledger, reward or pull
  receipts, ownership, equipment or banner progress. Global active participants
  and active room memberships were both zero.
- After operator approval, removed both six-hour database users and the
  single current-IP entry added for this session. Atlas showed three other
  database users, both Render ranges and the original setup entry remaining.
  The provisioning role was pre-existing and remains unchanged. Future local
  audits require newly approved read-only access.

No play, purchase, deployment or economy setting change in this step.
Before scheduling, review the A1 timing exception and refresh the
[two-player worksheet](#two-player-release-worksheet). Obtain separate
approval for the live window and global settings. Preserve A–D.

## G1–G3 read-only preflight — 2027-01-01 UTC

**P1 partial. G1–G3 blocked before play.** The operator approved read-only
inventory. Retain the [A1 timing exception](#a1-closeout--2027-01-01-utc)
for release review. No play window started. No player login,
mail, reset, pull, deployment, access grant or setting change.

| Check | Observation, 12:51–12:55 UTC | Decision |
| --- | --- | --- |
| Candidate | #88 merged at `239eb2ce`. [Push CI](https://github.com/24-HUB/poker-game/actions/runs/53140957175) still running at inspection. Only documentation differs from the observed #86 revision. | Recheck CI and live deployment together after automatic updates. |
| Render | Free Singapore service `poker-anime-gacha-server` showed #86 live (`ef990104`), auto-deploy after CI, admission enabled, economy writes disabled. Workspace reported 0.75/750 free hours, 0/500 pipeline minutes and 0 MB/5 GB bandwidth. | Keep writes off. Record exact live and rollback artifacts again before approval. |
| Cloudflare | `poker-game` served `e4cfba62` at 100%. Builds disabled, public and backend origins matched, proxy binding encrypted. Requests today 66/100,000. | Shell 200 and readiness ready at 12:54:44. No Godot publication. |
| Brevo | Verified sender, freemail warning, 300/300 daily sends available. | Zero sends planned. |
| Atlas | `poker_g` / `Cluster0` / `poker_playtest`, 143.38/512 MB. At 12:52:34 migrations 1–7 present, expected celestial-v1 hash matched, one live authority, zero active participants and memberships. | Point-in-time observation only. Repeat before entry. |
| A/B | Both verified, each with one credential, no live sessions, one wallet at zero balance and revision, no ledger, earnings, receipts, ownership, equipment or banner progress. Full policy-v1 allowance remaining. | The operator lacks both passwords. The [mock address decision](#a1-attended-verification--2026-12-27-utc) precludes recovery mail. Leave the accounts intact. |
| Economy audit | Atlas reported the current IP absent from its access list. No read-only connection was configured in the runner environment. | Snapshot audit **not run**. Dashboard counts cannot certify the ledger. |

### Resolve before scheduling

1. Saved A/B logins were unavailable. Preserve A/B and C/D. Review the
   [E/F plan](../../scripts/operations/README.md#one-time-friends-playtest-account-provisioning)
   and obtain approval before provisioning. Confirm unique display names,
   private sign-in and zero progression for each new player before play.
2. Arrange an approved [read-only audit](../operations.md#read-only-economy-verification)
   from an allowed host with a database-scoped read credential. Any new
   temporary access needs separate approval, an expiry and removal checks.
   Require a clean report before play and reconcile again afterward.
3. Refresh the [worksheet](#two-player-release-worksheet), including two
   available humans, the exact target, cutoff and restoration plan. Obtain
   separate approval for global economy changes and persistent play.

## A1 closeout — 2027-01-01 UTC

**Functional checks passed for C/D. A1 closed with a timing exception.**
The operator approved 12:47–13:02 UTC (19:47–20:02 Bangkok) for C only,
with private sign-in, sign-out and read-only Atlas checks. No email,
password reset, gameplay, deployment or configuration change in this window.

| UTC | Observed on the public Worker and playtest Atlas |
| --- | --- |
| 12:46:37 | Preflight matched one verified C with no active sessions, one credential and one wallet. Credential update still dated Dec 31 at 05:54:30 UTC. |
| 12:47:48 | A new session began after the operator signed in. Atlas confirmed exactly one at 12:48:08. Chrome Collection identified C with zero tickets, 20 available, Alice and the club default card back equipped. |
| 12:48:19 | After sign-out, Collection required sign-in even after reload. Atlas showed zero live sessions and the same credential timestamp. Balance and revision stayed zero. No ledger, earnings, rewards, purchases, owned cosmetics, equipment, banner progress or active room memberships appeared. |
| 12:48:27 | Public shell returned 200 and readiness returned ready. End of live checks. |

This closes the remaining login and exit check alongside the December 27
[signup](#a1-attended-verification--2026-12-27-utc),
[recovery](#a1-recovery-with-c-and-d--2026-12-27-utc) and
[same-tab switching](#a1-session-checks--2026-12-27-utc) results.
The [socket checks](#a1-hosted-socket-checks--2026-12-31-utc) rely on
operator-reported final results for C and D. C's December 31 delivery
and password change occurred after the approved window. Today's check
confirms the resulting account state only. It cannot retroactively authorize
the reset or independently demonstrate the earlier socket response.
Retain this exception for release review. No further mail tests planned.

## Two-player release worksheet

**Prepared 2026-12-31.** See the [entry blockers](#g1g3-read-only-preflight--2027-01-01-utc).
No live action is authorized by this worksheet. Keep the filled copy and
receipt references private. Record sanitized outcomes in this file.

### Before booking play

1. Review the [A1 closeout and timing exception](#a1-closeout--2027-01-01-utc).
   Record the release review decision ___ and refreshed P1 evidence ___.
2. Confirm two humans with access to **Playtest E** and **Playtest F**.
   The [recovery runner](../../apps/web/scripts/operators/hosted-pull-recovery.mjs)
   checks those names. Do not substitute mail probes C/D. Use the existing
   app at `https://poker-game.nearyou1474.workers.dev`. This run cannot
   verify the unpublished Godot client.
3. Fill and approve the live packet before changing anything. Proposed
   ceiling is 180 minutes, zero email, two earned single pulls total
   (one per player), one of those with a withheld response. Hand records,
   rewards, purchases and equipment persist. Stop at the approved cutoff
   even if a case remains unobserved.

| Required private entry | Record before starting |
| --- | --- |
| Operator, participants, Bangkok start/end, approval and exit owner | ___ |
| Merged SHA and CI, Worker version, Render service and deploy, rollback artifacts | ___ |
| Atlas target, schema, catalogue, available storage and provider quotas | ___ |
| Actual admission, economy and deployment settings, approved changes and restoration | ___ |
| One authority, no unrelated players, drain evidence and smoke | ___ |
| Read-only audit access, E/F balances, revisions, UTC allowance and inventory | ___ |

Economy writes are global. The [Blueprint](../../render.yaml) defaults
to disabled. Read back the actual settings. After approval and drain,
pause only authorized triggers, deploy the approved settings, verify
the running revision and flags, then repeat smoke and baseline checks.
Stop if unrelated users could be affected. Use the
[read-only audit](../operations.md#read-only-economy-verification) before
and after play. Require `report.ok` and reconcile source deltas. Atlas
counts alone cannot establish the ledger invariants.

### G1 and G2 · record each hand

Check room creation and join, host permissions, seats, observer and outsider
privacy, intentional tab takeover, stale control rejection, polling upgrade
and authenticated reconnect. Confirm each player sees only permitted cards.
Keep cards, room codes, identifiers and network frames out of the record.
Finish consecutive human-only hands covering a fold and a showdown.

| Hand and completion UTC | Player | Dealt / manual | Contribution incl. blinds / payout / net | Earned today before | Expected participation / bonus | Actual receipt reason / amounts | Wallet before → after |
| --- | --- | --- | --- | --- | --- | --- | --- |
| ___ | E | ___ | ___ | ___ | ___ | ___ | ___ |
| ___ | F | ___ | ___ | ___ | ___ | ___ | ___ |

- Check stacks plus chips in play against the starting total (2,000 at
  current defaults). Count each chip once, including uncalled returns.
  Net is payout minus contribution. A payout alone does not prove a win.
- [Policy v1](../../apps/server/src/modules/tickets/rewardPolicy.ts) grants
  one for being dealt in and acting manually, then one for positive net
  if allowance remains. At 19 earned, a qualifying positive-net hand
  grants 1 + 0. At 20 another qualifying hand grants 0 + 0 with
  `DAILY_CAP`. Observe both on the same account. If play skips 19,
  defer the boundary to another approved UTC day. Never edit the cap.
- Check timeout-only play before exhaustion so the cap cannot mask a
  mistake. A dealt-in player with no manual action gets `NO_MANUAL_ACTION`.
  [Standard settlement](../../apps/server/src/modules/tickets/tickets.repository.ts)
  writes a receipt and increments wallet revision even for zero tickets.
  Run mixed-bot practice separately and verify no reward receipt or credit.

### G3 · spend only earned tickets

End and leave the room normally. Require at least five tickets each and a
clean audit. For one approved pull only, run
`pnpm --filter @poker/web exec node scripts/operators/hosted-pull-recovery.mjs`
from the repository root. The operator signs in privately, waits for
`Armed` and clicks once. If the outcome is uncertain, retain the original
browser and request, stop purchases and reconcile the original receipt.
Do not submit a second pull to test recovery.

| Player | Before → after (−5) | One receipt, result, pity and ownership or duplicate | Response recovery or ordinary | Re-login, equip and next-hand appearance |
| --- | --- | --- | --- | --- |
| E | ___ | ___ | ___ | ___ |
| F | ___ | ___ | ___ | ___ |

Check rejected pulls leave state unchanged within the approved limits.
Stop on a privacy, chip, reward or purchase discrepancy. Drain, reconcile
and verify restoration of prior controls and triggers. Keep questionable
writes closed and escalate. Record final smoke ___, audit ___, membership
check ___ and exit decision ___. Retain private receipt references for R4.

After G3, follow the [recovery and restore sequence](../superpowers/plans/2026-10-21-post-merge-release.md#task-6-certify-a-real-encrypted-recovery-point-r4).
R2/R3 method gaps remain open. The hosted backup must contain the earned
progression. Keep G7.5 on hold and [G7.6](g76-friends-session.md) unscheduled
until its prerequisites pass and the six-person window is approved.

## A1 hosted socket checks — 2026-12-31 UTC

- The terminal screenshots show the authorized connection before each reset.
  The operator reported success and a revoked result for both probes. The
  final terminal lines were not independently observed. The observer requires
  a protected rejection on the original socket and HTTP 401 to report success.
- C/D window 04:17–05:17. At 04:16 both verified probes had zero active
  sessions and unchanged progression. Brevo showed C delivery at 05:53,
  **after the window ended**. No follow-up C database access under D's
  approval. C's final account state and new login remain unconfirmed.
- D-only window 05:56–06:26. CI passed on dev and the observer procedure.
  Shell 200, readiness ready, verified sender with freemail warning and
  299/300 available. At 05:56:08 D had no live sessions. At 06:04:09 the
  session created at 05:57:33 was active and the credential still dated
  Dec 27. The earlier report of completion was premature.
- Brevo showed D sent and delivered at 06:05. Atlas at 06:06:28 showed
  a credential update at 06:06:00 and zero live sessions. D remained
  verified with wallet balance and revision zero, no ledger entries,
  earnings, receipts, owned cosmetics, banner progress, equipment or active
  memberships. Shell 200 and readiness ready at 06:06:38.
- D sign-in and sign-out passed. The operator reported using the new
  password and seeing avatars in Chrome for Testing. Atlas at 06:08:43
  confirmed one new session created at 06:08:22. After operator sign-out,
  Atlas at 06:09:34 confirmed zero live sessions, the same credential
  timestamp and unchanged progression. Shell 200 and readiness ready at
  06:09:44. The operator stopped A1 after D. C follow-up is deferred.
  No further email or reset requested.
- C-only preflight at 06:15:19 UTC on December 31. Atlas confirmed the
  credential changed at 05:54:30, after the earlier window expired, consistent
  with delivery at 05:53. C was verified with zero active sessions, zero
  wallet balance and revision, and unchanged progression and memberships.
  This read cannot independently confirm the original socket response.
- The approved login window ran from 06:15:32 to 06:30:32 UTC. Chrome
  reported a DNS error. The in-app browser reached the sign-in form.
  Neither a new login nor subsequent sign-out was verified in that window.
  On January 1 the operator kept live checks paused. No new account access,
  mail or reset. A1 remains open.

## A1 hosted socket procedure — 2026-12-31 UTC

**Procedure for separately approved runs.** The switching approval
excluded resets. Obtain a separate attended window for C and D, one reset
message and one password change each, revocation of their existing sessions,
sign-in/out and read-only account checks. Confirm inbox access, CI, target,
readiness, sender, quota and unchanged account/progression baselines first.
Stop on any mismatch. Do not repeat expiry, resend or switching.

1. From the workspace root with dependencies, built contracts and Playwright
   Chromium installed, run once per approved account in an interactive
   terminal with debugging and recording disabled.
   `pnpm --filter @poker/web exec node scripts/operators/hosted-socket-revocation.mjs`
2. Check the printed Worker origin, select C or D and confirm the prompt.
   Sign in privately in the first window as the selected probe. Press Enter
   in the terminal. Keep that window open without navigating or signing out.
   The observer compares the expected display name and HTTP account identity
   with a protected socket acknowledgement. Reconnection is disabled.
3. Only after the authorized socket message, use the second window to request
   one code for **the same probe** and complete the reset within ten minutes.
   Enter credentials and codes in the browser only. The operator selects the
   recipient manually. The tool never requests mail or submits passwords.
4. Record only the probe alias, UTC time and result. `revoked` requires a
   successful reset response and UI confirmation, then `UNAUTHENTICATED` on
   the original socket and HTTP 401 with the same error on the old session.
   A disconnect alone proves nothing. Stop on any other outcome, reconcile
   session and password state privately and do not automatically retry.
   Sign out if still authenticated before closing. After success verify new
   login, sign-out and unchanged progression before advancing to the next probe.

Local Chromium rehearsal used memory mail and a disposable replica set.
Both tests passed. The wrong target and wrong display name stopped before
recovery. A normal reset revoked both channels. Reloading the original page
made the result inconclusive despite a successful reset and HTTP denial.
Full `pnpm check` passed including all 29 server suites and production builds.

## A1 session checks — 2026-12-27 UTC

The operator approved 60 minutes for C/D sign-in, sign-out and read-only
checks only (14:00–15:00 UTC). No hosted resets, mail or gameplay.

- Local disposable replica set, memory mail and a real Socket.IO client.
  Before reset the protected check returned the signed-in account. After
  reset HTTP returned 401 and the same connected socket with reconnection
  disabled returned `UNAUTHENTICATED`. The focused test passed, as did
  18 web tests covering private caches, pending pulls and room state.
- 14:01–14:04 UTC. Public shell and readiness returned 200. The Chrome
  tab used for C showed signed-out Collection and HTTP denied access.
  Operator signed in as D. UI and HTTP identified D only. Zero tickets,
  Alice and club default equipped, no current room or recovery prompt.
  Signing D out hid the wallet, pull view and collection. HTTP denied access.
- 14:06–14:07 UTC. The same Chrome tab returned to C. Collection and
  a fresh HTTP request identified C only. Zero tickets, 20 available,
  Alice and the default card back equipped. No current room, pending
  purchase prompt or prior identity visible. After sign-out both private
  views required login and HTTP returned `UNAUTHENTICATED`.
- 14:07:44 UTC. Atlas confirmed C and D verified with zero live sessions,
  unchanged credential timestamps, zero wallet balances and revisions,
  no earnings, progression or active memberships. Shell and readiness
  returned 200 with readiness ready. Same-tab switching passed for these
  accounts. No email or reset was requested.
- Local `pnpm check` passed including 282 server tests and production
  builds. Earlier attempts stopped at the restore runner's clean-commit
  requirement and missing age executable. Committed the test changes
  and used the documented age installation on the test process PATH.
- Live accounts share the same default inventory and zero balances.
  Local fixtures cover distinct private data. Neither prior hosted reset
  captured a protected event on its original connection. Local evidence
  cannot establish hosted revocation after the fact.

## A1 recovery with C and D — 2026-12-27 UTC

Operator approved **04:50–06:20 UTC (11:50–13:20 Bangkok)** after
preflight. Use verified C and a new Verification Probe D alias in the
same operator-owned inbox. Leave mock A/B unchanged. D signup uses one
verification message. Each reset uses three messages, with at most one
justified delivery retry per account across this window. Seven planned,
nine maximum. The prior three C verification sends are recorded separately.
Operator enters credentials, invite and codes privately. No gameplay.

- 04:47–04:50 UTC. CI green, Render live on `05440b27`, Worker
  `e4cfba62` at 100%, origin hosts matched and proxy binding encrypted.
  Admission enabled, economy writes disabled. Verified sender matched,
  freemail warning persists, 297/300 remaining. Shell 200, readiness ready.
- 04:49:52 UTC. Read-only projection matched only verified C with one
  zero-balance wallet at revision zero, no earnings today, progression or
  non-left membership. Neither D name nor address in use. No global active
  participants or memberships. Migrations 1–7, matching catalogue hash,
  one live authority at epoch 49.
- Before D signup handoff, zero new sends. Verify D normally with the
  signup code. For each reset follow the [A1 sequence](#attended-evidence)
  in isolated contexts. Preserve the original signed-in context. Record
  HTTP and Socket.IO evidence separately. A screen change alone is insufficient.

### D recovery

- 04:53 UTC. Brevo recorded one D signup message sent and delivered.
  The operator confirmed verification. Chrome showed D signed in with
  zero tickets and 20 available to earn. Kept Collection open.
- 04:55:12 UTC. Both aliases and names matched verified users in a
  read-only projection. D had one live session, C zero. Each had one
  wallet at zero balance and revision, no daily earnings, progression
  or non-left memberships. No global active participants or memberships.
  Authority epoch 49. No session identifiers collected.
- 04:56 UTC. Requested D reset one in the signed-out in-app browser.
  Brevo recorded one reset send and delivery. Operator confirmed receipt.
  Window total two of nine,
  including signup. No retries. Keep Chrome signed in and use the
  separate reset form for the real expiry test at or after 05:07 UTC.
- 05:17–05:18 UTC. Operator confirmed rejection of the expired first
  reset code and the form displayed the invalid-code alert. Brevo recorded
  reset two sent and delivered at 05:18. Operator confirmed receipt.
  A separate Chrome request to `/api/me` still identified D before reset.
- 05:20 UTC. Requested reset three over 60 seconds after reset two.
  Brevo recorded send and delivery. Four sends in this window including
  signup, no retries.
- By 05:22 UTC the operator confirmed rejection of reset two and a
  successful password change with reset three. Chrome's original
  `/api/me` request now returned `UNAUTHENTICATED`. The separate in-app
  browser showed D in the lobby and was signed out for the reuse check.
- 05:23 UTC. Operator confirmed reuse of reset three was rejected before
  expiry. The reset form showed the invalid-code alert. The original
  Chrome Collection now required sign-in. Neither observation proves
  Socket.IO revocation. No additional reset requested.
- 05:24–05:25 UTC. Operator reported rejection of D's old password and
  successful login with the new one. Fresh Collection pages in both
  browsers required sign-in. Post-login identity and progression remain
  unconfirmed. Paused before C recovery to check D on Collection.
- 05:38 UTC. Operator confirmed D's new password opened the avatars and
  they signed out afterward. Both browsers showed signed-out Collection.
  The signed-in view was operator-reported. Atlas at 05:38:19 UTC showed
  both probes verified with zero live sessions, one wallet each at balance
  and revision zero, no daily earnings, collection or equipment records,
  banner progress, ledger entries, reward or pull receipts or active
  memberships. No further mail sent. Socket revocation remains unverified.

### C recovery

- 05:42 UTC. After D signed out, the in-app Collection showed C, zero
  tickets, 20 available today and the free Alice avatar equipped. A fresh
  `/api/me` request in that browser identified C and did not show D.
  Preserved the Collection tab for the recovery check. Four sends so far.
- 05:43 UTC. Requested C reset one from signed-out Chrome. Brevo showed
  one reset sent and delivered to C. Operator confirmed receipt. Five of
  nine window sends used, no retries. Leave the code unused until 05:54 UTC.
- 05:55 UTC. Operator confirmed rejection after expiry. Chrome had returned
  to signed-out Collection, so the alert was not independently observed.
  Reopened recovery. Brevo recorded reset two sent and delivered at 05:55.
  Operator confirmed receipt.
- 05:57 UTC. Requested reset three 78 seconds after reset two. Brevo
  recorded send and delivery. Seven planned emails sent, no retries.
  The original in-app HTTP session still identified C before password change.
- 05:59–06:00 UTC. Operator reported rejection of reset two and clarified
  that reset three also returned the invalid-code message. This supersedes
  the initial success report. Chrome showed the alert and two fresh
  in-app `/api/me` reads still identified C. No confirmed password change.
  These observations do not establish a revocation failure or its cause.
- Stopped at operator request before running the follow-up Atlas projection.
  No additional mail, reset submission or sign-out by the assistant.
  Reconcile account update and session times when resumed. Reuse, password
  login, revocation and exit checks remain open.

### Probe C recovery resumed — 2026-12-27 UTC

- 13:44 UTC. The read-only Atlas check showed C's credential timestamp
  still at 02:48 UTC and one live session created at 05:42 UTC. The prior
  challenge had expired at 06:07 UTC with one recorded failure. No password
  change committed. The cause of the rejected submission remains unknown.
  Wallet balance and revision were zero with no progression or membership.
- Operator approved C only, carrying forward the earlier expiry result.
  The 60-minute window runs 13:47–14:47 UTC. Two planned reset emails.
  CI passed on `05440b27`, shell and readiness returned 200, Brevo showed
  290 sends left. In-app Collection showed C with Alice equipped, zero
  tickets and 20 available. A fresh HTTP identity check confirmed C.
  Keep Collection open and enter credentials privately in separate Chrome.
- Brevo confirmed both sends and deliveries at 13:47 and 13:49 UTC.
  Operator confirmed first receipt. Requests were 75 seconds apart.
  The original HTTP session still identified C before password change.
- 13:52 UTC. Operator confirmed rejection of the earlier code followed
  by acceptance of the replacement. Chrome displayed password-change
  success. A fresh in-app `/api/me` request returned `UNAUTHENTICATED`.
- 13:53 UTC. Operator reported rejection on reuse before expiry and Chrome
  showed the invalid-code alert. Original Collection required sign-in.
  Neither UI nor HTTP evidence establishes Socket.IO revocation.
- 13:54:09 UTC. Read-only Atlas projection showed C verified, credential
  updated at 13:52:16 UTC and zero live sessions. Wallet balance and
  revision remained zero with no progression or active membership.
- 13:55–13:56 UTC. Operator reported old password rejection and successful
  new-password login. Chrome and a fresh HTTP identity request confirmed
  C. Collection showed zero tickets, 20 available, Alice and the club
  default card back equipped. Brevo still showed only the two planned
  C resets for this window.
- Signed C out. Chrome hid the wallet and collection. Fresh `/api/me`
  requests in both contexts returned `UNAUTHENTICATED`. At 13:56:30 UTC
  Atlas showed zero live C sessions, the same verified account and
  credential update time, unchanged zero wallet and revision, no earnings,
  progression or active membership. Shell and readiness returned 200
  with readiness ready. Render showed `05440b2`, admission enabled and
  economy writes disabled. No service configuration changes.
- C recovery email and password checks are complete. Neither reset
  captured a protected Socket.IO event on the original connection.
  Hosted socket revocation and full same-browser switching isolation
  remain unverified. Keep A1 open. Do not repeat mail checks automatically.

## A1 attended verification — 2026-12-27 UTC

**Probe C only.** After the 02:30 UTC pause the
operator clarified that A and B use mock addresses. This supersedes the
earlier inbox assumption. Leave both accounts intact and do not send
resets to them. Recovery needs separately agreed deliverable test accounts.
The two proposed base addresses were unavailable for new signup.
The operator chose a fresh alias delivered to the second inbox. At 02:35
UTC neither the alias nor the display name matched an existing user.
Keep addresses, credentials and codes out of evidence.

At 02:32–02:33 UTC public smoke passed, Brevo showed 300/300 remaining,
the sender was verified and the projected A/B baseline was unchanged.
No signup, resets or mail. The 90-minute window had not started.

Follow the [approved A1 sequence](#attended-evidence) on the public
account pages. Keep the G7.5 publication hold. Use one cumulative
send count across handoffs. The original invite requirement remains active.

### Entry refresh

- 02:25–02:27 UTC. Worker `poker-game` still at `e4cfba62` (100%),
  matching origins and encrypted proxy binding. Shell 200 and readiness
  ready at Render revision `2785cc4c`. Admission enabled, economy writes
  disabled. Brevo showed 300/300 sends left and a verified sender matching
  Render. Freemail warning persists. No delivery evidence yet.
- 02:27:47 UTC. Atlas showed 143.21 MB of 512 MB. An unsaved projection
  matched only verified Playtest A and B among the three probe names.
  Each had one zero-balance wallet at revision zero, no UTC Dec 27 earnings,
  no ownership, equipment, banner progress, ledger, reward or pull receipts
  and no non-left membership. No global active memberships or participants.
  Schema 1–7, matching October catalogue hash, one live authority at epoch 47.
  No exact-name Verification Probe C.
- [Merged #82 CI](https://github.com/24-HUB/poker-game/actions/runs/52044071586)
  for `05440b27` passed. Only documentation changed since `2785cc4c`.
- At 02:38 UTC Render showed `dep-dco7jabbc2fs7382rukg` live on
  `05440b27`. Standard smoke returned shell 200 and readiness ready.

**Attended C window 02:39–04:09 UTC (09:39–11:09 Bangkok).**
Zero sends before private signup handoff. Registration supplies code one.
Check delivery and provider counts before proceeding. Maximum three
planned sends plus one justified retry for C. Do not use A/B budgets.

### Probe C first send

At 02:49 UTC an unsaved projection confirmed one matching account created
at 02:48:22 UTC, still unverified. Public smoke passed. Brevo showed one
verification send and one delivered event for the same alias at 09:48
Bangkok, 299/300 remaining. Count one message, not two events. C 1/4,
A and B zero. The stale signup form must not be submitted again.
Opened verification without resending. Wait until 02:59 UTC or later
to submit the first code privately for expiry rejection. The operator
confirmed receipt in the intended inbox.

### Probe C expiry and replacement

At 03:02 UTC the operator reported rejection of the first code beyond
its ten-minute lifetime. The browser showed the expected generic invalid
or expired alert before any resend. Requested code two once. The app
acknowledged the request and started the 60-second cooldown.
Brevo confirmed send and delivery at 10:02 Bangkok. The operator confirmed
receipt. After the cooldown finished, requested code three once and
observed the app start a new cooldown. No retry requested.
Brevo confirmed send and delivery at 10:03 Bangkok. C now has three
provider sends, three delivered events and zero retries. No further
send planned. Operator confirmed receipt of all three messages and
rejection of code two before submitting code three. At 03:06 UTC the
browser confirmed verification and prompted for password sign-in.
A fresh page in the same browser still required sign-in at 03:07 UTC.
At 03:08 UTC the operator retried the accepted third code. Both the
operator and browser reported the generic rejection before its ten-minute
expiry, with no intervening resend. Reuse check passed.

**Probe C passed.** At 03:09 UTC the operator confirmed password login.
The browser showed Verification Probe C in the lobby with zero tickets
and 20 available to earn. Sign-out returned to the signed-out lobby.
Brevo showed 297/300 remaining, consistent with three sends and no retries.
At 03:10:05 UTC the same projection showed A/B unchanged and C verified
with one zero-balance, revision-zero wallet, no progression or memberships.
No global active participants or memberships. One live authority at epoch
48. Public smoke returned shell 200 and readiness ready.

A1 stays open for deliverable recovery fixtures, HTTP/socket revocation,
switching and final control checks. No resets to mock accounts.

## G7.5 Worker preflight — 2026-12-27 UTC

**Publication on hold by user decision.** Complete mail delivery and backup
checks before publishing. No upload, traffic change, rollback, mail, account
action, database operation or gameplay during this preflight.

- At 02:15–02:17 UTC the latest deployment by timestamp served
  `poker-game` version `e4cfba62-ffca-4f1e-9864-eda43f85f3a0` at 100%.
  Both origin hosts matched P1 and `PROXY_SECRET` was a secret binding.
  Re-read the active version and allocation before any later release.
- Render showed merged `2785cc4c` live. GitHub CI passed on that push
  and the #78 head. Only documentation changed since #78 merged.
  The public shell and reset page returned 200. Two standard smoke runs
  failed at readiness. A 60-second budget passed, then the default
  15-second budget passed. No measured cold-start duration.
- `/club/` returned 308 to `/club`, which returned 404. Neither response
  included the auth flag. No hosted Godot acceptance or phone testing.
- Fresh Godot 4.5.1 export from `2785cc4c`, both headless smoke scripts
  and Linux OpenNext build with frozen dependencies succeeded. SHA-256
  matched the previous local export for both files.
- Windows offline install lacked a cached package. Frozen online install
  succeeded. Wrangler dry run with explicit `--name poker-game` read 56
  assets. Local Chromium passed account routes, foreign-origin rejection,
  engine and pack comparisons and mocked signed-out startup at 1280 × 720
  and 360 × 640. Local runtime used 2026-08-27. Hosted 2026-09-26 remains
  untested for the candidate.

| Export | SHA-256 |
| --- | --- |
| `index.wasm` | `6498359ba889796a0d95a2f71113ac184badc0f2d84cf28f4103c7e399d2d547` |
| `index.pck` | `177d5b7a369683032b810f0cccf72147aaaf0de262430aa7521e16b5ff38c344` |

Resume with A1 on the existing account pages in an attended window.
Complete the backup checks under the separately scoped recovery procedure.
Then refresh CI, provider controls, quotas, readiness and rollback evidence
before following the [release guide](../../prototype/web/README.md#before-inviting-friends).

## A1 account verification and recovery — 2026-12-26 Bangkok

**Entry checks passed at 23:15 Bangkok. No sends or account changes yet.**
The user confirmed
control of Playtest A and B, access to the registration invite and a fresh
owned alias for Verification Probe C. The user approved one attended
90-minute window starting after entry checks, one new C via normal signup
and password resets that revoke A/B sessions. No game, purchase,
deployment, provider edit or direct account modification is in scope.

Candidate `f3eb6cf7cce7405415b4d86858643de97f75c460` merges #80.
Only the release notes, checklist and checkpoints changed from #79.
[Exact candidate CI](https://github.com/24-HUB/poker-game/actions/runs/51971771135/job/160688106273)
passed including restore, Worker and Chromium. Render automatically
deployed `dep-dcnuf3p42hec73cler3g` at `f3eb6cf7` and marked it live.
Use the existing public Worker account UI at `/`. Godot is outside A1.

### A1 entry evidence

Read-only checks by Codex on the P1 playtest targets, 23:13–23:15 Bangkok.

- **A1-host · pass.** Worker `poker-game` version `e4cfba62` at 100%,
  builds disabled, encrypted proxy secret and matching origins. Render
  admission true, economy writes false. Public smoke shell 200, readiness ready.
- **A1-mail · pass for inventory.** Configured sender matched Brevo's
  verified sender privately. 300/300 sends available. Freemail warning
  remains. Delivery has not been tested.
- **A1-data · pass for baseline.** Atlas projection at 23:15:19 Bangkok
  matched the P1 baseline for A/B, both verified with one zero-balance,
  revision-zero wallet each, no earnings for UTC Dec 26, 20 tickets of
  allowance each and no progression or non-left memberships. No global
  active participants or memberships. No exact-name Verification Probe C.
  Schema 1–7, same celestial-v1 hash and one live lease at epoch 45.

At the pre-send checkpoint the attended window has not begun. Refresh
time-sensitive checks if delayed. Record actual start and cutoff before
the first registration, including the date if the window crosses midnight.

### Attended evidence

The operator enters all passwords, invite and email codes privately.
Limit mail to three planned sends and at most one justified delivery retry
per alias, 12 overall including unexpected messages. Registration sends
C's first code. Record provider sends separately from delivery. Stop on
delivery, target, quota, privacy, revocation or progression discrepancies.
Do not create replacement accounts or adjust stored data.

| Check | Expected evidence | Result | Provider sends |
| --- | --- | --- | --- |
| A1-C | Normal signup, real expiry, supersession, one use, rejection on reuse, no automatic session, password login | not run | 0/4 |
| A1-A | Reset sequence, old password rejected, pre-reset HTTP and socket revoked, new login and progress intact | not run | 0/4 |
| A1-B | Same independent recovery evidence for B | not run | 0/4 |
| A1-switch | Sign out, sign back in and switch A/B in one context without retaining wallet, collection, pending pull or private room state | not run | — |
| A1-exit | Sign out after revocation checks, compare projected baseline and UI, confirm controls, health and send count | not run | — |

For each sequence, wait beyond ten real minutes before testing code one.
Request code two, wait at least 60 seconds, then request code three.
Reject two while three is live, accept three once and reject reuse.
Follow the [A1 contract](../superpowers/specs/2026-10-19-m5-completion-design.md#a1-code-and-session-sequence).
Keep the original authenticated Collection view open for the account
socket and preserve the old HTTP session. Reset in a separate browser
context. A changed screen alone does not prove both revocations.

## P1 hosted refresh — 2026-12-26 Bangkok

**Hold admission to testing.** Read-only inspection requested after #79.
Operator for these observations is Codex with user-completed provider sign-in.
Target is merged `dev` `cdc88f66a1e3490074b2c8692715b60f52150376`.
The following rows share that candidate, the existing hosted playtest environment
and Bangkok date above. Times identify observation windows. No mail, gameplay,
access renewal, deployment, configuration change or database write by the agent.

| ID / gate | Time | Precondition and check | Result and sanitized evidence | Next action |
| --- | --- | --- | --- | --- |
| DEC-CI / P1 | 22:44 | Inspect exact [merged run](https://github.com/24-HUB/poker-game/actions/runs/51968438373/job/160677561989) | **pass**. All steps including aggregate check, encrypted backup rehearsal, default Worker build and Chromium passed. | Recheck for a new executable candidate. |
| DEC-DB / P1 | 22:34–22:37 | Inspect Atlas project `poker_g`, Free `Cluster0`, database `poker_playtest` | **blocked**. Atlas reports automatic pause for prolonged inactivity, MongoDB 8.0.39, backups and autoscaling off. Storage headroom unavailable. Three database users and three access-list entries visible, no prior temporary provisioning entry identified, current IP absent. Exact historical expiry not displayed. | See recovery sequence below. Do not add an IP or database user. |
| DEC-AB / P1 | 22:37 | An active cluster is required for projected A/B reads | **blocked**. [Atlas disallows reads while paused](https://www.mongodb.com/docs/atlas/pause-terminate-cluster/). No current identity, UTC allowance, wallet revision, progress, membership, migration, catalogue, authority or C baseline. October values are historical. | Recheck through Data Explorer after recovery. |
| DEC-BE / P1 | 22:34–22:37 | Inspect Render Free Singapore service `srv-db6dl0ss728c7384lhq0` and Blueprint `exs-db6ddjnlot8c739prvmg` | **fail**. Dashboard listed `dep-dbdnmb8u01pc73cv89q0` at `adca8ab0` as last successful. [#78 deploy](https://dashboard.render.com/web/srv-db6dl0ss728c7384lhq0/deploys/dep-dcntolvb9u1s73ebk3bg) at `2f4910c7` exited 1 with MongoDB SRV lookup `ENOTFOUND`, consistent with the pause. The Live label does not establish readiness. | Recheck newest event after CI and verify DNS and readiness before considering a release. |
| DEC-CONFIG / P1 | 22:35–22:37 | Compare dashboard controls with `render.yaml` | **pass** for configured values. Auto Sync Yes on `dev`, deploy after CI checks pass, new sessions true, economy writes false. Monthly workspace usage 7.75/750 instance hours, 5 MB/5 GB bandwidth, 24/500 pipeline minutes. | Recheck applied flags after recovery. A later merge may automatically trigger deployment. |
| DEC-WEB / P1 | 22:34–22:36 | Check Worker version and routing | **pass** for inventory. `poker-game` serves `e4cfba62` at 100% (code lineage `0d4ae28a`). Public and backend origins match the named pair, proxy secret encrypted. Compatibility 2026-09-26, builds disabled on dev, no deploy hooks, cron or queue consumers. 8/100,000 requests in the UTC day at inspection. | Preserve the rollback version and confirm exact target before any approved upload. |
| DEC-HTTP / P1 | 22:31–22:38 | Run repository smoke on the public Worker and check the Godot entry | **fail**. Shell 200 on three runs, readiness unavailable within the normal 15-second budget. Separate readiness probe timed out. `/club/` redirected (308) to `/club` which returned 404 without either game flag. | Recheck app readiness after recovery. Godot requires a separately approved release. |
| DEC-MAIL / P1 | 22:34–22:36 | Compare configured sender privately to Brevo | **pass** for inventory only. One verified matching sender, 300/300 daily sends remaining. Freemail and sender compliance warning remains. No delivery or inbox ownership proof. | Operator confirms inboxes and C disposition privately before requesting A1. |

### Compatibility and recovery

No source diff from `adca8ab0` to the candidate in `apps/server`, shared
packages, root manifest, lockfile or Blueprint. No diff from `0d4ae28a` in
`apps/web/src`, `apps/web/worker` or shared packages. This supports source
compatibility for the existing app only. Neither deployed bytes nor current
schema compatibility are certified. Do not roll back or redeploy a docs SHA
to fix database availability. The opt-in config names `poker-anime-gacha-web`
while the existing Worker is `poker-game`. Confirm an explicit target and
rollback in a separate approval before publishing. The G1 preview is separate.

### Recovery observed during P1

The cluster became available during inspection. The agent did not resume
it or trigger a deployment. The observations below supersede the earlier
pause, startup and readiness results for current status only.

- **DEC-BE2 / P1 · 22:46 · pass.** After merged CI, Render marked
  [deploy #79](https://dashboard.render.com/web/srv-db6dl0ss728c7384lhq0/deploys/dep-dcnu1ntckfvc739bpia0)
  live at `cdc88f66`. Dashboard flags still showed admission enabled and
  economy writes disabled. Preserve the previous deployment ID above as a
  rollback candidate only. Check health and compatibility before any use.
- **DEC-DB2 / P1 · 22:45–22:47 · pass for access.** Active AWS Singapore
  Free replica set, 7/500 connections at overview inspection. Playtest
  database 62.16 kB data, 25 collections and 47 indexes. The cluster also
  contains sample data. The chart showed a 512 MB limit without a reliable
  current total. Verify aggregate headroom before a write window.
- **DEC-AB2 / P1 · 22:46:19 · pass for projected baseline.** An unsaved
  Data Explorer aggregation returned exactly A and B verified, each with
  one wallet at 0 tickets and revision 0. No earnings row for UTC Dec 26,
  so 20 tickets of allowance each. No owned items, equipment, banner
  progress, ledger, reward or purchase receipts, active participants,
  active memberships or non-left room memberships for either. No global
  active participants or active memberships. No exact-name Verification
  Probe C. No other accounts classified for reuse. Migrations 1–7,
  `celestial-v1` hash matches the October record, one unexpired authority
  at epoch 44. No observed A/B progression delta. This point-in-time
  projection does not certify a full audit or replace authenticated tests.
  Recheck at entry with the then-current UTC day.
- **DEC-HTTP2 / P1 · 22:47 · pass for app, blocked for Godot.**
  `scripts/smoke-deployment.mjs` returned shell 200 and readiness ready.
  `/club/` still ended at 404. No cold-wake timing claim. Before A1
  confirm inbox ownership and C disposition, bind a window and recheck
  controls. Godot needs separate target confirmation and release approval.

### Five proposed windows — none authorized

All use the operator (user), targets and controls above. Require fresh exact
CI, active configuration and artifact IDs, rollback compatibility, approval
reference, actual Bangkok start/end, verified account baseline and no unrelated
participants at entry. Rebind any changed deployment before approval. Times
are proposed attended limits. No packet inherits permission from this read.
Stop on drift, privacy, authorization, recovery or accounting discrepancies.
Drain safely, preserve evidence and keep uncertain writes closed. Restore and
read back original flags and triggers under the approved exit procedure,
then smoke and audit. Do not reset accounts or compensate manually.

| Packet | Scope, proposed limits and persistent effects | Entry blockers and exit |
| --- | --- | --- |
| A1 account/mail | 90 minutes, A/B/C, max 12 sends (3 planned and 1 justified retry each), no pulls. Use the October sequence below for C verification and A/B resets, revocation and switching. At most one new C, auth/challenge records only plus normal C initialization. | Resolve recovery, ownership, C choice and sender risk. Stop on delivery failure. Retain old probes through revocation check, then sign out and verify unchanged A/B progression. |
| G1–G3 play | 180 minutes, A/B, zero sends, one five-ticket earned single per account (two total). Standard hands, privacy, upgrade, cap, timeout and practice checks, one controlled pull reply loss, equip and return. Hands, ledger, receipts and inventory persist. | Require A1, headroom, approved global economy deployment and human-run recovery tool. Stop on uncertain receipt. Reconcile once, drain and restore controls. |
| R1–R3 recovery | 180 minutes, A/B, zero sends or pulls. Natural idle/wake and authenticated reconnect, separately approved unfinished and committed hand replacements. Retain committed results and audit aborted hands. | Require gameplay evidence and scoped recovery approval. Stop on loss of containment or ambiguous commits. Verify one authority before reopening. Blocked variants below excluded. |
| R4 backup | One attended operator day, A/B, no sends or purchases. Quiesce all writers, audit, create encrypted dump and manifest, restore only to isolated local runner, check auth and receipt replay. | Requires writer-stop approval, purchased content, private key/storage and isolation proof. Preserve prior good archive on failure. Verify cleanup before approved reopening. |
| F1/X1 friends | 180 minutes, six consenting humans, zero sends, one earned single across group. Use five verified earned tickets or play more qualifying hands within the window. Two hands from zero cannot fund a pull. Use [G7.6 worksheet](g76-friends-session.md) for phones, desktop, two hands, reconnect and saved progression. | Require P1–R4, hosted Godot, named attendees, free-tier acceptance and a separate approved global economy deployment after drain. Read back enabled before play. Drain again, restore and verify writes disabled, smoke, audit and certify post-session backup. |

**Method decisions.** The [Render Free limitations](https://render.com/docs/free)
and observed configuration supply no approved process-specific control.
Keep three separate blockers. The operator must obtain a contained method
and approve its restoration before scheduling each. Abort on any unrelated
impact or missing commit proof.

- R2 overlap needs an identified old writer held across a new lease, a
  rejected stale commit and independent lease/ledger evidence. Release
  the hold and verify one writer. Rolling deployment alone cannot prove it.
- R2 lost acknowledgement needs selective suppression on one settlement
  after independent receipt proof. Restore delivery and reconcile the same
  command once. The G3 purchase runner exercises a different operation.
- R3 needs reversible isolation of one running backend's database path,
  followed by lease, receipt and ledger checks after reconnection. A paused
  shared cluster and startup DNS failure do not satisfy this test.

## Task 1 preflight started — 2026-10-23 Bangkok

User requested execution after the named read-only Render/Cloudflare/Atlas/Brevo
preflight was explained. This authorizes current provider inspection, not mail,
account changes, deployment, gameplay, backup or fault execution. Work starts on
`codex/m5-hosted-preflight` from clean, freshly fetched `origin/dev` `a181a076`.
PR #37 is merged; its earlier draft/pending statements below are historical.

Current repository candidate: `a181a07658e55462d22ebbd29009436ff94e73af`.
[Merged-dev CI 39615760009](https://github.com/24-HUB/poker-game/actions/runs/39615760009)
and its [verify job](https://github.com/24-HUB/poker-game/actions/runs/39615760009/job/119276224168)
were inspected in GitHub and show success. The job includes frozen install,
uncached backend build, disposable migrations, aggregate checks, backup/restore
rehearsal, Worker build and full Chromium acceptance. PR #37 final run
[39615094415](https://github.com/24-HUB/poker-game/actions/runs/39615094415)
is also listed successful. No CI rerun or local application suite ran here.
The changes from `a76e51da` to this candidate are documentation only; this does
not establish the live provider binary or authorize a documentation-only deploy.

### Fresh observations and remaining entry conditions

| Surface | Observation | Remaining requirement |
| --- | --- | --- |
| GitHub | Merged candidate CI successful; authenticated browser available. Connector requests connection. | Preserve browser evidence; do not rerun CI merely for preflight. |
| Brevo | 300/300 daily emails left; one verified sender. Private comparison confirms configured backend sender matches. Sender name `pkgacha.support`; freemail/DKIM/DMARC compliance warning remains. | Delivery is unproven; preserve the warning and stop on delivery failure. No sender address is retained in Git. |
| Render | Human signed in. Free Singapore service, live deploy `dep-dbccv50473hc73ab35og`, commit `a181a076`. Auto-deploy After CI Checks Pass; Blueprint Auto Sync Yes on `dev`/`render.yaml`. | Keep these controls unchanged for read-only preparation; drain/restore only in a separately approved disruptive window. |
| Cloudflare | Human signed in. Active Worker `e4cfba62` at 100%, based on `0d4ae28a`; builds disabled, production branch `dev`, no cron/queue triggers or deploy hooks. Public/backend origins match the named pair; proxy secret remains encrypted. | Recheck before each window. No runtime source changes in web/server/contracts between the observed revisions; this source comparison supports compatibility, not a claim of artifact identity. |
| Atlas | Human signed in. Named FREE Cluster0 active, MongoDB 8.0.34; 143.78/512 MB (28%), backups/autoscaling off. `poker_playtest` has 25 collections/47 indexes. Temporary provisioning user and its dated temporary IP rule absent; current IP not allowlisted. | Existing Data Explorer supports projected reads. Do not renew direct access. Retained custom-role definition not re-inspected; user/rule absence does not claim deletion of that definition. |

The human completed the three provider sign-ins after the initial login blockers.
No credential, role, allowlist, expiry, configuration or game account was changed
by the agent. Render/Atlas plugins were discovered but are not connected; the
existing browser is the read-only path. Render usage: 18.7/750 instance hours,
39 MB/5 GB bandwidth and 12/500 pipeline minutes used. Cloudflare: 27/3,000 build
minutes this month and 4.36k requests October 1–23; these are observed dashboard
windows, not a daily request-quota certification.

### Projected account baseline and public smoke

At **21:39:47 Bangkok**, a read-only Data Explorer aggregation returned exactly
Playtest A and B, both verified. Each has one wallet, balance **0**, revision **0**;
no daily-earnings row for UTC 2026-10-23 (earned **0**, allowance **20** under v1).
For each, ownership, equipment, pull/reward receipts, ledger, banner progress,
active participants, active membership and non-left memberships are empty.
Global active participants/memberships are empty. Schema IDs **1–7**, catalogue
`celestial-v1`, hash `caab399fb53144bc13691265fb3e5e2e9b2c9d7bb9e53525d521cb9314a63324`.
One authority row is live at epoch **38**. No exact-name `Verification Probe C`
exists; other unverified accounts were not classified for reuse. The pipeline
excludes private identifiers, addresses, passwords, sessions and cards; it was
not saved to the shared query library. This is a projected baseline, not a
global transactional economy audit or fresh authenticated A/B browser session.

The first two bounded `node scripts/smoke-deployment.mjs` attempts returned shell
200 but failed because readiness was not JSON. Render logs then showed a cold
startup running pinned pnpm and `node dist/main.js`. Subsequent sanitized reads
returned direct `/health/deploy` 200 JSON `ok` and Worker `/api/health/ready` 200
JSON `ready`. The final normal smoke passed **shell 200 / readiness ready**.
The earlier expired epoch-37 lease became live epoch 38 after wake. This evidence
is consistent with cold startup; no application defect is established and no fix
was applied. Natural idle timing and the 90-second R1 bound were not certified.
Rollback deploy `dep-dbcccc3m8hqs73bnr2l0` (`a76e51da`) is listed successful;
its runtime source matches this candidate, but no rollback was executed.

### Proposed first executable packet: account/mail only

Targets: the named public Worker at `e4cfba62` and Render live deploy above,
Atlas `poker_g/Cluster0/poker_playtest`, and the privately matched verified Brevo
sender. Recheck artifact/flags, sender/quota, source baseline and no unrelated
participants at entry. Operator: the user; proposed window: **90 attended minutes
starting only after explicit approval and all private inputs are ready**. Record
actual start/end and approvals before execution; expiry ends the window.

Preserve A/B. Proposed C disposition: create one dedicated `Verification Probe C`
through normal signup with an operator-owned new alias, after confirming no
suitable unverified account should be reused. The human supplies inbox aliases,
passwords, registration code and email codes directly in the private forms.
Maximum **12 sends total / 4 each A/B/C**: nine planned (C verification three,
A reset three, B reset three), one explained delivery retry per alias. Follow
spec section 5's actual ten-minute expiry, at-least-60-second resend, supersession,
reuse rejection, post-verification password sign-in, old HTTP/socket revocation
and account-switch isolation sequences. Retain old contexts until revocation is
observed. Never start poker sessions, play hands, pull, equip, change providers or seed
progression as part of this packet.

Expected persistent effects: at most one new C account and its normal auth/wallet
initialization, bounded challenges/rate records/email, A/B password/session changes
performed by the human; A/B economy/progression stays unchanged. Stop on sender,
recipient, quota, artifact, delivery, revocation or progression mismatch, or any
unexpected participant/write. Do not compensate by recreating A/B or altering DB
records. Preserve diagnostics and uncertainty; sign out probes only after their
required revocation checks, recheck unchanged provider controls and record X1.

**Pending before this packet can run:** operator confirmation of A/B inbox
ownership, C reuse/new-account choice and owned alias entered privately, mail
distribution/window approval, human readiness and fresh entry checks. It is a
concrete proposed scope, not an active authorization. The other four packets
below retain these current resource/baseline pointers but still lack their own
required approvals/windows, legitimate purchase baseline or human participants.

### Dated evidence rows

| id | gate | candidate | environment | Bangkok timestamp | alias/operator | precondition | action | expected/observed invariant | result | evidence reference | next action |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| PRE-23-CI | P1 candidate | a181a076 | GitHub | 2026-10-23 21:24 | agent | clean fetched branch | read merged CI/job | success; no rerun | pass | CI/job linked above | preserve candidate binding |
| PRE-23-PROVIDERS | P1 inventory | a181a076 / e4cfba62 | named providers | 2026-10-23 21:30–21:41 | agent / human sign-in | read-only authorization | inspect artifacts, controls, quotas, access | inventory recorded; temporary direct access absent; no settings changed | pass | provider table above | recheck at window entry |
| PRE-23-BASE | P1 source baseline | a181a076 / e4cfba62 | Atlas Data Explorer | 2026-10-23 21:39:47 | A/B / agent | existing dashboard access | projected read-only aggregation | wallets 0/revision 0; no progression/membership; live epoch 38 | pass | projected baseline above | private inbox/C inputs; no global audit claim |
| PRE-23-COLD | P1 smoke attempts | a181a076 / e4cfba62 | public Worker | 2026-10-23 21:37–21:38 | agent | bounded GET smoke | first two readiness requests | shell 200; readiness not JSON | fail | smoke results/startup logs above | diagnose startup; keep R1 timing open |
| PRE-23-WARM | P1 smoke | a181a076 / e4cfba62 | public Worker / Render | 2026-10-23 21:39 | agent | startup observed | direct health then normal smoke | JSON health ok/readiness ready; normal shell 200/readiness ready | pass | sanitized diagnostic/normal smoke above | does not certify natural idle/R1 |
| PRE-23-METHOD | R2/R3 feasibility | a181a076 | Render Free | 2026-10-23 21:42 | agent | current tier/docs | evaluate distinct methods | no approved process-specific trigger/restoration | blocked | method matrix below | operator method/scope decision before F1 |

### Fault-method feasibility decision

[Render Free documentation](https://render.com/docs/free) was rechecked October 23:
Free excludes shell access and scaling beyond one instance. Its
[deployment documentation](https://render.com/docs/deploys) distinguishes restart
of the same commit/environment from a configuration deploy. These capabilities
do not supply a controlled process-specific fault method or current account state.

| Required variant | Missing method/evidence | Decision and exact next action |
| --- | --- | --- |
| R2 controlled stale-authority overlap | Named old/new processes, a controllable trigger that leaves the old process attempting a fenced write, independent commit proof, and bounded abort/restoration. Ordinary rolling deployment is insufficient. | **Blocked**. After service inspection, the operator must approve a feasible process-specific method or decide an explicit scope change; no drill is authorized by this record. |
| R2 settlement commit with lost acknowledgement | Named settlement request/process, selective acknowledgement suppression after independently observed commit, same-command recovery and restoration. The merged cosmetic-pull response runner proves a different G3 case. | **Blocked** pending that distinct method and window; do not count a lost pull response or ordinary restart as settlement evidence. |
| R3 runtime database loss | A process-local way to interrupt and restore DB access while the backend remains running, with no shared Atlas disruption; independent ledger/receipt audit and abort conditions. Startup DB failure is insufficient. | **Blocked** pending a safe method. Do not revoke shared credentials, alter shared Atlas networking, or add a public fault endpoint. |

P1 remains **in progress** until the relevant executable packet fields are
resolved; provider inventory and the A/B baseline are now observed. A1–X1 remain
open. No mail, password reset, signup, gameplay, purchase, deliberate restart,
backup or deployment ran. Next: obtain the first packet's missing human inputs
and named approval; recheck freshness before A1. R2/R3 stay blocked and prevent F1
and M5 closure, while independently approved earlier stages may proceed.

## Post-merge check and forward plan — 2026-10-21

PR #35 is merged as `a76e51da7a48daadb46b24d76697a88da0187475` on `dev`,
confirmed by a fresh origin fetch and GitHub's merged event. Its final head
`7fa334d4` has successful [CI 39611351308](https://github.com/24-HUB/poker-game/actions/runs/39611351308),
including the verify job's aggregate checks, backup, Worker packaging and full
Chromium suite. [Merged-dev CI 39611611127](https://github.com/24-HUB/poker-game/actions/runs/39611611127)
also completed successfully. No formal PR #35 reviews were displayed; earlier
PR #36 fix evidence is retained below. No local app tests were rerun for this check.

The [post-merge plan](../superpowers/plans/2026-10-21-post-merge-release.md) is now
the forward sequence. Existing detailed sequences/tooling remain authoritative;
the merge-first prerequisite is satisfied. Provider/config/account/mail freshness
and live gates are unchanged and open. No private provider/source action,
mail, gameplay, deployment or backup ran. Dated unmerged/pending statements below
are historical. Current planning branch: `codex/post-merge-release-plan`.

## Historical implementation handoff

Implementation requested for [PR #35](https://github.com/24-HUB/poker-game/pull/35).
The [specification](../superpowers/specs/2026-10-19-m5-completion-design.md) and
[plan](../superpowers/plans/2026-10-19-m5-completion.md) govern execution.
This approves preparation/local implementation; live packets below still need
their named approval, current inventory and human inputs. No live operation ran.

Branch: `codex/m5-operator-tools`, based on freshly fetched `origin/dev` `4f1e0e9b`.
Implementation: draft [PR #36](https://github.com/24-HUB/poker-game/pull/36),
executable commit `9f224b6e`. User merges manually.
PR #35 remains open/unmerged. Its two approved reference documents are included
on this branch so the implementation is reviewable directly against dev.
Merged-base [CI 39135639483](https://github.com/24-HUB/poker-game/actions/runs/39135639483)
rechecked completed/success on October 19. This does not certify new executable code.

## Evidence register

| id | gate | candidate | environment | Bangkok timestamp | alias/operator | precondition | action | expected/observed invariant | result | evidence reference | next action |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| PRE-01 | P1 | 4f1e0e9b | GitHub | 2026-10-19 20:32:07 | agent | current fetch | inspect merged CI | completed/success | pass | linked CI above | verify tool candidate separately |
| TOOL-01 | G3 method | working branch before 9f224b6e | disposable local | 2026-10-19 19:52:45 | synthetic accounts | local replica set | collection Chromium rehearsal | one committed pull, same receipt, single debit, equip/next hand/re-login | pass | existing collection.spec.ts using shared protocol | final code/full Chromium passed; live G3 remains gated |
| TOOL-02 | R4 method | 9f224b6e | Docker network none | 2026-10-19 20:23:18 | synthetic fixture | no source material | inspect namespace/mounts/routes/TCP | egress denied, unsafe configuration rejected | pass | restore-account-check.test.mjs containment case | real age two-account rehearsal passed in aggregate; real archive pending |

Historical A/B creation and baseline remain in the
[October 18 execution record](2026-10-18-friends-playtest.md). Their wallets,
sessions, quota, membership and temporary credential expiry have **not** been
rechecked this session. Do not recreate accounts or infer unchanged progression.

## Prepared stage packets

All packets target Worker `poker-game` at
`https://poker-game.nearyou1474.workers.dev`, Render `srv-db6dl0ss728c7384lhq0`
(Blueprint `exs-db6ddjnlot8c739prvmg`) and Atlas `poker_g / Cluster0 / poker_playtest`.
These are pinned identities, not freshly observed artifact/configuration values.
Before approving an executable window, record current Worker version, Render
deployment/configuration IDs, merged executable candidate/CI, rollback compatibility,
original flags/triggers, operator and start/end times. A missing field blocks entry.

| Packet | Actions and maximum effects | Entry still missing | Stop and restore |
| --- | --- | --- | --- |
| Account/mail | A/B normal reset, old HTTP/socket revocation, sign-out/switch; dedicated unverified C native verification. At most 12 sends: 3 planned + 1 justified retry each A/B/C. Human submits passwords/codes. | Current private sender/verified-sender comparison and quota; owned inboxes; C disposition; fresh A/B baseline and expiry inspection; approval naming revised send distribution/window. | Stop on target, delivery, quota or progression mismatch. Preserve old sessions until revocation checked; no account reset/re-provisioning. |
| Gameplay/economy | Two humans play consecutive fold/showdown hands; qualify through normal actions to cap boundary; separate timeout/practice zero checks. Human earned single pulls for A/B, one observed response loss, equip/return. Minimum planned pulls 2, one per alias, exactly 5 tickets each; no rerolls to manufacture rarity. | A1, current allowance/source audit/no unrelated participants; exact economy-enabled deployment and restored controls; approved human-run headed runner. | Stop on privacy/chip/reward/debit mismatch or uncertain receipt. End/drain; restore/read back exact prior startup flags and deploy triggers; smoke/economy audit. |
| Restart/fault | Natural unprobed idle/wake, transient network, separate unfinished-hand and post-settlement restarts. | Named operator/window and current flags/triggers; no unrelated players; exact restart deployment. Controlled overlap/lost-ack and process-scoped DB fault methods remain unsupported. | Abort uncertain writes; drain and restore original controls. Ordinary restart cannot pass runtime DB-failure/controlled-overlap gates. |
| Backup/restore | Stop every source writer and automatic wake/deploy source; audit, encrypted post-purchase dump and manifest; network-none authenticated restore with A/B copied login and receipt replay. No source restore. | Passed purchased-content baseline; exact writer-stop/reopen approval; image candidate/CI/manual merge, key/storage references, archive checksum, private encrypted full manifest and actual backed-up passwords/receipts. | Preserve previous good archive on any failure; no certification or reopen until containment, manifests, auth/progression and economy pass. Restore/read back prior source controls only through approved reopening. |
| Friends/exit | Six distinct humans, all seats, two hands, phone/desktop, reconnect and group earned pull/equip/return; drain, controls, smoke/audit and certified backup. | All P1–R4 passed; participants' consent/devices; named new operator/window and bounded pull count; operator free-tier acceptance. | Stop on blocking defect; retain unresolved issue; do not reopen questionable writes. No agent sends invitations to friends. |

## Gate status

**2027-01-01 update.** [A1 functional checks closed with an exception](#a1-closeout--2027-01-01-utc).
Refresh P1 before G1–G3. G7.5 publication remains on hold for the hosted
backup drill. No other gate advanced during this account check.

### Earlier tooling session

P1 is incomplete: candidate CI is known, but provider/account/mail inventories and
live packets lack current evidence and approval. A1, G1, G2, G3, R1, R2, R3, R4,
F1 and X1 are **not run this session**. R2 controlled overlap/lost-ack and R3
runtime DB failure remain **blocked on a safe process-specific method**; the Free
service has no assumed shell/network control. Local tests do not waive these gates.
M5 is not complete and friends readiness is not granted.

Independent local tooling proceeds while these live prerequisites remain open.
One task PR owns this implementation; user merges manually. A real-archive run,
provider deployment or gameplay is not authorized by that PR's creation or merge.

## Local implementation verification

- Frozen install passed with Node 22.16.0 and pnpm 10.33.0.
- `pnpm check` passed on `9f224b6e`: 544 tests, all typechecks and configured
  contracts/engine/Nest/Next production builds. Includes operator 5/5 and restore
  4/4. No lint script exists.
- `pnpm test:backup` passed 1/1 using generated encrypted data and disposable
  authenticated MongoDB. PowerShell 7 parser and JavaScript syntax checks passed.
- Shared real collection Chromium rehearsal passed before the aggregate run;
  final full Chromium suite passed 35/35 in 4.2 minutes. The strengthened wrong-identity
  guard was separately rerun with the operator tests: 5/5 passed.
- [Executable-candidate CI 39259100767](https://github.com/24-HUB/poker-game/actions/runs/39259100767)
  completed/success, including aggregate checks, backup, Linux Worker bundle
  and the full Chromium suite. Later test/evidence heads are not covered by that
  run and need their own result.
- The real age pipeline uses generated account data, identity material and an
  encrypted archive/manifest. It passes normal auth/receipt replay/economy and
  rejects absent purchase content, checksum mismatch, ciphertext corruption,
  invalid dump, pre-app manifest mismatch and actual unsafe Docker configuration.
  Windows used the existing operator-managed age 1.3.2 executable on a task-local
  PATH; CI installs age for disposable rehearsals. No operator archive was read.
- A network-none namespace makes Chromium infer offline despite working loopback.
  The restore-only context supplies an online UI hint; actual Docker settings,
  routes and failed external TCP access are verified before and after execution.
  This is local R4 method evidence, not hosted network-recovery acceptance.

Independent read-only review found two Important issues, both addressed:
the rehearsal now calls the production age streaming/checksum/namespace pipeline,
and unresolved terminal-loss cleanup retains the original browser in memory.
The unconditional-close regression was observed red, then green; it reloads the
same receipt with one debit until human closure. A separate regression caught
and fixed removal of a still-executing route, which could forward twice.
Real-browser guards and the full Mongo-backed collection flow cover that fix.
Image provenance uses a clean allowlisted Git archive and matching candidate
label; local Docker/operator trust is required, not a cryptographic attestation.

Automatic approval review **rejected** opening the signed-in Render service
dashboard: private provider/account metadata inspection was considered outside
this implementation approval. No alternate provider-access channel was attempted.
Read-only P1 access to the named Render/Blueprint, Cloudflare Worker, Atlas
project/cluster and Brevo sender/quota must be explicitly approved before that
inspection resumes. Available browser inventory had no retained A/B/provider tabs;
session/account freshness and actual temporary-access expiry remain unverified.

Known provisioning-test path-with-spaces portability minor remains owned by a
future Codex defect task: reproduce in a disposable spaced checkout, then fix
only that regression through its own PR. It does not block use of the currently
verified space-free checkout. No hosted product defect was reproduced here.

Final origin fetch confirms dev remains `4f1e0e9b`, contained by this task branch
(0 behind). Complete task diff and whitespace reviewed; 21 local links and the
checkpoint mirror pass. Generated Next dev declarations were restored to the
previously tested production references. User merges manually; PR remains draft
for the later evidence/test head CI result and the explicitly open M5 work.

## PR #36 comment follow-up

Comment 6268654341 is addressed in `89976560`: Playwright automatic signal
closure is disabled for SIGINT/SIGTERM/SIGHUP, and restore success now requires
verified absence of both task containers. Removal attempts continue after an
individual failure; incomplete or unverifiable teardown produces sanitized
`CLEANUP_INCOMPLETE` recovery instructions through the CLI and PowerShell wrapper.
Both reported failures were reproduced before fixing them. Real browser signal
regressions pass 7/7; real age restore plus cleanup regressions pass 9/9,
including a successful account check whose deliberately failed teardown rejects.
The retained generated-data workloads were removed by the recovery helper.

At this executable commit, frozen install and `pnpm check` pass 551 tests,
all typechecks and configured production builds. Backup rehearsal passes 1/1.
Affected collection Chromium passed 1/1 (52.8 seconds). Review-fix CI
[39263455539](https://github.com/24-HUB/poker-game/actions/runs/39263455539)
is running; prior b7249420 CI completed successfully. The user has marked PR36
ready for review; the earlier draft description above is historical. Hosted M5
acceptance remains open. User merges manually.

## PR consolidation — 2026-10-21

At the user's request, PR #35 now owns both the original plan and implementation,
including both review fixes from PR #36. Continue on `codex/remaining-m5-plan`;
PR #36 is superseded and its branch/review history is retained. Neither PR was
merged. Dated PR #36 references above describe the earlier work.

Final implementation CI [39264756336](https://github.com/24-HUB/poker-game/actions/runs/39264756336)
and review-fix CI [39263455539](https://github.com/24-HUB/poker-game/actions/runs/39263455539)
were rechecked completed/success. Executable files are unchanged by this branch
consolidation; only documentation conflicts and current handoff pointers changed.
New-head CI remains pending. All hosted acceptance gates retain their prior state.
