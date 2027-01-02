# Private release checklist

**A1 closed with a timing exception · 2027-01-01 Bangkok.** [Hosted results](releases/2026-10-19-m5-completion.md#a1-closeout--2027-01-01-utc).
Both probes finished their respective checks signed out with zero active
sessions and unchanged progression. Final socket results were reported
by the operator. C's December 31 delivery and reset fell outside the
approved window. Retain this exception for review before gameplay.

**G1–G3 blocked · 2027-01-01 Bangkok.** [Read-only preflight](releases/2026-10-19-m5-completion.md#g1g3-read-only-preflight--2027-01-01-utc)
confirmed the A/B baseline. Passwords are unavailable and the full
read-only audit lacks connection access. No reset or account substitution.
The [two-player worksheet](releases/2026-10-19-m5-completion.md#two-player-release-worksheet)
requires refreshed deployment evidence, two humans and separate approval. Use the existing
public app for G1–G3. Keep G7.5 on hold pending the hosted backup drill.
R4 needs real earned purchases. Controlled overlap, lost settlement
acknowledgement and runtime database isolation still lack approved methods.

**Historical P1 hold · 2026-12-26 Bangkok.** See the [hosted inventory and recovery sequence](releases/2026-10-19-m5-completion.md#p1-hosted-refresh--2026-12-26-bangkok).
Atlas recovered from an inactivity pause. Render deployed #79 automatically
after CI and public readiness recovered. Godot still returns 404. Recheck
health, artifacts and projected data before any approved live window.
No hosted gate advances on public shell or CI success alone.

**G7.6 Godot friends session · pending.** The [operator worksheet](releases/g76-friends-session.md)
and [player questionnaire](releases/g76-player-feedback.md) are ready for
an approved six-person window after P1 through R4 pass. No responses or
hosted acceptance results have been recorded for this candidate.

The current forward sequence after merged PR #35 is the
[post-merge M5/private-release plan](superpowers/plans/2026-10-21-post-merge-release.md).
It retains the approved contracts in the
[remaining M5 specification](superpowers/specs/2026-10-19-m5-completion-design.md)
and [implementation plan](superpowers/plans/2026-10-19-m5-completion.md).
These documents preserve completed evidence and identify the approvals/methods still
needed; writing them supplies no new hosted pass or live-action authorization.

Use this checklist for a specific candidate revision. Record actual evidence beside
each gate; unchecked items block release. M0-M4 are merged locally, but the full M5
friends release is not verified. Deployment and live database actions require the
operator's explicit authorization as described in [deployment.md](deployment.md).

## Candidate record

- October 23 Task 1: PR #37 is merged as `a181a076`; its
  [merged-dev CI](https://github.com/24-HUB/poker-game/actions/runs/39615760009/job/119276224168)
  is successful, including aggregate checks, backup/restore, Worker and Chromium.
  Current [preflight evidence and fault-method blockers](releases/2026-10-19-m5-completion.md#task-1-preflight-started--2026-10-23-bangkok)
  identify Render deploy `dep-dbccv50473hc73ab35og` at `a181a076`, Worker
  `e4cfba62` at 100% (builds disabled), matched verified sender and observed quota,
  and projected A/B source baseline (0 tickets, full allowance, no progression).
  Final public smoke passes after two non-JSON readiness failures during startup.
  P1 remains in progress pending executable window/input fields; R2/R3 methods
  remain blocked. No provider changes, mail, gameplay, direct source writes or
  backup ran. Historical candidate and approval statements below retain their
  original scope and dates.

- October 21 post-merge check: PR #35 is merged into `dev` as `a76e51da`.
  [Final PR CI 39611351308](https://github.com/24-HUB/poker-game/actions/runs/39611351308)
  and [merged-dev CI 39611611127](https://github.com/24-HUB/poker-game/actions/runs/39611611127)
  completed/success, independently observed in GitHub. The final PR job includes
  aggregate checks, backup rehearsal, Worker packaging and full Chromium acceptance.
  Historical pending/unmerged statements below describe earlier handoffs.
  Hosted artifacts/provider/account/mail inventory remain unverified this session;
  M5 gates remain open. The new plan is preparation only; user merges task PRs manually.

- Remaining M5 planning and implementation: [PR #35](https://github.com/24-HUB/poker-game/pull/35),
  `codex/remaining-m5-plan`. PR #36 is superseded; its implementation and both
  review fixes are preserved here. Verified executable `89976560`; implementation
  head `8d0fd7b6` CI 39264756336 completed/success, including full Chromium and
  Worker packaging. Local `pnpm check` passed 551 tests/types/builds, operator
  7/7, restore/cleanup 9/9 and backup 1/1; affected Chromium passed 1/1.
  Consolidated-head CI is pending. Current [execution packets/evidence](releases/2026-10-19-m5-completion.md)
  keep unobserved hosted gates open. Provider preflight still requires explicit
  read-only approval. User reviews and merges manually.

- Friends acceptance planning: [PR #34](https://github.com/24-HUB/poker-game/pull/34),
  [approved spec](superpowers/specs/2026-10-18-friends-playtest-readiness-design.md)
  and [approved implementation plan](superpowers/plans/2026-10-18-friends-playtest-readiness.md).
  [Current friends execution record](releases/2026-10-18-friends-playtest.md):
  preparation in progress, exact `fe654481` CI success and public smoke rechecked,
  loopback collection 1/1 passed. Render is now on `fe654481`; Worker retains
  `e4cfba62`/the compatible `0d4ae28a` binary. Worker builds are currently disabled,
  unlike the historical exit below. Existing progression is preserved. No new
  hosted acceptance gate passed. Package A is approved; the user requested new
  A/B accounts with inbox aliases, then requested direct database provisioning
  without verification mail. Scoped helper is locally verified; hosted A/B creation
  is explicitly reported as helper status `created` after `-Apply`; the earlier
  report was clarified as dry-run `planned`. Ordinary A/B sign-in and reload are
  independently verified in separate contexts: Playtest A/B, 0 tickets, 20 daily
  allowance, Alice/Club default equipped, all nondefault cosmetics Not owned.
  Projected source baseline confirms zero A/B receipts/progression/memberships,
  wallet revisions 0, migration IDs 1–7, catalogue celestial-v1, zero global active
  memberships/participants and one live authority. Full email lifecycle remains pending.
  Fresh public smoke passes shell
  200/readiness ready. Temporary-access continuation is approved;
  scoped role and six-hour
  current-IP rule are applied. Operator created the six-hour Cluster0-only database
  user; exact custom role and expiry read back. New-account setup is verified;
  mailbox verification acceptance remains blocked. The following
  maintenance observations retain their original date.
- Current execution: [2026-10-17 private-release inventory](releases/2026-10-17-private-release.md),
  implementing the plan in [PR #32](https://github.com/24-HUB/poker-game/pull/32).
  Candidate `0d4ae28a9c404de8d7d9db089543a60e1fe18673` has successful
  [exact merged-candidate CI](https://github.com/24-HUB/poker-game/actions/runs/38996688408/job/117290696108)
  and is the observed live Render and active Worker revision (Worker `483fb438`,
  100% traffic before maintenance). During the authorized attended window, a
  consistent encrypted source backup and isolated authenticated restore passed;
  migrations 001–007 are now verified after two successful runs. Durable
  progression is unchanged. Paired proxy-secret rotation and public smoke passed
  at 20:25 Bangkok; backend is online, original admission true/economy false and
  original provider automatic updates are restored. Hosted full-flow acceptance
  remains open. Older
  candidate records below are historical evidence, not current release approval.
- M5.1 CI/build correction merged in [PR #15](https://github.com/24-HUB/poker-game/pull/15).
  M5.2 local recovery implementation merged in [PR #16](https://github.com/24-HUB/poker-game/pull/16).
  [Merged dev CI](https://github.com/24-HUB/poker-game/actions/runs/37771118582)
  passed on `08e67c82` on 2026-10-08. Final release candidate remains pending M5 gates.
  M5.1 controls: `c4462714`, draft [PR #17](https://github.com/24-HUB/poker-game/pull/17)
  targets `dev`; inspect its final-head checks separately.
- Runtime: Node 22.16.0 and pnpm 10.33.0, pinned in the repository.
- Local gameplay acceptance: `d4c2373c`, draft [PR #18](https://github.com/24-HUB/poker-game/pull/18),
  base `dev`, from `5decc3eb` (controls PR #17 merged). Final-head candidate CI
  remains pending; local evidence below does not authorize deployment.
- Frontend adapter: OpenNext Cloudflare 1.20.6; Next.js 16.3.6.
- Reward policy: v1; catalogue: immutable `celestial-v1`.
- Environment classification remains pending. Operator selected `D:\PokerBackups`
  on the internal SSD on 2026-10-17; private ACLs and synthetic encryption/retrieval,
  wrong-key and tampered-file rejection passed. Operator reports successful
  handwritten-key recovery. Direct encrypted MongoDB stream and network-none
  authenticated audit preflights pass. Approved suspension/consistent source capture
  and retained-archive isolated restore passed at 20:06–20:10 Bangkok, with matching
  metadata/counts/fingerprints/economy. The exact results and next step are in the
  release record; restored-auth/full hosted acceptance remains open.
  The user is the backup
  operator; recovery/retention targets approved 2026-10-07 are in [operations.md](operations.md).

## Local and CI gates

- [x] Frozen install and `pnpm build:server` from fresh source without cached `dist`.
  Verified locally 2026-10-06; the old Render sequence failed before the fix.
- [x] Migration idempotency on a disposable MongoDB replica set, two successful runs.
- [x] `pnpm check`: 174 server, 68 web, 15 contracts, 18 engine and three script tests,
  typechecks and production builds passed locally 2026-10-07. No lint script exists.
  Controls candidate 2026-10-08 passed 191 server, 68 web, 15 contracts, 18 engine,
  29 economy and three script tests (324 total), typechecks and production builds.
- [x] Linux OpenNext Worker packaging on correction candidate `b614e003`.
- [x] Full Chromium suite in CI: accounts, rooms, takeover, restart, poker, tickets,
  interrupted pull recovery, equipment and persistence.
  Two local runs with `CI=true` passed 28/28 on 2026-10-07; [Linux candidate CI](https://github.com/24-HUB/poker-game/actions/runs/37617148673/job/112778136755)
  passed 14/14. Earlier Linux passed 13/14 and failed the collection actor wait.
  Recheck the documentation follow-up's final head before manual merge.
  Controls candidate's final local Chromium passed 14/14 without retries. The new
  limit exposed collection-test session leakage, fixed via real session completion.
  A separate transient restart assertion failed once; focused 6/6 and final full
  14/14 passed. Its exact cause remains unestablished; sanitized diagnostics remain.
- [x] Absolute game-clock deadlines survive early native callbacks and cancellation.
  Five deterministic regressions passed; real fixed-clock probe had zero early
  callbacks out of 500 (native probe before correction: 11 early). The exact
  earlier CI failure state was not captured; sanitized diagnostics are retained.
- [x] CI/build slice diff reviewed independently; no actionable finding. This is
  not a release-wide review of remaining M5 work.

CI does not upload traces, screenshots, video or raw browser reports. Keep local
captures private and redact cookies, tokens and private cards before sharing evidence.

## Remaining M5.1 work

- [x] Server-only session admission and economy maintenance controls with race tests.
- [x] One active session room globally, including concurrent starts and retries.
- [x] Committed receipt replay remains available while new purchases are blocked;
  admitted durable work resolves and committed balances remain intact.
  Locally verified 2026-10-08 with real replica-set and authenticated HTTP/Socket.IO
  tests on `codex/m5-maintenance-controls`. Production defaults keep
  admission/purchases closed when flags are absent. The current
  blueprint explicitly enables admission and disables purchases; inspected live
  values matched on 2026-10-17. Review the
  task PR and its final-head CI before integrating; these checks do not authorize deployment.
- [x] Two- and six-player play, disconnect/expiry/takeover, all-in and side-pot results,
  desktop and 360 px layouts, focus, contrast, touch and reduced motion inspected.
  Locally verified 2026-10-10: `pnpm check` passed 327 tests, typechecks and production
  builds; final Chromium under `CI=true` passed 16/16 with zero retries. New release
  flows passed three repeat rounds (6/6); existing real Socket.IO tests cover persisted
  expiry, revoked recipients and takeover. Six-account all-ins conserve 6,000 chips;
  heads-up reconnect restores private cards and new-tab control removes old-tab actions.
  Four hand/result captures at 360×800 and 1440×1000 were inspected. Keyboard raise
  has a visible focus outline and a 44×44 minimum target; reduced motion is exercised.
  Felt text's conservative contrast is 5.04:1 (previously 4.11:1).
  Disconnect publication and committed/ended pot projections were corrected with
  failing real-replica/transport regressions. Uncalled returns do not become side pots.
  One intermediate full browser run failed its caller selector; atomic DOM reads remove
  that race, but the original exact failure cause remains unproven. Sanitized diagnostics
  remain. Review's pot finding is resolved; no remaining actionable findings.
  These scoped checks are not an exhaustive accessibility certification.

## New pre-deployment UX gates — requested 2026-10-11

Resumed verification on `codex/m5-predeploy-ux`, 2026-10-12: responsive blockers
are corrected, actual mobile own-turn and 1280×720 visibility assertions pass, and
full local CI-mode Chromium is 19/19 with zero retries. Final aggregate passes 372
tests/types/builds, plus direct native history HTTP guard coverage. Restart recovery
passes at original bounds on fresh services; its earlier historical cause is unproven.
Linux CI on `6f358fa1` passed 374 aggregate tests, backup/restore, Worker packaging
and 19/19 Chromium at unchanged viewport bounds. See
[the verified run](https://github.com/24-HUB/poker-game/actions/runs/38196054989)
and `CHECKPOINT.md`. Automated gates are complete; owner review/merge stays manual.

Earlier passing gameplay evidence remains historical. The user requires these
additional improvements before production; implement and verify them before the
next hosted candidate using [M5.1a](superpowers/plans/2026-09-30-m3-through-production.md#m51a--required-local-playtest-ux-improvements-before-deployment).

- [x] Authenticated current-room recovery after refresh/sign-in; ordinary in-app
  navigation stays at the playing table, with explicit leave/sign-out and safe
  completion/restart/expired-session recovery.
- [x] Playing-room layout makes your cards, turn/timer, board/pot and betting controls
  readable on desktop/tablet/phone and meets the full
  [Poker Room UX/UI specification](superpowers/specs/2026-10-11-poker-room-ux-ui.md):
  compact header/options; stable caller-relative seats and dealer/blind markers;
  desktop table/actions visible together; mobile bottom panel/safe areas; no overlap.
- [x] Input/slider/presets share a validated legal amount with clear Raise-to semantics;
  updates preserve edits; pending/failure/reconnect states prevent duplicate/stale actions.
  Inline errors, keyboard/focus/labels and non-repeating timer announcements are verified.
- [x] Live hand number/blinds and on-demand completed-hand history use authorized
  server data, with privacy/pagination/account-isolation checks. Destination navigation
  uses deliberate leave, confirming only active-hand consequences; host ending stays visible.
- [x] Invitation generation displays/copies only the secure invite code; Guest joins
  by code; expiry, rotation, privacy and existing fragment-link compatibility remain verified.
- [x] Mock Host/Mock Guest can enter the loopback test stack without manual signup,
  email verification or credential typing; production has no fixture login/seeded accounts.
  Sign-in 403 errors no longer incorrectly report an invalid registration code.
- [ ] New candidate passes relevant regressions, full aggregate/Chromium and Linux
  Worker CI, with scoped visual evidence and a manually reviewed PR to `dev`.
  Automated/visual parts passed on `6f358fa1`; owner review and manual merge remain.

## Hosted and recovery gates

- [ ] Authorize the concrete Cloudflare/Render/Atlas playtest environment and revision.
- [ ] Verify Brevo delivery and recovery with the approved sender and existing accounts.
- [ ] Complete the friends loop through the public Worker using real test accounts.
- [ ] Exercise backend sleep, restart and reconnect; interrupted hands award no tickets.
- [ ] Verify proxy trust, private cards, account isolation and provider quota headroom.
- [x] Recovery targets/retention and backup operator approved 2026-10-07.
- [x] Local encrypted backup/restore drill with scoped credentials: collection
  metadata/counts, economy audit, restored sign-in, receipt replay, ownership/equipment
  passed. First drill restored in 777 ms, procedure 8,007 ms, zero fixture loss.
  See [operations.md](operations.md) for timestamp/checksum and measurement limits.
- [x] Selected local destination/key recovery: internal D: accepted by operator,
  synthetic tests passed; operator reports handwritten-key sample recovery success.
  Direct age stream and isolated authenticated read-only audit preflights passed.
- [ ] Perform authorized hosted backup/restore and compare actual loss/time to targets.
- [ ] Record known issues, rollback revision and compatibility, and release decision.

See [M5-M7 in the implementation plan](superpowers/plans/2026-09-30-m3-through-production.md)
for hosted, recovery, cutover and operations steps. The user reviews and merges the
task PR manually; merging does not authorize deployment.
