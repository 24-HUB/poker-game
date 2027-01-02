# Two-player test on one computer

**Preparation only · 2027-01-02.** The operator selected two people with
separate browser profiles. The assignments below are proposed. The host
creates the room. Each person controls only their own player.

| Player | Suggested Chrome profile | Role | After approved play |
| --- | --- | --- | --- |
| Playtest F | Existing game profile | Host | Ordinary single pull |
| Playtest E | Separate, unsynced profile | Guest | Single pull in the recovery runner |

## Before anyone creates a room

- [ ] Confirm both people are present. Use Chrome's profile menu to switch
  profiles. A second tab or window in the same profile shares the login.
  Keep the operator's Atlas, hosting dashboards and recovery inbox private.
- [ ] Open [Collection](https://poker-game.nearyou1474.workers.dev/collection)
  in each profile. Sign in privately. Reload both and confirm **F** in one
  and **E** in the other. Stop if switching either changes both. Record each
  balance, remaining allowance and equipment in the private worksheet.
- [ ] Practice the handoff in the lobby. Put each profile on its own Windows
  virtual desktop. Keep the other player facing away. After acting, turn
  away and switch desktops with **Win + Ctrl + Left/Right** while both
  people look away. Only the incoming player looks back after the switch.
  Avoid window previews, screen sharing and recordings. The current
  [turn clock](../../apps/server/src/modules/rooms/game.service.ts) allows
  30 seconds for a new human turn. Stop if either person sees the other's
  cards or switching takes too long. Use separate devices in that case.
- [ ] Complete the [entry worksheet](2026-10-19-m5-completion.md#two-player-release-worksheet).
  Require current deployment and rollback references, approved audit access,
  a clean snapshot, no unrelated players, one live authority and a named
  operator with an agreed cutoff. Obtain separate approval for persistent
  play and any global settings changes. Verify actual flags after deployment.

## After approval

1. **F** selects **Create Room**, fills in **Room title**, then chooses
   **Create private room** and **Copy invite code**. **E** uses **Join Room**
   → **Invite code** → **Join private room**. Keep the invitation private.
   Confirm two connected, seated humans, no bots and only F can start or
   rotate the invitation.
2. **F** selects **Start poker session**. Follow the active player's prompt.
   Check that each profile shows only its own hole cards before a reveal.
   Record a fold and a showdown in consecutive hands. To reach showdown,
   the first actor can call the blind and both can check when offered
   through the river. For a fold, note who actually acted. The winner can
   receive zero tickets if the opponent folds before the winner acts.
3. **E** checks reconnect in the same profile. Reopen the room after
   disconnecting and confirm private cards return without reading them aloud.
   Open a second E tab for the takeover check. Choose **Use this tab to play**.
   The previous tab must lose betting control. Close the stale tab. Keep
   transport upgrade and outsider checks open until independently observed.
4. **Both** record UTC hand completion, contributions, payouts, manual actions,
   reward reasons and wallet deltas in the worksheet. Conserve 2,000 chips
   under current defaults. Test timeout before reaching the cap. Check
   participation priority at 19 earned and zero at 20. If a bonus skips 19,
   defer that boundary. Keep mixed-bot practice separate.
5. **F** uses **Room options** → **End after this hand** before the final
   action. Check standings and leave normally. Reconcile receipts before
   spending. Only if approved and each has earned at least five tickets,
   follow [G3](2026-10-19-m5-completion.md#g3--spend-only-earned-tickets).
   E waits for **Armed** in the separate operator browser. Each player opens
   once. If a result is uncertain, preserve the original browser and request,
   stop purchases and reconcile. Never repeat a pull to test recovery.
6. Verify equipment after re-login and in the next approved hand. Drain and
   check room membership, final audit, prior deployment controls and public
   readiness. Sign out of both profiles when finished. Keep invite codes,
   private cards, credentials, network frames and receipt IDs out of Git.

**Stop** on a privacy failure, wrong identity, unexpected player, unexplained
chip or ticket change, uncertain purchase or cutoff. Stop new actions and
notify the operator to reconcile and restore the approved controls.

## Rehearsal evidence · 2027-01-02

Five local Chromium tests passed on `cf2575e8` with a disposable replica-set
database. They covered joining and tab control, heads-up reconnect and card
privacy, showdown and fold results, bot practice versus human rewards, and
an interrupted pull through recovery, equipment and sign-in. Automated
browser contexts do not test the physical handoff or certify hosted play.

Public smoke returned HTTP 200 for the shell. Readiness initially timed out
and then returned a non-JSON response. Subsequent full checks returned 200
and ready at 14:36 and 14:38 UTC. The cause was not established. Repeat
immediately before entry and stop if readiness fails.
