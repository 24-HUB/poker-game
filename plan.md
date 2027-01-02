# Poker Anime Gacha — Consolidated System Design

Updated: 2026-09-26
Status: **Consolidated planning baseline. The overall architecture, stack, and free-tier hosting direction have been accepted. Gameplay tuning defaults remain explicitly identified. Implementation and deployment have not begun as part of this design task.**

Design this application from a blank slate, using only the product requirements in this file. Existing code, repository status, historical architecture, migrations, and earlier implementation choices are not inputs to this design. This is the single system-design and handoff document: product scope, architecture, contracts, data model, deployment, verification, delivery sequence, and checkpoint are all included here. External documentation links are technical references; no other repository document is required to understand the design.

## System at a glance

Build a private two-to-six-player Texas Hold'em game for friends with a cosmetic anime collection. Each session starts with equal temporary poker stacks. Completed hands earn persistent tickets; tickets buy cosmetic pulls, and owned avatars/card backs can be equipped for later hands. Cosmetics never affect poker strength.

| Decision | Final direction |
|---|---|
| User experience | Sign in -> invite friends -> play consecutive hands -> earn tickets -> pull -> equip -> return later with progress intact |
| Frontend | Next.js App Router, TypeScript, Tailwind CSS, TanStack Query, and minimal Zustand live state |
| Backend | Separate NestJS application on Node.js, default Express adapter, Socket.IO gateway, explicit domain modules |
| Poker authority | Pure engine called by the backend; one serialized command queue per room; private cards projected per recipient |
| Persistent data | MongoDB via the official driver; replica-set transactions for completed hands/rewards and paid pulls |
| Hosting | Cloudflare Workers Free for frontend/proxy, Render Free for NestJS, MongoDB Atlas Free for persistence |
| Public access | One workers.dev origin; API and WebSocket traffic proxied to Render; browser uses secure session cookies |
| Reliability boundary | Reconnect restores a live room; backend restart aborts interrupted sessions; committed tickets and cosmetics survive |
| Launch budget/scope | $0 target within quotas, one active room initially, no purchases, trading, public matchmaking, or paid services |
| Delivery | M0 foundation -> M1 private rooms -> M2 poker -> M3 tickets -> M4 collection -> M5 friends playtest |

Sections 1–5 define the product and its initial tuning proposals. Sections 6–15 define how the system works. Section 16 defines acceptance evidence. Sections 17–18 record decisions and the checkpoint. Section 19 contains the M0/M1 implementation plan. Configuration values labelled as proposals are not silently promoted to individually confirmed user decisions.

## 1. Confirmed decisions

| Topic | Agreed direction |
|---|---|
| First audience | A small private group of friends |
| First release | Multiplayer poker plus a small anime gacha collection; pull, collect, and equip |
| Currency separation | Chips for poker; earned tickets for gacha |
| Ticket source | Playing poker only; no daily ticket claim |
| Ticket rewards | Participation rewards plus a win bonus |
| Poker chips | Fresh equal stacks for every group session, not every hand |
| Session length | Open-ended; the host decides when to end the session |
| Persistent progress | Tickets and cosmetics survive between sessions |
| Development | Primarily the user working with Codex; sequential milestones |
| Web framework | Next.js with App Router; React is its underlying UI library |
| Backend framework | NestJS, using its default Express HTTP adapter |
| Database | MongoDB |
| Playtest hosting | Cloudflare Workers Free frontend, Render Free NestJS backend, MongoDB Atlas Free database |
| Hosting budget | Target $0/month within free allowances; paid upgrades require a separate decision |

The product is Texas Hold'em with virtual currency and cosmetic-only gacha. No cosmetic changes cards, odds, available information, or poker strength. Poker chips cannot pay for pulls or convert into tickets.

Pre-deployment improvements requested 2026-10-11: recover the caller's current
room and keep ordinary app navigation at the table during active play; improve
playing-room UX/UI; share room invitations as codes rather than generated URLs;
provide two ready local mock accounts without manual registration/verification.
The executable scope and acceptance are in
[M5.1a of the implementation plan](docs/superpowers/plans/2026-09-30-m3-through-production.md#m51a--required-local-playtest-ux-improvements-before-deployment).
This navigation lock retains explicit leave/sign-out and account recovery; mock
entry is confined to the loopback disposable test stack and never bypasses production
authentication. These new release gates are planned, not implemented or verified.
The user-supplied [Poker Room UX/UI specification](docs/superpowers/specs/2026-10-11-poker-room-ux-ui.md)
now defines table layout, room controls, legal amount editing, responsive behavior,
hand history and accessibility acceptance. Collapsed destinations remain accessible
through deliberate leave; confirm only when leaving affects an active hand.

Daily working hours and a release date have not been supplied. Delivery uses sequential milestones for the user working with Codex, without a calendar estimate.

## 2. First-release experience

A friend signs in, creates a private room, and shares an invitation. Two to six friends take seats. The host starts a group session with equal stacks. They play consecutive hands, earning persistent tickets through participation and wins. Between hands or sessions, they spend tickets on anime cosmetics, equip them, and see them at the table.

**Success:** friends can complete a session, reconnect after a brief interruption, receive the correct tickets, pull a cosmetic, equip it, and retain it after signing out and back in.

Proposed first-release scope:

- Account sign-in and room invitations; no public matchmaking.
- One poker mode: no-limit Texas Hold'em, two to six seats.
- A readable table, legal betting controls, turn timer, hand result, and session result.
- One permanent gacha banner, collection page, and avatar/card-back equipment.
- Basic responsive layouts for desktop and phone; modest animation with reduced-motion support.
- Clear connection, insufficient-ticket, loading, and retry states.

Defer public leaderboards, tournaments, additional poker variants, trading, purchases, seasonal banners, table themes, elaborate animated characters, and social features. Chat is optional and must not block the core flow.

## 3. Proposed session rules — review required

| Rule | Draft default |
|---|---|
| Starting stack | 1,000 chips per player |
| Blinds | Fixed 10/20 for the session |
| Session length | No fixed hand limit; host ends the session (confirmed). Automatic end with fewer than two funded players remains a proposed default |
| Host ending the session | Takes effect between hands; completed rewards remain |
| Seats | Lock at session start; newcomers wait for the next session |
| Bust-out | Observe the current session; no individual refill or re-entry |
| Next session | Host starts again with fresh equal stacks for all seated players |
| Turn timeout | 30 seconds; auto-check if legal, otherwise auto-fold |
| Disconnect | Seat and stack remain; normal timeout rules continue; authenticated reconnect restores the player's view |
| Host disconnect | Transfer host controls to the next connected seated player |
| Empty room | Abort the unfinished hand and close the session once every seated player has been disconnected for two minutes |
| Server restart | Mark interrupted sessions aborted; retain committed rewards and cosmetics; start a fresh session |

A session contains multiple hands. Stacks carry between those hands but never convert into tickets or permanent currency. A tied session result may have multiple leaders. Session standing does not add another ticket bonus in this draft.

Restart recovery is intentionally limited to ending interrupted sessions cleanly for the first private release. Durable restoration of an in-progress hand is a later enhancement. Do not award rewards for aborted hands.

## 4. M3 ticket economy — values confirmed 2026-09-30

Use whole tickets to keep the first version understandable:

- A qualifying completed hand awards **1 ticket** for participation.
- A qualifying player with a positive net chip result for that hand receives **1 additional ticket**. Net result means payouts minus all contributions, including blinds; merely receiving a split-pot payout is not automatically a win bonus.
- Qualification requires being dealt into the hand and making at least one valid manual action. A manual fold qualifies. Only automatic actions or timeouts do not qualify. Under this simple launch rule, a player forced all-in by a short blind with no opportunity for a manual action does not earn tickets for that hand; include this edge case in playtest review.
- Cap total earned tickets at **20 per account per UTC day**, across all rooms and sessions. This is a proposed earning limit, not a daily claim or gift.
- Start accounts with zero tickets. Resetting a session does not reset ticket balances or earning limits.
- Single pull: **5 tickets**. Ten-pull: **50 tickets**, with no launch discount.
- Publish reward amounts, remaining daily earning allowance, and pull prices in the UI.

Example: participating in five qualifying hands and having a positive net result in two earns seven tickets before the cap: one pull plus two tickets remaining. Losing players still make collection progress.

The user confirmed the 1-ticket participation reward, 1-ticket positive-net bonus, manual-action qualification, 20-ticket UTC daily earning cap, and participation-first cap allocation for M3 on 2026-09-30. These are launch values, not established balance results. Evaluate the pace during a friends playtest. The cap and authenticated, once-only rewards limit casual farming; coordinated collusion is outside the first private release's protection goals.

## 5. Approved M4 gacha and cosmetics — 2026-10-01

The user approved one permanent original celestial vector catalogue of 12 assets: six card backs and six avatars, distributed as six R, four SR, and two SSR items. Each slot has Star Scout, Moon Courier and Solar Knight (R), Comet Mage and Eclipse Oracle (SR), and Astral Empress (SSR). Keep free default cosmetics outside the pull pool. Higher rarity changes appearance only.

Approved prices: 5 tickets per single pull and 50 per ten-pull. Base rarity probabilities: R 70%, SR 25%, SSR 5%. These are launch tuning values; evaluate pacing during M5.

Specify guarantees precisely:

- Track consecutive pulls without SR+ and without SSR, per account for the permanent banner.
- The tenth pull without SR+ guarantees at least SR; preserve the base 5% SSR chance and replace an otherwise-R result with SR.
- The ninetieth pull without SSR guarantees SSR and takes priority over the SR guarantee.
- SR resets the SR+ counter. SSR resets both counters. A ten-pull processes ten ordered individual pulls using the same rules.
- SSR selection excludes owned SSR items while any unowned SSR remains. After the full SSR pool is owned, SSR duplicates are possible.
- Duplicate items are identified honestly as duplicates and grant no new item or refund in the first version. Show this rule before pulling. Pity still updates from the rarity rolled.
- Equip at most one avatar and one card back. Ownership is validated by the server. Changes appear at the next hand boundary; table legibility and card secrecy remain unchanged.
- Pull animation reveals an already committed result. Closing the animation cannot cancel a charge or lose the item. Retrying the same request returns the same result.

The user approved the duplicate policy, celestial catalogue, pity behavior and prices on 2026-10-01. Selection within each eligible rarity pool is uniform. Published catalogue versions are immutable; changing these values requires a new approved version.

## 6. Architecture decision

**Architecture: a Next.js web application on Cloudflare Workers, one authoritative NestJS backend on Render, and MongoDB Atlas Free.** The frontend Worker and NestJS game/API process are separate deployables. NestJS runs on Node.js with its default Express HTTP adapter; all backend domain modules run together in that process. Atlas supplies the MongoDB replica set. This free-tier arrangement targets a private friends playtest and accepts backend sleep and interruption.

Use one modular backend so room ownership stays local and history/economy updates share database transactions. The trade-off is that a backend restart interrupts live sessions and one instance bounds capacity. Independent account/game services or provider-managed room actors would require different coordination and recovery mechanisms; they are outside this baseline. Redis, a message broker, Kubernetes, and a general event-sourcing platform are unnecessary for this release.

```mermaid
flowchart TD
    Browser[Browser: Next.js client components] <-->|One public HTTPS origin| Edge[Cloudflare Worker routing]
    Edge -->|Pages and static assets| Web[Next.js App Router on Workers]
    Web -->|Authenticated initial reads| HTTP[NestJS HTTP controllers and authentication]
    Edge -->|Proxy /api to Render| HTTP
    Edge <-->|Proxy /socket.io to Render| Gateway[NestJS Socket.IO gateway]
    HTTP --> Accounts[Identity and profile]
    HTTP --> Economy[Tickets, gacha and collection]
    Gateway --> Rooms[Room registry and per-room command queues]
    Rooms --> Engine[Pure poker engine]
    Rooms --> Settlement[Hand settlement coordinator]
    Settlement --> Rewards[Ticket reward policy]
    Accounts --> DB[(MongoDB Atlas Free replica set)]
    Economy --> DB
    Settlement --> DB
    Rooms -->|Lifecycle and completed-hand records| DB
    Web --> Assets[Versioned cosmetic assets on Cloudflare]
```

The browser sends intent. The room controller decides whether a poker command is legal. MongoDB decides whether a persistent transaction committed. A socket notification is never proof that tickets or inventory changed. Next.js renders the interface and calls the backend; it does not host room controllers or write directly to the database.

## 7. Technology baseline

Next.js, NestJS with its default Express adapter, MongoDB, and the Cloudflare/Render/Atlas free-tier hosting arrangement are confirmed choices. The remaining choices are recommendations, not requirements inherited from an existing application. Pin compatible supported versions when implementation begins.

| Layer | Proposed choice | Reason |
|---|---|---|
| Language | TypeScript with strict checking | Shared contracts and explicit domain types |
| Web | Next.js App Router with React | File-based routes and server-rendered layouts with interactive client components |
| UI | Tailwind CSS; CSS animation first | Responsive table and collection UI with a small styling surface |
| Client state | TanStack Query; small Zustand store | Separate persistent account queries from live table snapshots and connection state |
| Server runtime | Supported Node.js LTS | Runs the NestJS application and its long-lived room services |
| Backend / HTTP | NestJS with `@nestjs/platform-express` | Modules, dependency injection, controllers, guards, pipes, and exception filters |
| Realtime | NestJS gateways with `@nestjs/websockets` and `@nestjs/platform-socket.io` | Socket.IO on the backend HTTP server; gateway delegates commands to room services |
| Identity | Better Auth with its MongoDB adapter; invite-only email/password initially | Backend owns sessions; adapter persists authentication in MongoDB |
| Database | MongoDB replica set with the official Node.js driver | Typed repositories, unique indexes, document validation, and multi-document transactions |
| Validation | Shared Zod schemas through custom Nest HTTP/socket pipes; Zod for configuration | One contract source; explicit runtime validation for both transports |
| Workspace | pnpm workspaces; one lockfile | Two applications and two small shared packages need little orchestration |
| Verification | Vitest for shared/web code; Jest with `@nestjs/testing` for backend; real MongoDB replica set; Playwright | Pure rules, Nest dependency wiring and gateways, transactions, and independent browser accounts |
| Hosting | Cloudflare Workers Free + Render Free web service + MongoDB Atlas Free | Target $0 playtest hosting; one game authority with idle sleep and restart recovery |

Invite-only email/password sign-in is confirmed for M0/M1. A shared registration code is checked against a server-held SHA-256 digest; room invitations remain separate from registration access. For M3 the user approved email verification and password reset links via Brevo Free, configured with an existing sender address. On 2026-10-12, following a reported production verification failure, the user selected codes for both flows: six digits, 10-minute lifetime, newest code only, return to password sign-in, one reset form, successful reset also verifies email, and retirement of already sent links. These product choices supersede the earlier link UX; implementation and hosted acceptance remain pending. The [account-email-code spec](docs/superpowers/specs/2026-10-12-account-email-codes.md) is a draft for review, with technical defaults explicitly proposed. Live delivery and the existing-account rollout must be verified before persistent rewards ship. Hosting providers and a $0 free-tier target are confirmed; region and capacity are selected during setup and measurement. Use provider subdomains initially, with no paid domain or paid service required by this plan.

NestJS supplies a Socket.IO gateway adapter, with gateways sharing the HTTP server port by default. Register the gateway once as a provider and let Nest own its Socket.IO lifecycle. See [NestJS gateways](https://docs.nestjs.com/websockets/gateways).

For Better Auth, mount its Node handler on the underlying Express adapter at `/api/auth/*` before body parsing. Create the Nest application with automatic body parsing disabled, register the auth handler using the Express-version-appropriate route pattern, then enable bounded body parsers for application controllers. Keep provider auth responses outside application response-envelope handling. Use an injected identity service to resolve sessions for HTTP guards, socket handshake middleware, and socket message guards. This follows the documented [Better Auth Express integration](https://better-auth.com/docs/integrations/express). Its [NestJS wrapper](https://better-auth.com/docs/integrations/nestjs) is community maintained and is not required by this design. M0 must prove handler ordering, cookies, ESM/decorator build compatibility, and shared HTTP/socket identity together.

Deploy the frontend using Cloudflare's documented Next.js-on-Workers integration. As checked on 2026-09-25, its recommended path is vinext; retain App Router application structure and verify the exact features used in M0. Pin the integration, dependencies, and Workers compatibility date. Production uses the Worker build/runtime, not a Next.js standalone Node container or a static Pages export. Route `/api/*` and `/socket.io/*` to Render before passing other requests to the frontend handler. See [Cloudflare's Next.js guide](https://developers.cloudflare.com/workers/framework-guides/web-apps/nextjs/).

MongoDB multi-document transactions require a replica set or sharded cluster; this design chooses a replica set. Development and CI use an initialized single-member replica set; the deployed playtest uses Atlas Free. A standalone `mongod` is insufficient. See [MongoDB transaction requirements](https://www.mongodb.com/docs/manual/core/transactions-production-consideration/). Better Auth's [MongoDB adapter](https://better-auth.com/docs/adapters/mongo) persists auth collections; application economy transactions use the official driver directly. Mongo Express is optional local database administration software, not a database hosting service.

## 8. Modules, ownership, and dependencies

| Module | Owns | Interface and dependencies |
|---|---|---|
| Identity | Sign-in, sessions, account identity | Resolves a verified account from a session; delegates provider mechanics to Better Auth |
| Rooms | Invitations, seats, host, presence, session lifecycle | Commands from authenticated gateway; calls engine and settlement |
| Poker engine | Cards, betting, turns, pots, showdown, chip rules | Pure state transitions; no HTTP, sockets, database, clocks, or account balances |
| Settlement | Durable hand result and reward transaction | Receives server-generated outcome; coordinates history and economy using one transaction |
| Tickets | Wallet, ledger, daily earning allowance | Applies reward policy and debits within a supplied database transaction |
| Gacha | Banner rules, rarity selection, pity, pull receipts | Uses tickets and collection within one transaction; server randomness |
| Collection | Owned items and selected equipment | Grants items and checks slot ownership; supplies equipment snapshots |
| Projection | Public table, own private cards, legal-action hints | Explicitly maps internal state to recipient-specific contract types |

Nest controllers and gateway handlers authenticate, validate, call services, and format results. They do not implement poker or ticket rules. Services own domain decisions; typed repositories use the official MongoDB driver. Cross-module transactions pass the same `ClientSession` to every participating operation. The backend owns the only database access layer; Next.js calls its HTTP contracts.

Each domain maps to a Nest module: `IdentityModule`, `RoomsModule`, `SettlementModule`, `TicketsModule`, `GachaModule`, and `CollectionModule`. `DatabaseModule` exports the MongoDB client/database and transaction runner through provider tokens. The poker engine remains a plain TypeScript package. Projection functions remain pure and are called by the transport layer before delivery.

Keep dependencies directional: realtime transport calls rooms; rooms calls settlement and reads collection equipment; settlement calls tickets; gacha calls tickets and collection. Export only the services consumers need. Domain services return outcomes and do not import gateways. A transport-owned publisher subscribes to completed room changes to deliver snapshots; notifications follow database commit. Avoid circular module imports and using `forwardRef` to conceal unclear ownership.

Room registry, gateway, and MongoDB client providers are singletons. The registry creates plain room-controller objects with one queue each; do not make them request-scoped providers or store a current account on a singleton service. Pass verified identity explicitly per command. Inject clocks and randomness through provider tokens for deterministic tests. The shared MongoDB client opens one connection pool and closes during orderly shutdown; a `ClientSession` belongs only to its operation and is never global. Native-driver providers preserve the transaction design without introducing an ODM. See [Nest custom providers](https://docs.nestjs.com/fundamentals/custom-providers).

Use Nest custom pipes backed by `packages/contracts` Zod schemas rather than duplicating contracts as separate decorator-validation classes. Register HTTP and WebSocket guards/pipes/filters explicitly for their respective contexts. A transport-neutral session resolver backs both guards; checking the handshake alone is insufficient. Global HTTP configuration must not be assumed to protect gateway messages. See [Nest pipes](https://docs.nestjs.com/pipes).

Proposed layout:

```text
apps/
  web/src/
    app/                 # Next.js App Router pages, layouts, loading/error boundaries
      (auth)/
      (game)/            # Lobby, room, gacha and collection routes
    providers/           # Client-side query and live-state providers
    features/
      auth/ rooms/ table/ gacha/ collection/
    components/ui/
    lib/                 # Server-only API reads and browser HTTP/socket clients
  web/worker/            # Cloudflare entry: fixed-origin API/WebSocket proxy + frontend
  server/src/
    main.ts              # NestFactory, auth mounting, parsers, shutdown hooks
    app.module.ts        # Root module and explicit imports
    common/              # Zod pipes, HTTP/socket guards, filters, provider tokens
    realtime/
      realtime.module.ts
      game.gateway.ts    # Thin Socket.IO command handlers
      roomPublisher.ts   # Recipient-specific snapshots after state changes
    modules/
      identity/ rooms/ settlement/ tickets/ gacha/ collection/
                         # Each has a *.module.ts and focused services/repositories
                         # HTTP-facing modules also contain *.controller.ts
    projections/
    db/                  # DatabaseModule, providers, validators, indexes, migrations
    infrastructure/      # Clock, randomness, logging
packages/
  contracts/src/         # Zod schemas, API results, public/private DTOs, event types
  poker-engine/src/      # Pure rules and internal engine types
```

The web imports contracts, never server modules or internal room state. Server modules import the engine and contracts. The engine imports neither application. The internal type containing the deck and every player's cards must never serve as a transport DTO.

Use Nest's conventional `.module.ts`, `.controller.ts`, `.service.ts`, `.gateway.ts`, `.guard.ts`, and `.pipe.ts` suffixes for framework classes. Keep plain engine utilities independent of Nest decorators and dependency injection.

## 9. State ownership and lifecycle

| State | Authority | Lifetime and recovery |
|---|---|---|
| Identity, tickets, pity, inventory, selected equipment | MongoDB | Survives sessions, sign-out, and server restarts |
| Room/session metadata and completed hand summaries | MongoDB | Durable status, membership history, and audit trail |
| Active deck, private cards, betting state, timers, presence | Room controller memory | Reconnectable while the process lives; unfinished hands are aborted on restart |
| In-session chip stacks | Room controller; committed hand-end snapshots in MongoDB | Carry across hands; discarded for gameplay when the session ends or aborts |
| Cosmetic appearance for the current hand | Snapshot captured by room controller | Equipment changes take effect at the next hand boundary |
| UI selection, animation, connection indicator | Browser | Disposable; cannot determine outcomes |

Proposed lifecycles:

- Room: `waiting -> playing -> waiting`, or `closed`. A normally ended session leaves a room reusable; an abandoned room closes.
- Session: `active -> ending -> ended`, or `aborted`. Ending waits for the current hand to settle; starting requires two to six seated players.
- Hand: `created -> preflop -> flop -> turn -> river -> settling -> completed`, or `aborted`. Folding or all-ins may skip betting streets; an all-in runout still resolves the required board cards.
- Settlement failure keeps the hand in `settling` with gameplay paused. No next hand starts until commitment is known.

All seat, host, action, timeout, end-session, and boundary commands pass through one queue per room. An awaited database operation must not let another command mutate that room in parallel. Different rooms have independent queues.

Additional proposed behavior:

- One account can play in one active session at a time. Enforce active participation in the database, releasing it on end/abort; daily caps remain global regardless.
- Several tabs may observe the same account's view; the latest explicit table connection receives the control lease. Earlier tabs become read-only. Recheck the lease when executing a queued command.
- Presence is per account, not socket. Losing one of multiple authenticated connections does not mark the seat disconnected.
- Host transfers to the next connected seated account by seat order. If nobody is connected, controls remain unavailable until someone reconnects or the abandonment deadline expires.
- Voluntary departure during play preserves the seat and uses timeout behavior for the remainder of that session.
- Invitees joining after the seat lock wait outside the active table. Only session participants, including busted players, observe that session at launch.
- At hand completion, show results for five seconds, then start the next hand if the session can continue. End-session requests are processed before the next deal. This interval is a proposal.

## 10. HTTP and realtime contracts

Use backend HTTP routes for account queries and durable collection actions. Use sockets for room/session commands and table snapshots. There is one command handler for each behavior, even if transport choices change later. Next.js Server Components may fetch initial account data through these routes; browser mutations go to the same backend. Next.js Route Handlers and Server Actions do not duplicate game, authentication, or economy endpoints.

| Boundary | Example operations |
|---|---|
| Authentication | Provider-managed `/api/auth/*` routes |
| Account reads | `GET /api/me`, `/api/wallet`, `/api/collection`, `/api/equipment` |
| Gacha | `GET /api/banner`, `POST /api/pulls`, `GET /api/pulls/:requestId` |
| Equipment | `PUT /api/equipment/:slot` with item ID and expected equipment revision |
| Room commands | `room:create`, `room:join`, `room:takeSeat`, `room:leave` |
| Session commands | `session:start`, `session:end` |
| Gameplay | `game:action`, `game:sync` |
| Server delivery | `room:snapshot`, `game:snapshot`, `session:ended`, `account:changed` |

Application HTTP responses and command acknowledgements use `{ data, error }`, with exactly one populated; errors include a stable code and safe message. Provider-managed auth endpoints keep their native protocol. Authorization is checked for every protected operation, never inferred from possession of a room ID.

HTTP controllers use the application envelope and an HTTP exception filter with appropriate status codes. Gateway commands require an acknowledgement callback and complete it once on success or failure. A socket-specific exception filter maps guard, pipe, and handler failures into that acknowledgement; malformed clients without a callback receive a safe protocol error or disconnect. Nest's default WebSocket exception event is not the command acknowledgement contract. Broadcast snapshots pass through explicit recipient projection and authorization, not an assumed HTTP interceptor.

A poker command carries `commandId`, `roomId`, `sessionId`, `handId`, `expectedGameVersion`, and the action payload. Account identity is derived from authentication. A raise uses an unambiguous integer `raiseTo` amount for the current street.

The room controller first checks authorization and command deduplication, then hand/version/turn/deadline and legal action. An identical retry returns the recorded acknowledgement; reusing a command ID with a different payload is rejected. Keep a bounded command cache for the current and most recently completed hand; older-hand commands are rejected and require sync. Session-start commands also have a unique persisted command identity so duplicate clicks cannot create two sessions.

Use a poker version for betting decisions and a separate snapshot revision for presence and display changes. A cosmetic or presence update must not invalidate a player's otherwise current betting command. Every accepted poker transition increments the poker version. Timer callbacks carry hand, turn, and deadline identity; obsolete callbacks do nothing. A manual command processed at or after the authoritative deadline loses to timeout, even if the timer callback has not run yet.

For this small group, send complete recipient-specific snapshots after changes. Include server time, deadline, revisions, public board/pots/stacks, and that recipient's private cards and legal actions. The browser replaces snapshots only when newer and clears private state on logout or table change. Never broadcast the deck or all private hands. Reveal only the showdown cards required by the chosen rules; folded cards remain private.

Socket.IO preserves event order but defaults to at-most-once arrival. Application acknowledgements, idempotency, and snapshot synchronization supply the missing behavior. Reconnect always reauthenticates, rechecks room membership, and requests a fresh snapshot; optional transport recovery is not required for correctness. See [delivery guarantees](https://socket.io/docs/v4/delivery-guarantees/) and [connection recovery limitations](https://socket.io/docs/v4/connection-state-recovery/).

## 11. Persistent data model

Use immutable IDs, explicit document references, UTC timestamps, and safe integer chips/tickets. Map database IDs to strings at transport boundaries. MongoDB has no foreign-key enforcement: services validate references and ownership, using transactions where cross-document changes must be atomic. Zod validates application input; collection validators enforce stored shapes, nonnegative balances, and valid counters. Versioned scripts manage validators, indexes, and data transformations through the official driver.

| Collection / document | Important fields and indexes |
|---|---|
| Auth collections / profiles | Provider identity, auth session, account ID, display name; auth adapter owns its schema and required indexes |
| Rooms / memberships | Host account, status, invitation hash/expiry; membership unique `(roomId, accountId)`; partial unique `(roomId, seat)` index for occupied integer seats |
| Sessions | Room, status, rules version, initial stack, bounded array of at most six participants with starting seats/final stacks; domain enforces unique participant IDs; unique start-command identity |
| Active participation | Account ID as `_id`, session ID; prevents simultaneous active seats across rooms |
| Backend authority lease | One fixed `_id`, owner boot ID, increasing epoch, expiry and revision; conditional acquisition/renewal fences overlapping Render processes |
| Hands | Unique `(sessionId, handNumber)`, status/revision, bounded participant result array, contributions, payouts, manual-action flags, completion timestamp and reward date |
| Ticket wallets | Account ID as `_id`, nonnegative balance, revision; document exists before the first economy transaction |
| Ticket ledger | Account, signed delta, reason, source ID; unique `(accountId, reason, sourceId)` |
| Daily earnings | Unique `(accountId, utcDate)`, earned count; pull spending never restores earning allowance |
| Reward receipts | Unique `(handId, accountId)`, qualification, requested/granted participation and win amounts, policy version; records zero awards too |
| Catalogue / banner versions | Item ID, slot, rarity, asset URL; immutable published configuration and selection weights |
| Banner progress | Unique `(accountId, bannerId)`, pulls since SR+, pulls since SSR |
| Pull receipts | Unique `(accountId, requestId)`, payload hash, banner version, price, embedded ordered array of at most ten results with duplicate flags and resulting pity |
| Owned cosmetics | Unique `(accountId, itemId)`, acquisition receipt and time |
| Equipment | Unique `(accountId, slot)`, nullable item for built-in default, revision; service validates owned item and correct slot |

Embed bounded data read and written together, such as participants and a pull's results. Keep unbounded hands, ledgers, receipts, and ownership in separate indexed collections; never append an account's entire history to one document. Create required collections, validators, and unique indexes before accepting traffic. Initialize wallet/banner-progress documents idempotently for verified accounts; do not assume an auth-adapter callback shares the application's transaction.

Use driver `withTransaction` with snapshot read concern, majority write concern, and primary reads for settlement/pulls. Every new ticket reward or pull first increments the affected account's wallet revision inside that transaction, establishing a real document-write conflict with concurrent economy operations, including capped zero-ticket awards. Conditional balance and revision filters protect invariants; check matched counts. Transactions encountering write conflicts must retry from a fresh snapshot. Execute transaction operations sequentially with the same session; never use `Promise.all` within a transaction. No socket emits, HTTP responses, or external effects occur inside a retryable transaction callback. See [MongoDB driver transactions](https://www.mongodb.com/docs/drivers/node/current/crud/transactions/).

No permanent poker-chip wallet exists. The ticket ledger records both rewards and pull debits; wallet balance changes in the same transaction as its ledger entry. Completed hand summaries support correctness and results without storing the shuffled deck or folded private cards. Do not persist live private snapshots in general logs or analytics.

Version session rules at session start and banner rules when publishing a catalogue. A retry uses its original recorded configuration and result. Versioning prevents a later balancing change from reinterpreting an earlier transaction.

## 12. Critical flows and transaction boundaries

### A. Create, join, and start

Authenticate -> create room -> generate a high-entropy expiring invitation -> authenticate invitee -> validate invitation -> claim seat through the room queue. Store only the invitation token hash and avoid logging tokens. Room host may rotate invitations. Joining and taking the last seat are serialized.

Start freezes membership for this session, writes a session document with embedded participants plus separate active-participation documents, and assigns equal stacks. Commit those documents and the first hand in one transaction before dealing or broadcasting. At each later hand boundary, persist the next hand identity and capture equipped cosmetics before dealing. No account profile can supply its own starting chips.

### B. Apply a poker action

Authenticate -> validate contract -> enqueue -> verify command and current turn -> apply pure engine transition -> record manual-action eligibility -> increment version -> project recipient views. Ordinary betting is kept in memory. The engine returns a settlement candidate when the hand is finished; only settlement makes the completion durable.

Server infrastructure supplies an unbiased shuffle using cryptographically secure randomness. Tests inject a known deck and clock. Domain code never uses browser randomness or client-provided outcomes.

### C. Settle a hand and award tickets

1. Freeze one settlement candidate containing chip results, eligibility, rule version, and a server-assigned completion timestamp. Its UTC date stays fixed across retries, including retries after midnight.
2. Begin a MongoDB transaction and read the hand. If already completed, load its committed receipt. Otherwise conditionally increment its revision while checking the expected unsettled status/revision; a competing settlement causes a failed match or write conflict and must resolve through retry/receipt lookup.
3. Increment every involved wallet's revision in ascending account-ID order, then read/create its daily-earnings document within the same transaction. This forces competing reward and pull transactions for an account to conflict and retry instead of making decisions from stale balances or allowances.
4. Calculate participation first, then the positive-net win bonus, bounded by the remaining daily allowance. With one ticket remaining, participation gets it. Store zero-value reward receipts when capped or ineligible.
5. Write hand results, hand-end stack snapshots, reward receipts, ledger credits, wallet balances, daily counters, and hand completion together.
6. Commit, then publish results/account invalidations and allow progression after the result interval. If ending, finalize session standings from committed stacks and release active participation before a new session starts.

On a database error, pause that room and retain the same candidate. The driver's transaction API handles retryable transaction errors and unknown commit results; distinguish retrying the full callback after a transient error from retrying commit after `UnknownTransactionCommitResult`. Configure bounded operation/retry timeouts. If resolution remains uncertain, query the hand receipt with majority reads from the primary and resume the same idempotent operation; never assume a timeout means rollback. Conditional hand updates and unique receipt/ledger indexes prevent duplicate settlement. See [MongoDB transaction error handling](https://www.mongodb.com/docs/drivers/node/current/crud/transactions/).

The proposed reward day is the hand's frozen completion date, not the time a delayed database retry succeeds. Display the committed allowance for the current UTC day. No reward is based on the session's final leader.

### D. Pull and reveal cosmetics

1. Browser creates and retains a request ID before submission, including across refresh while unresolved. Request includes banner version and count (1 or 10).
2. Begin a MongoDB transaction and look for the account-scoped request ID. Matching retries return the original receipt; a changed payload is a conflict. For a new request, increment the wallet revision, then read balance and banner progress using the same session.
3. Validate immutable banner configuration and sufficient tickets. Debit with a conditional `balance >= cost` update and check the matched count. Reject stale configuration so the user sees current rules before making a new request. Concurrent operations touching the same wallet retry the transaction from fresh state.
4. Generate ordered outcomes using server randomness. Within a ten-pull, each result updates pity and the owned-SSR exclusion set before the next draw. Proposed selection is uniform within the eligible rarity pool.
5. In that same transaction, store the receipt/results and debit ledger, update pity, and grant new ownership. The wallet debit from step 3 commits with these writes. Mark duplicates explicitly; they do not create a second ownership document. If the unique request index detects a competing commit, abort this attempt and look up the winning receipt, verifying its payload.
6. Commit and return the receipt. Animation only reveals those committed outcomes. An ambiguous network result resolves through lookup/retry using the same request ID.

Rollback leaves no charge, item, or revealed result. Only a committed outcome is stable across retries; a driver retry may rerun random selection for an aborted attempt, and no intermediate outcome is revealed. Daily earning counters do not change when tickets are spent. An insufficient-ticket rejection does not consume the request ID; a successful receipt is immutable.

### E. Equip and reflect at the table

Validate the item's ownership and slot, then update equipment using its expected revision. A conflicting tab must refresh before overwriting a newer selection. Show the selected item immediately on the collection page; the room captures it at the next deal. Default equipment needs no gacha ownership. `account:changed` invalidates query caches; refetch on reconnect/focus also recovers missed notifications.

## 13. Failure handling and security

| Situation | Required behavior |
|---|---|
| Brief disconnect | Keep seat and stack; deadlines continue; authenticated snapshot restores only that player's view |
| Duplicate/stale action | Replay a cached acknowledgement or reject with `STALE_STATE`; never apply twice |
| Database unavailable at settlement | Pause progression; retain candidate; resolve commitment before the next hand |
| Database unavailable during pull | Show pending/retry state; resolve original request ID before offering another purchase |
| All seated accounts absent for two minutes | Abort only an unfinished hand; resolve any uncertain settlement first; close the session and release participation |
| Server restart | Before accepting room commands, close stale rooms, abort unresolved sessions/hands, release participation; preserve completed hands and committed economy records |
| Process dies after commit before notification | Startup retains committed records; account refetch and pull receipt lookup recover the outcome; the interrupted session still ends |
| Session expiry/revocation | Reject further commands, remove private subscriptions, and apply disconnect rules |
| Render service sleeping or starting | Show server-starting state; retry readiness with backoff while the user is present; enable gameplay only after startup cleanup completes |
| Cloudflare or Render free allowance exhausted | Show temporary unavailability where reachable; retain committed database state; do not automatically enable paid capacity |

Use one public `https://<app>.<account>.workers.dev` origin through Cloudflare routing. Browser API requests and Socket.IO connections use relative paths on this origin; the Worker proxies them to a fixed allowlisted Render HTTPS origin. Forward request bodies, cookies, `Set-Cookie` headers, and WebSocket upgrades without caching or buffering realtime traffic. Proxy upstream redirects without automatically following them. Validate proxy paths; do not accept client-selected upstream URLs. See [Cloudflare WebSockets](https://developers.cloudflare.com/workers/runtime-apis/websockets/).

Configure Better Auth's public base URL and trusted origin for the Cloudflare hostname. Use secure HttpOnly host-only cookies with no Render-domain attribute, auth-library CSRF protection, and explicit Origin/CSRF checks for custom mutations. The Worker overwrites trusted forwarding headers and adds a server-only proxy credential, which Render verifies before trusting those headers. Protect direct backend application routes with this credential too; health endpoints expose no account data. Strip it from responses and logs. Same-origin browser traffic needs no permissive CORS policy. M0 must verify registration, sign-in, cookies, and session revocation through the public origin when deployment is separately authorized.

Restrict socket handshake origins and revalidate session validity for protected commands, reconnects, and private delivery; a handshake alone cannot authorize an indefinitely open connection. Never accept an account ID from the client as identity. Frontend server-side reads use the same fixed Render upstream and proxy credential with only the current request's session cookie, without recursively fetching their own Worker origin. API authorization still runs in NestJS. Store the proxy credential as a Cloudflare secret and Render environment secret; MongoDB and auth-provider secrets belong only in Render. Never expose credentials through public environment variables or client bundles.

Apply bounded input sizes and rate limits to authentication, invitation redemption, socket commands, and pulls. Validate account membership and host ownership on execution. Never log auth cookies, invite tokens, shuffled decks, or unrevealed cards. Cosmetic asset metadata is controlled by the application; launch has no user uploads. Cosmetics cannot obscure essential betting information.

For a short database outage, already-active betting can proceed from memory until settlement; authenticated commands still fail closed if session validity cannot be established. New durable operations fail with a recoverable error. Bound every database wait so a room can report its paused state. An uncommitted settlement lost with the process is aborted and earns no tickets, consistent with the proposed restart policy.

## 14. Frontend behavior

Build five primary surfaces: sign-in, private room/lobby, poker table with session results, banner/pull results, and collection/equipment. A shared account display shows tickets and earning allowance. Avoid separate profile/history/leaderboard products for launch.

Use Next.js App Router pages/layouts as Server Components by default. Fetch initial private account data through the backend with `cache: 'no-store'`; disable shared page/CDN caching for authenticated responses. Use request-scoped query hydration so one player's data never leaks into another request. Only pass public catalogue data and that account's authorized DTOs across the server/client boundary. Mark interactive table, socket provider, betting controls, pull reveal, and equipment controls with `"use client"`; create sockets in a client effect with cleanup, not during render. The Next.js server never subscribes to private table events. Clear account query/live stores when authentication changes. See [Next.js Server and Client Components](https://nextjs.org/docs/app/getting-started/server-and-client-components).

TanStack Query owns account, wallet, banner, pull receipts, collection, and selected equipment. A small live store owns the latest server table snapshot and connection/control-lease status. Local component state owns bet input, dialogs, and animation. Derived labels and countdowns are computed rather than duplicated in global state.

Bet controls use server-provided legal options, with validation repeated on the server. Disable controls while an action is awaiting acknowledgement; uncertain outcomes trigger sync. Do not optimistically change chips, cards, tickets, or ownership. A receipt can be revealed again after refresh without rerolling.

Support phone and desktop layouts, keyboard-operable controls, readable card suits and amounts, visible reconnect/paused states, and reduced motion. During an active hand, keep the table and action deadline visible; collection interactions belong between hands or outside the active table flow.

Keep the initial shell available while Render wakes. Bound initial private-data fetches; a backend timeout renders a server-starting state rather than blocking the page indefinitely or pretending the player has logged out. Client readiness checks use backoff only while the user is opening/using the app. Never transparently replay a mutation with a new identity after a wake-up error; pull/settlement idempotency rules still apply. Measure Cloudflare CPU for rendering; expensive nonessential initial reads can move to the existing client query cache without moving backend authority.

## 15. Deployment and operations

### Selected free-tier topology

| Part | Selected service | Setup responsibility |
|---|---|---|
| Frontend and public entry | Cloudflare Workers Free | Deploy Next.js integration and static assets; proxy API/socket paths to Render; use a stable workers.dev hostname |
| Game/API backend | One Render Free web service | Build NestJS, bind to `0.0.0.0` and supplied `PORT`, run Node.js, expose liveness/readiness |
| Persistent database | MongoDB Atlas Free | Create database user, indexes, validators, replica-set connection, restricted network access |
| Cosmetic assets | Cloudflare static assets with frontend release | Bundle optimized original/licensed art; store metadata and URLs in MongoDB |
| Administration | Atlas console; optional local Mongo Express | No public Mongo Express deployment |
| Email authentication | Better Auth email/password plus shared registration code | Store only the registration-code SHA-256 digest; outbound email and reset are deferred |

This is a $0/month target within included usage, not a guarantee of uninterrupted operation. Use no paid upgrades, paid domain, Cloudflare Containers, or separate object-storage service by default. Provider limits were checked on 2026-09-25 and must be rechecked when provisioning.

### Limits that affect the design

- Cloudflare Workers Free: 100,000 requests/day and 10 ms CPU per request. Benchmark actual frontend rendering and proxy code. A free hostname avoids domain purchase. If rendering exceeds the budget, simplify rendering or review another hosting choice; do not silently enable billing. [Workers limits](https://developers.cloudflare.com/workers/platform/limits/)
- Render Free: sleeps after 15 minutes without inbound HTTP/WebSocket traffic; waking takes about one minute. The workspace has 750 free instance hours/month shared by its free services, plus bandwidth/build limits. It may restart services and has ephemeral disk. Keep only one deployed backend for the initial playtest; use local environments for routine development. [Render Free](https://render.com/docs/free)
- Normal gameplay/socket traffic can keep an active Render service busy, but that is not an availability guarantee. Do not add scheduled pings to evade idle sleep. A restart or sleep loses live rooms and follows the session-abort policy. Persistent data must never live on Render's filesystem.
- Atlas Free provides a three-node replica set but no managed backups or private endpoints. Use TLS, a dedicated least-privilege database user, and an IP access list based on Render's documented outbound ranges for the selected region. MongoDB credentials stay in Render; network access is restricted even though this is not a private network connection. [Atlas Free limitations](https://www.mongodb.com/docs/atlas/reference/free-shared-limitations/)

Select a Render region near the friends and a nearby available Atlas Free region. Cloudflare serves the frontend globally; poker latency is still determined by the Render region. Record the chosen regions during M0. Start with one active two-to-six-seat room; raise that cap only after measurement.

### Ownership, rollout, and interruption

Keep exactly one active NestJS room authority. Provider deploys can overlap old/new processes even with one configured service, so use a MongoDB authority lease with an owner boot ID, epoch, and expiry. Only its current owner can initialize rooms and perform startup cleanup. Renew before expiry; inability to confirm a valid lease pauses commands, timers, and private delivery. On ownership loss, close room sockets and discard local room state. Room lifecycle and settlement transactions conditionally write the lease revision while validating its owner/epoch/expiry, so a superseded process cannot commit outcomes. Verify overlap and paused-process recovery in M0; this lease fences a single authority and does not add multi-server room distribution.

Disable automatic backend deployments during active playtests. A planned rollout drains sessions first; enable Nest shutdown hooks and use a bounded grace period within the host's termination window. Stop timers and sockets before closing MongoDB. On abrupt termination, startup cleanup aborts interrupted sessions while preserving committed hand/economy receipts. A frontend-only deployment must remain compatible with the running backend and exercise socket reconnect.

Expose separate liveness and readiness. Backend readiness requires database transaction support, required migrations/indexes, current authority ownership, and completed cleanup. Cloudflare can still serve the app shell when Render is asleep or unavailable. Do not run external health polling solely to prevent free-tier sleep.

Use `/health/deploy` for Render's health check: process initialized, database reachable, transaction capability and schema verified, but authority ownership is not required. `/health/live` reports process liveness; `/api/health/ready` additionally requires ownership and completed cleanup. Application commands return `SERVER_STARTING` while that last check fails. Render routes to the new healthy process before terminating the old one, so requiring the old owner's lease for deployment health would deadlock replacement. This separation intentionally accepts a maintenance interval until the old owner stops and the new one acquires the lease. Test this sequence before playtests. [Render deployment sequence](https://render.com/docs/deploys#zero-downtime-deploys)

### Persistence, secrets, and verification

Run versioned MongoDB setup/migration scripts as a controlled step before game readiness, with no destructive resets. Development and CI use an isolated local replica set; the playtest database is separate from tests. Use only one pooled MongoDB client in NestJS and keep its pool modest for the shared database.

Since Atlas Free lacks managed backups, take an encrypted `mongodump` before database changes and after each playtest, with mutations paused for the backup window. Save it outside Render's ephemeral disk and outside the repository. Test `mongorestore` into an isolated database before inviting friends; the recovery point is the last successful manual backup. Do not claim zero data loss after a database disaster.

Recovery operating policy approved 2026-10-07 for M5.2: the user is the operator;
back up after every play session and before releases/database changes; retain seven
recent successful session backups plus the latest pre-release backup until the next
release is verified. Maximum tolerated loss is progress since the last successful
backup; target recovery is within one operator-attended day. These are approved
targets, not hosted measurements. Encrypted external destination/budget and retained
recovery-key access remain pending. See `docs/operations.md` for quiescence of all
writers (including auth/session refresh), read-only reconciliation, isolated restore
and incident response. The local generated-data drill does not authorize live actions.

Cloudflare stores only its fixed upstream configuration and proxy secret. Render stores database URI, Better Auth secret, registration-code digest, trusted public origin, and proxy secret. Configure secrets through provider settings; deployment output/logs must redact them. Do not attach account session cookies or private cards to observability events.

Use provider logs and application metrics for connection count, command latency, Worker CPU, event-loop delay, pending settlements, database errors, and failed pulls. Track free-tier usage and wallet/ledger consistency. When deployment is authorized, validate a real Cloudflare -> Render -> Atlas flow, including sleeping-backend wake-up, email/password sessions, HTTP and WebSocket proxying, transaction retries, and backend replacement.

The first upgrade to consider after the friends playtest is paid always-on backend hosting if cold starts or interruptions become unacceptable. Any paid upgrade needs a separate decision. Multiple game servers would additionally require per-room placement/fencing, cross-node notifications, and revised recovery; a broadcast adapter alone is insufficient.

## 16. Verification and delivery milestones

All milestones begin as **planned**. Change status to **in progress**, **blocked**, or **verified** with dated evidence. Documentation is not evidence that runtime behavior works.

| Milestone | Usable outcome | Acceptance evidence |
|---|---|---|
| M0 — Foundation | Next.js/NestJS workspace, Cloudflare frontend/proxy, Render Free backend, Atlas Free, local test replica set, auth-to-gateway vertical slice | Local registration/sign-in/cookies and Socket.IO work; backend fences overlapping owners; transaction rollback/index checks; auth/body-parser ordering; ESM/decorator and Worker build/typecheck. Deployed acceptance remains pending until separately authorized. |
| M1 — Private rooms | Sign-in, invitation, seating, host control, multiple-tab policy | Independent accounts create/join; seat race and unauthorized host commands rejected; reconnect restores room view |
| M2 — Poker sessions | Consecutive hands, equal initial stacks, timer, ending, reconnect and results | Heads-up and six-seat flows; legal betting, chip conservation, card privacy, disconnect and restart cases |
| M3 — Persistent tickets | Hand settlement, participation/win rewards, daily cap and wallet display | Atomic hand/reward commitment; retries, midnight, concurrent settlements/pulls, cap boundaries and database failures |
| M4 — Collection loop | Banner, pulls, pity, ownership, equipment, twelve assets | Earn -> pull -> equip survives refresh and login; duplicate requests charge once; equipment appears next hand |
| M5 — Friends release | Responsive UI, free-tier usage visibility, manual backup restoration, complete deployment | Real accounts finish full loop through Cloudflare/Render/Atlas; sleep/restart/reconnect drills; one-room launch verified; isolated restore works; blocking issues resolved |

Each milestone includes its minimum frontend and integration coverage. M2 persists completed hand results through the settlement boundary; M3 extends that same transaction with ticket records. Do not build all backend modules first and postpone the usable flow until M5.

Required tests:

- Engine: heads-up order, short blinds, minimum/full raises, under-raises and action reopening, all-ins, uncalled bet returns, side pots, ties, odd chips, folded eligibility, and chip conservation. Use generated hands/actions where useful for invariants.
- Room controller: simultaneous commands, duplicate IDs, stale versions, manual-action versus timeout races, stale timers, seat/host permissions, tab takeover, and disconnected-host transfer.
- Nest integration: compile real modules with `@nestjs/testing`; override clock/randomness providers, not domain behavior. Exercise HTTP controllers and real Socket.IO clients for guard/pipe rejection, exactly one success/error acknowledgement, singleton room-registry ownership, auth-handler ordering, and graceful shutdown. Verify backend test compilation preserves decorators and supports the chosen ESM dependencies.
- Privacy: each account receives only its own cards; folded hands and deck never appear in another recipient's snapshot, errors, or logs.
- Persistence using a real MongoDB replica set: double settlement, shared-wallet write conflicts, transaction retries, duplicate-key races, partial failures, uncertain commits, global daily cap, UTC boundary, ledger reconciliation, and startup cleanup.
- Gacha: exact pity boundaries, counter resets, ordered ten-pull behavior, same-batch SSR exclusion, full-pool duplicates, insufficient funds, duplicate IDs and conflicting payloads, and rollback.
- Browser: separate real authenticated accounts complete poker -> earn -> pull -> equip -> reconnect -> sign out/in; include refresh during unresolved pull and another player observing equipment.
- Deployment: when separately authorized, verify the actual Cloudflare Worker frontend build/render, free CPU budget, same-origin email/password cookies, API redirects, Socket.IO upgrades, Render wake-up, fenced backend replacement, and manual Atlas restore. Verify direct backend requests cannot spoof trusted proxy headers or bypass account authorization.
- Contract/build: schemas reject invalid input; shared rule/contract changes have server and web regression coverage; typechecks, chosen Next.js-on-Workers production build, and NestJS build pass. Verify no private account data enters shared frontend caches and no socket is created during server rendering; backend authorization must reject direct API access as well as UI-driven requests.

Use isolated test data and test credentials. An authentication mock may support focused tests but cannot replace testing the actual deployed sign-in/session/socket path.

## 17. Decision record and implementation handoff

The user accepted the overall system-design direction and requested this consolidated, single-file planning branch. Next.js, NestJS with the default Express adapter, MongoDB, and Cloudflare Workers Free + Render Free + Atlas Free are selected. Frontend and backend remain separate applications in one future workspace. Backend domain modules remain in one process.

Preserve the distinction between approved direction and proposed tuning. The section 4 M3 reward values were confirmed on 2026-09-30. Other explicitly identified defaults remain proposals, including starting chips/blinds, bust-out policy, seat locking, pull prices, catalogue, duplicate policy, and guarantees. Invite-only email/password sign-in, participant-only room access, and explicit control takeover are confirmed for M1; one active game session per account and the hand-result interval remain later defaults. Resolve relevant product choices before implementing the milestone that depends on them; do not reopen the selected stack or hosting without new evidence or user direction.

Implementation prerequisites are concrete: prove the Cloudflare frontend/runtime and API/WebSocket proxy, choose compatible dependency versions, verify replica-set transactions, and exercise local ownership overlap recovery. Provider regions, free-tier wake-up behavior, and the live public-origin flow remain deployed M0 acceptance checks after separate deployment authorization.

Section 19 supplies the detailed M0/M1 implementation plan. Review it before execution. Build subsequent milestones sequentially, each with a usable frontend slice and its acceptance evidence. Keep all future implementation on a separate development branch so this planning branch retains its single-file purpose. This design task creates no application code, provider accounts, deployed resources, or paid subscriptions.

## 18. Checkpoint and resumption notes
### Playtest E/F recovery checks — 2027-01-02

#### E/F live window open — 2027-01-02 15:00 UTC

`codex/live-ef-window`, draft for dev at `e23b6a57` (#93 merged, both
CI runs passed). Last completed step was the 14:59:29 UTC pre-game audit.
At 15:00 UTC, 3% five-hour remaining (reset 17:57 UTC), 72% weekly
(reset Jan 9 04:59 UTC). Do not merge or deploy unrelated changes during play.

Two humans confirmed the handoff. Operator approved live testing and one
five-ticket pull per player. Original Render admission true, economy false,
auto-deploy after CI. Changed only ECONOMY_WRITES_ENABLED to true via
Save and deploy on poker-anime-gacha-server. Both flags read true.
Worker e4cfba62, builds disabled. Render deploy dep-dcsh0snb9u1s73df3cag
succeeded. Smoke initially 503 then ready. Read-only audit clean, one live
lease epoch 65, no active memberships, migrations 1–7, catalogue matched.
E/F verified with zero balances, revisions and progression. Temporary
six-hour read user and single-IP access active. No hands or pulls verified yet.

Next, obtain standings and balances after a normal end and exit. Reconcile
with a fresh read-only audit before purchases. Follow the [worksheet](docs/releases/2026-10-19-m5-completion.md#two-player-release-worksheet)
for E recovery and F ordinary pull. Never retry an uncertain purchase.
Stop by Jan 3 00:40 Bangkok. After drain, restore ECONOMY_WRITES_ENABLED
to false via Render Environment → Save and deploy. Leave admission true.
Verify live deploy, flag readback, smoke and final audit. Confirm access
cleanup. A local follow-up is scheduled. Restoration remains pending.

#### Earlier checks

`codex/ef-recovery-checks`, [PR #91](https://github.com/24-HUB/poker-game/pull/91)
to `dev`, implementation `e12c096a`. Only checkpoint edits pending at capture.
At 07:15 UTC, 86% remained for five hours (reset Jan 2 09:59 UTC)
and 98% weekly (reset Jan 9 04:59 UTC).

The pull runner and isolated restore now require E/F. After correcting
an import path, `pnpm check` passed including 8 operator tests, 10 restore
and cleanup tests, 177 web tests, 282 server tests and production builds.
The local encrypted rehearsal rejected swapped logins. PowerShell parsing
and diff checks passed. No hosted data, mail, gameplay or deployment.

**Later update · 2027-01-02 14:38 UTC.** [PR #92](https://github.com/24-HUB/poker-game/pull/92)
passed CI and records completed E/F provisioning and access cleanup. Do
not repeat creation. The operator accepted A1 with its timing exception
retained and chose two humans on one computer using separate profiles.

[Shared-computer rehearsal](docs/releases/two-player-shared-computer.md)
on `codex/two-player-rehearsal`, [PR #93](https://github.com/24-HUB/poker-game/pull/93)
to `dev`, evidence `edc7853a`. Only checkpoint edits pending at capture.
Five local Chromium tests passed. Public readiness initially timed out,
then returned non-JSON. Two later smoke checks passed. Diff checked.
At 14:38 UTC, 76% remained for five hours (reset Jan 2 17:57 UTC)
and 84% weekly (reset Jan 9 04:59 UTC).

Next, review CI and merge manually in order (#92 then #93). Confirm both
people and the play window. Rehearse the physical handoff, refresh P1
including authorized read-only access, then obtain separate gameplay and
economy approval. No hosted play or configuration change in this step.

### G1–G3 preflight — 2027-01-01

Branch `codex/g1-g3-preflight`, [draft PR #89](https://github.com/24-HUB/poker-game/pull/89)
against `dev` at `239eb2ce`. Evidence commit `a6eb36c8`. Only this
checkpoint update pending at capture. Manual review and merge.

[Read-only inventory](docs/releases/2026-10-19-m5-completion.md#g1g3-read-only-preflight--2027-01-01-utc)
confirmed public smoke, hosting settings, empty rooms by active membership
and two verified zero-balance accounts. Economy writes remain off.
Whitespace check passed. Documentation only, no application tests or play.
The operator lacks both passwords and the snapshot audit has no approved
connection from this host.

Next, check privately for saved A/B logins. If absent, review a distinct
two-player account plan including runner and restore checks. Preserve A/B
and C/D. No resets or mail. Arrange read-only audit access and refresh
the worksheet before seeking approval for live play.

At 12:56 UTC, 29% remained for five hours (reset Jan 1 17:39 UTC)
and 89% weekly (reset Jan 8 12:39 UTC).

### A1 functional closeout — 2027-01-01

`codex/a1-closeout`, evidence `b89a37ae` after #87 merged,
[draft PR #88](https://github.com/24-HUB/poker-game/pull/88) to `dev`.
At 12:49 UTC five-hour remaining 64% (reset Jan 1 17:39 UTC),
weekly 94% (reset Jan 8 12:39 UTC).

[A1 closed with a timing exception](docs/releases/2026-10-19-m5-completion.md#a1-closeout--2027-01-01-utc).
Chrome verified C's login, default equipment and signed-out reload.
Atlas showed zero → one → zero sessions and unchanged progression.
Smoke passed. No additional emails or resets. Socket results were
operator-reported. C's December 31 reset was outside the earlier window.
Documentation only. Diff and local links checked. No pending code changes.

### Playtest E/F preparation — 2027-01-01

A/B passwords unavailable after the saved-login check. Follow-up to
[#89](https://github.com/24-HUB/poker-game/pull/89) on `codex/playtest-ef`,
tool commit `5fc885c6`, [draft PR #90](https://github.com/24-HUB/poker-game/pull/90)
to `dev`. Only this checkpoint pending at capture. Manual merge only.
At 13:10 UTC, 17% remained in the five-hour window (reset Jan 1 17:39 UTC)
and 87% weekly (reset Jan 8 12:39 UTC).

**Preparation only.** The [operator tool](scripts/operations/README.md#one-time-friends-playtest-account-provisioning)
derives E/F logins from one private Gmail input. No hosted creation,
Atlas connection, email, reset or deployment. Preserve A–D.
All five provisioning tests, typecheck, local encrypted restore and diff
checks passed. After providing a clean commit and age on PATH, `pnpm check`
hit one poker setup timeout (281/282 server tests passed). The separate
poker rerun passed 23/23 and `pnpm build` passed. Check CI before merge.

Next, wait for the operator to resume hosted work and arrange permitted
Atlas access before any private dry run. Review A/B-specific pull recovery
and restore checks before using E/F. Review the A1 exception and refresh
P1 before scheduling two humans. Gameplay and economy changes require
separate approval. R2–R4, G7.5 publication and G7.6 remain on hold.

### Two-player release preparation — 2027-01-01

`codex/g76-release-sequence`, worksheet `6b59abe5` after #86 merged,
[draft PR #87](https://github.com/24-HUB/poker-game/pull/87) to `dev`.
At 12:40 UTC five-hour remaining 88% (reset Jan 1 17:39 UTC),
weekly 98% (reset Jan 8 12:39 UTC).

[Two-player worksheet](docs/releases/2026-10-19-m5-completion.md#two-player-release-worksheet)
and release checklist prepared. Checked against reward and settlement
code, operator runner and audit. Local links, tables and whitespace passed.
Documentation only. No application tests, hosted actions or new approvals.

CI passed on checkpoint commit `0d441100` and merged dev `ef990104`.
Public smoke passed before the operator kept live checks paused.
D is complete. C's December 31 preflight confirmed a password change
outside the earlier window, zero sessions and unchanged progression.
Leave A1 open. Only on renewed approval, verify C's current login on
Collection, sign out and confirm zero sessions and unchanged progression.
No more mail or resets planned. After A1, refresh P1 and complete the
private G1–G3 entry fields with two humans before requesting authorization.
R2/R3 methods and R4 remain pending. Hold G7.5 and G7.6. Manual merge only.

### A1 hosted socket checks — 2026-12-31

`codex/a1-login-evidence`, evidence `f354a12e` after #85 merged,
[draft PR #86](https://github.com/24-HUB/poker-game/pull/86) to `dev`.
At 06:10 UTC five-hour remaining 32% (reset Dec 31 08:59 UTC),
weekly 71% (reset Jan 6 02:27 UTC).

[Hosted evidence](docs/releases/2026-10-19-m5-completion.md#a1-hosted-socket-checks--2026-12-31-utc).
Operator reported revocation for C and D. D delivery, password update,
zero remaining sessions and unchanged progression confirmed. Smoke passed.
D login and sign-out passed. Atlas confirmed one new session then zero
at 06:09:34 UTC. Documentation diff checked. Operator stopped after D.
No further testing or sends. C delivery fell outside its window. Resume
only if requested with separate approval for C account and login checks.
G7.5 remains on hold pending A1 and the hosted backup drill. Manual merge only.

### A1 socket observer — 2026-12-31

`codex/a1-socket-observer`, observer commit `5e81f121` after #84 merged,
[draft PR #85](https://github.com/24-HUB/poker-game/pull/85) to `dev`.
At 04:11 UTC five-hour remaining 76% (reset Dec 31 08:59 UTC),
weekly 78% (reset Jan 6 02:27 UTC).

Two local Chromium tests passed including explicit same-socket rejection,
HTTP 401 and an inconclusive reload. Full `pnpm check` passed including
282 server tests, 177 web tests, local restore checks and production builds.
No hosted operations. The switching window excluded resets and has ended.
Next, obtain separate attended C/D approval and repeat preflight before
using the [operator procedure](docs/releases/2026-10-19-m5-completion.md#a1-hosted-socket-procedure--2026-12-31-utc).
Hosted socket evidence and the hosted backup drill remain outstanding.
Keep G7.5 on hold. Manual merge only.

### A1 session checks — 2026-12-27

A1 session checks on `codex/a1-session-checks`, test commit `2c3f3171`,
[draft PR #84](https://github.com/24-HUB/poker-game/pull/84) to `dev`
after #83 merged. At 14:08 UTC five-hour remaining 16% (reset Dec 27
18:43 UTC), weekly 73% (reset Jan 3 04:46 UTC).

[Evidence](docs/releases/2026-10-19-m5-completion.md#a1-session-checks--2026-12-27-utc).
Focused local same-socket revocation and 18 web tests passed. Full
`pnpm check` passed with the documented age tools on the process PATH.
Hosted C/D switching only, 14:00–15:00 UTC. No resets, mail or gameplay.
Same-tab C → D → C passed for the default accounts. Both signed out.
Atlas confirmed zero live sessions and unchanged progression at 14:07 UTC.
Next, prepare an observable hosted socket check before seeking separate
reset approval. Preserve each original socket and compare protected
`connection:check` acknowledgements before and after reset. Do not
repeat mail or switching automatically. G7.5 on hold. Manual merge only.

### A1 recovery with C and D — 2026-12-27

Probe C signed out on `codex/a1-attended-verification`, previous checkpoint `44a5995c`,
[draft PR #83](https://github.com/24-HUB/poker-game/pull/83) to `dev`.
At 13:56 UTC five-hour remaining 54% (reset Dec 27 18:43 UTC),
weekly 79% (reset Jan 3 04:46 UTC).

[Recovery entry](docs/releases/2026-10-19-m5-completion.md#a1-recovery-with-c-and-d--2026-12-27-utc).
Prior window 04:50–06:20 UTC. CI, health, Worker, Render, sender,
quota and projected baseline passed. Seven of nine sends used, all delivered.
D expiry, replacement, password change, reuse rejection and HTTP revocation
passed. D socket revocation remains unverified.
Operator confirmed D's old password failed, new login showed avatars and
they signed out. Atlas confirmed unchanged progression and zero live sessions.
The first C reset sequence ended without a password change. The operator
carried forward expiry evidence into the C-only 13:47–14:47 UTC window.
Two fresh sends delivered. C replacement, password change, HTTP revocation
and reuse rejection passed. Operator confirmed old password rejected.
New login confirmed in Chrome and HTTP. Signed out, both browsers rejected
access. Atlas confirmed zero C sessions and unchanged progression.
Health, Render flags and send counts checked. No more mail planned.
Next, review how to observe a protected event on a pre-reset Socket.IO
connection before any separately approved hosted test. C and D socket
revocation and full switching isolation remain open. Documentation diff checked.
No pending code edits. Keep PR draft for manual review.
G7.5 remains on hold.

### A1 Probe C passed — 2026-12-27

Branch `codex/a1-attended-verification` from `05440b27`, delivery evidence
`e122719a`,
[draft PR #83](https://github.com/24-HUB/poker-game/pull/83) targeting
`dev`. At 03:10 UTC five-hour remaining 2% (reset Dec 27 07:12 UTC),
weekly 55% (reset Jan 2 01:59 UTC). Previous checkpoint `5a3cad9c`.

[Entry refresh](docs/releases/2026-10-19-m5-completion.md#a1-attended-verification--2026-12-27-utc).
Sender, quota and projected baseline checked. Merged #82 CI passed,
Render live at `05440b27`, standard public smoke passed after deploy.
Documentation diff checked. No local application suite.

Probe C only, 02:39–04:09 UTC. Signup succeeded at 02:48:22 UTC with
the normal invite requirement. First code rejected after expiry. Brevo
confirmed all three sends delivered. No retries or additional sends planned.
Operator confirmed code two was rejected before using code three.
Browser confirmed verification and a fresh page remained signed out.
Reuse rejected before expiry. Password login, lobby identity, sign-out,
projected exit baseline, mail count and public smoke passed. Do not
repeat C. Next recheck usage, fetch and agree on two deliverable recovery
fixtures and a new attended window. No resets to mock A/B addresses.
Recovery, revocation, switching and final controls remain open.
Keep G7.5 on hold. No pending code edits.

### G7.5 Worker preflight — 2026-12-27

Branch `codex/g75-release-preflight` from `2785cc4c`, guide `4b142683`,
[draft PR #82](https://github.com/24-HUB/poker-game/pull/82) targeting `dev`.
At 02:20 UTC five-hour remaining 89% (reset Dec 27 07:12 UTC), weekly
69% (reset Jan 2 01:59 UTC).

[Preflight evidence](docs/releases/2026-10-19-m5-completion.md#g75-worker-preflight--2026-12-27-utc).
Confirmed Worker target, rollback version and live Render revision.
Readiness recovered after two failures. Hosted `/club/` still ends at 404.
Fresh Godot export, Linux build, dry run, local Chromium at both sizes
and whitespace checks passed. No pending implementation edits.

User requires mail delivery and backup checks before publication. No upload.
Next refresh A1 entry evidence and run `node scripts/smoke-deployment.mjs`
with the P1 public origin before starting the attended A1 window.
Keep backup operations separately scoped and refresh preflight before release.

### A1 pre-send checkpoint — 2026-12-26

Branch `codex/a1-account-verification` from `f3eb6cf7`, evidence `1a0c015b`,
[draft PR #81](https://github.com/24-HUB/poker-game/pull/81) targeting `dev`.
At 16:16 UTC five-hour remaining 8% (reset Dec 26 18:36 UTC), weekly
71% (reset Jan 2 01:59 UTC). Saved before a multi-step timed window.

[A1 entry record](docs/releases/2026-10-19-m5-completion.md#a1-account-verification-and-recovery--2026-12-26-bangkok).
User confirmed private inbox and credential access and approved 90 attended
minutes, new Verification Probe C and A/B resets, 3 planned sends plus
1 justified retry each, 12 total. No sends, signup, password changes or
gameplay. Window not started. All live A1 outcomes pending. No pending edits.

Merged CI, deployment, sender, quota, projected A/B and public smoke passed.
Documentation checks only locally. Resume on this branch, recheck limits,
fetch, refresh time-sensitive host, quota and projected entry evidence and
run `node scripts/smoke-deployment.mjs` with the P1 public origin. Record
start and cutoff with the operator present. Hand off C signup for private
entry. Its first message starts the real expiry test. Update #81.

### P1 hosted refresh — 2026-12-26

Branch `codex/p1-hosted-preflight` from `cdc88f66`, initial inventory
`05181d30`, [draft PR #80](https://github.com/24-HUB/poker-game/pull/80)
targeting `dev`. At 15:47 UTC the five-hour window had 32% remaining
(reset Dec 26 18:36 UTC) and weekly 74% (reset Jan 2 01:59 UTC).

[Hosted inventory and five proposed windows](docs/releases/2026-10-19-m5-completion.md#p1-hosted-refresh--2026-12-26-bangkok).
Merged CI passed. After three failed readiness checks, Atlas became active
and Render automatically deployed #79. Shell 200 and readiness ready.
Projected A/B baseline unchanged, one live authority, Brevo sender matched.
Godot still returns 404. No provider changes by the agent, mail or gameplay.
Checked local links and whitespace. Documentation only, no local app suite.

No pending edits. Hold live execution. Next confirm A/B inbox ownership,
C disposition and a separately approved A1 window, then refresh entry
checks. Resolve Godot target and release approval separately. Three R2/R3
methods remain blocked before friends play.

### G7.6 Godot feedback kit — 2026-12-26

Branch `codex/g76-feedback` from `2f4910c7`, kit `acd450dc`,
[PR #79](https://github.com/24-HUB/poker-game/pull/79) targeting `dev`.
At 15:15 UTC the five-hour window had 79% remaining (reset Dec 26
18:36 UTC) and weekly 82% (reset Jan 2 01:59 UTC).

The [operator worksheet](docs/releases/g76-friends-session.md) and
[player questionnaire](docs/releases/g76-player-feedback.md) are prepared.
Reviewed rules, plan, links, six empty participant rows, ten unrun checks
and `git diff --check`. Documentation only. No application tests needed.

No pending kit edits. Live acceptance remains pending by request. No
deployment, invitations or responses. Next review PR #79 for manual merge.
Before collecting feedback, verify current P1 through R4 passes and obtain
separate approval for the six-person window. F1 and X1 remain unrun.

### G7.5 Godot hosted preparation — 2026-12-26

Branch `codex/g75` from `218c6d11`, implementation `dad37a65`,
[PR #78](https://github.com/24-HUB/poker-game/pull/78) targeting `dev`.
At 13:49 UTC the five-hour window had 88% remaining (reset Dec 26
18:36 UTC) and weekly 83% (reset Jan 2 01:59 UTC). No pending code edits.

The [opt-in candidate](prototype/web/README.md#hosted-playtest-candidate)
adds `/club/` beside the existing account pages and reuses the Worker proxy.
No deployment. The isolated demo still rejects API and socket paths.

- Frozen install and `pnpm check` passed with age on PATH after an initial
  restore failure. Nine restore checks, 499 package tests and builds passed.
  The separate local two-player recovery drill passed. Stopped test services.
- Windows denied symlinks. Linux OpenNext packaging and Wrangler dry run
  passed with the existing Web export. Local Chromium verified both sizes
  with mocked signed-out auth, account routes, origin guards and matching
  engine and pack bytes. Local workerd required August 27 compatibility.
  The configured September 26 date and physical phones remain untested live.
- Next review PR #78 CI before manual merge. Obtain separate authorization
  for hosted verification before G7.6 feedback.

### G7.4 Godot recovery drills — 2026-12-26

Branch `codex/g74-recovery-drills` from `4b3aebd9`, tests `01b5b642`,
[PR #77](https://github.com/24-HUB/poker-game/pull/77) targeting `dev`.
No pending edits. At 03:15 UTC the five-hour window had 6% remaining
(reset Dec 26 06:59 UTC) and the weekly window 85% (reset Jan 2 01:59 UTC).

The [local drill](prototype/web/README.md#local-reconnect-and-restart-drill)
passed with the #76 Web export. The guest recovered its seat, stack,
private cards and deadline. Restarting NestJS within one Node process
aborted the next hand without rewards, preserved committed results and
equipment, and allowed a fresh session. No gameplay changes.

- Frozen install, purchase recovery and `pnpm check` passed including
  typechecks, nine restore checks, 499 package tests and production builds.
  Removed disposable services. No local blockers.
- Physical phones, process crashes and hosted sleep remain unverified.
  Next review PR #77 CI before manual merge. Recheck usage and read the
  plan before G7.5 hosted preparation. No deployment authorized.

### G7.3 Godot mobile compatibility — 2026-12-26

Branch `codex/g73-mobile-compatibility` from `bd387874`, implementation
`a5926113`, [draft PR #76](https://github.com/24-HUB/poker-game/pull/76)
targeting `dev`. No pending code edits. At 03:04 UTC the five-hour window
had 24% remaining (reset Dec 26 06:59 UTC) and the weekly window 88%
(reset Jan 2 01:59 UTC).

[Mobile checks](prototype/web/README.md#mobile-checks) reproduced WebKit
framebuffer errors and a black table after rotation. A fixed WebKit
buffer, antialiasing and logical viewport resizing passed rotation, call,
replay and sign-out. Local iPhone 13 WebKit and Pixel 5 Chromium profiles
showed controls after 1,838 and 1,392 ms respectively. Two-second browser
callback samples had p95 gaps of 33 and 50 ms. These are emulation results.

- Mixed touch and desktop NestJS multiplayer passed through the daily cap,
  equipment, practice and six-player showdown. Godot headless suites, Web
  export, eight bridge tests, demo, mock auth, room fixtures at both sizes
  and Wrangler dry run passed. Disposable services removed.
- Frozen install and `pnpm check` passed with typechecks, nine restore
  checks, 499 package tests and production builds. No deployment or
  separate Next.js browser run.
- Blocked on physical devices. No phones connected. Next run the linked
  checklist on iOS Safari and Android Chrome, record results in #76 and
  review CI before manual merge. G7.4 covers reconnect and restart drills.

### G7.2 Godot multiplayer verification — 2026-12-26

Branch `codex/g72-multiplayer` from `32cdb91d`, implementation `133b4b3a`,
[PR #75](https://github.com/24-HUB/poker-game/pull/75) targeting `dev`.
No pending edits. At 02:37 UTC the five-hour window had 60% remaining
(reset Dec 26 06:59 UTC) and the weekly window 94% (reset Jan 2 01:59 UTC).

The [local multiplayer test](prototype/web/README.md#local-multiplayer-test)
passed against NestJS and a disposable replica set. Independent desktop
Chromium clients played 17 heads-up hands through the ticket cap, one
unrewarded bot hand and two six-player hands. Verified invite rotation,
control takeover, private deals, reveals, stack continuity, standings,
history, wallets and earned equipment after sign-in. Fixed an initial test
timeout by claiming control when a restored seat is in observer mode.

- Frozen install and `pnpm check` passed including typechecks, nine
  restore checks, 499 package tests and production builds. No lint script.
- Godot import, both headless suites, Web export and preparation, eight
  bridge checks, purchase recovery and fixture room flows at 1280×720
  and 360×640 passed. Removed disposable services.
- Separate Next.js browser tests, physical devices, server restart drills
  and hosted play were outside this local Godot run. No local blockers.
  Next review PR #75 CI before manual merge, then begin G7.3 mobile
  compatibility and performance checks.

### G7.1 Godot playtest audit — 2026-12-26

Branch `codex/g71-playtest-audit` from `9467b86d`, audit `421f4f1c`,
[PR #74](https://github.com/24-HUB/poker-game/pull/74) targeting `dev`.
No pending implementation edits. At 02:12 UTC the five-hour window had
85% remaining (reset Dec 26 06:59 UTC) and the weekly window 98%
(reset Jan 2 01:59 UTC).

G6 closed at G6.26. The [G7.1 audit](docs/releases/2026-12-26-godot-playtest-audit.md)
records local coverage and gaps. Fixture room play and seeded purchases
passed separately. Friends play remains on hold.

- Frozen install and `pnpm check` passed after Docker recovered, including
  typechecks, nine restore checks, 499 package tests and production builds.
- Godot import, headless suites, Web export, preparation, eight bridge
  tests, local demo and room flows at both sizes, mock auth, real NestJS
  purchase recovery and Wrangler dry run passed. Local services cleaned up.
- No deployment or live accounts used. No local blockers. Next review
  PR #74 CI before manual merge. Start G7.2 with a loopback HTTP and
  Socket.IO harness for two independent Godot clients against NestJS.

### G6.26 Godot current street bet — 2026-12-25

Branch `codex/g626-current-bet` from `915c194b`, implementation
`23b6e568`, [PR #73](https://github.com/24-HUB/poker-game/pull/73)
targeting `dev`. No pending implementation edits. At 15:27 UTC the
five-hour window had 10% remaining (reset Dec 25 17:23 UTC) and the
weekly window 32% (reset Dec 27 06:11 UTC).

[Live poker](prototype/web/README.md#live-poker) shows the server's
current street bet below the pot during betting. Zero bets, pauses and
results clear the label. No changes to game rules or deployment.

- Frozen install and `pnpm check` passed including typechecks, nine
  restore checks, 499 package tests and production builds. No lint script.
- Godot 4.5.1 import, both headless suites, Web export and preparation
  passed. Local Chromium room tests and visual checks passed at
  1280×720 and 360×640. Removed disposable MongoDB services.
- Skipped physical devices, hosted play and separate Next.js browser
  tests for this Godot change.
- No local blockers. Next review PR #73 CI before manual merge.

### G6.25 Godot heads-up blinds — 2026-12-25

Branch `codex/g625-heads-up-blinds` from `44f7f190`, implementation
`cf876916`, [PR #72](https://github.com/24-HUB/poker-game/pull/72)
targeting `dev`. No pending implementation edits. At 15:00 UTC the
five-hour window had 15% remaining (reset Dec 25 17:23 UTC) and the
weekly window 33% (reset Dec 27 06:11 UTC).

[Live poker](prototype/web/README.md#live-poker) shows D/SB when the
server assigns both roles to one seat, including when eliminated
players watch. No gameplay changes or deployment.

- Frozen install and `pnpm check` passed including typechecks, nine
  restore checks, 499 package tests and production builds. No lint script.
- Godot 4.5.1 import, both headless suites, Web export and preparation
  passed. Local Chromium room tests and visual checks passed at
  1280×720 and 360×640. Removed disposable MongoDB services.
- Skipped physical devices, hosted play and separate Next.js browser
  tests for this Godot change.
- No local blockers. Based on #71 while GitHub still showed #70 open.
  Next review PR #72 CI before manual merge.

### G6.24 Godot eliminated seats — 2026-12-25

Branch `codex/g624-eliminated-seats` from `c4ffe111`, implementation
`d6023b57`, chip display `c36716b2`, [PR #71](https://github.com/24-HUB/poker-game/pull/71)
targeting `dev`. No pending edits. At 14:15 UTC the five-hour window
had 24% remaining (reset Dec 25 17:23 UTC) and the weekly window 34%
(reset Dec 27 06:11 UTC).

[Live poker](prototype/web/README.md#live-poker) marks previously
eliminated seats Out without card backs. All-in players keep their
cards. Zero stacks have no decorative chips. No backend change or
deployment.

- Frozen install and `pnpm check` passed including typechecks, nine
  restore checks, 499 package tests and production builds. No lint script.
- Godot 4.5.1 import, both headless suites, Web export and preparation
  passed. Inspected local Chromium at 1280×720 and 360×640. Reran
  Godot and browser checks after removing chips from empty stacks.
- Removed disposable MongoDB services. Physical devices, hosted games
  and separate Next.js browser tests skipped for this Godot change.
- Tested independently on latest dev at #69. GitHub still reported #70
  open during verification. Next review PR #71 CI before manual merge.

### G6.23 Godot recap hand links — 2026-12-25

Branch `codex/g623-review-highlights` from `c4ffe111`, implementation
`40ddcf2f`, desktop spacing `0e7847b1`, [PR #70](https://github.com/24-HUB/poker-game/pull/70)
targeting `dev`. No pending edits. At 14:05 UTC the five-hour window
had 46% remaining (reset Dec 25 17:23 UTC) and the weekly window 38%
(reset Dec 27 06:11 UTC).

[Recap details](prototype/web/README.md#final-standings) link the biggest
gain and loss to the exact hand in history. Retry preserves the target
and Refresh returns to the latest hand. No backend changes or deployment.

- Frozen install and `pnpm check` passed including typechecks, nine
  restore checks, 499 package tests and production builds. No lint script.
- Godot 4.5.1 import, both headless suites, Web export and preparation
  passed. Local Chromium passed at 1280×720 and 360×640. Inspected
  both layouts and reran Godot and browser checks after correcting the
  desktop divider spacing.
- Removed disposable MongoDB services. Physical devices, hosted games
  and separate Next.js browser tests skipped for this Godot change.
- No local blockers. Next review PR #70 CI before manual merge.

### G6.22 Godot session recap details — 2026-12-25

Branch `codex/g622-recap-details` from `71b44692`, implementation
`6397e090`, [PR #69](https://github.com/24-HUB/poker-game/pull/69)
targeting `dev`. No pending edits. At 13:55 UTC the five-hour window
had 61% remaining (reset Dec 25 17:23 UTC) and the weekly window 40%
(reset Dec 27 06:11 UTC).

[Session recap details](prototype/web/README.md#final-standings) show
sole and shared wins, largest chip gain and loss by hand, and verified
participation and bonus tickets. No extra history reads, backend changes
or deployment.

- Frozen install and `pnpm check` passed including typechecks, nine
  restore checks, 499 package tests and production builds. No lint script.
- Godot 4.5.1 import, both headless suites, Web export and preparation
  passed. Local Chromium passed at 1280×720 and 360×640 including
  return navigation and request counts. Inspected both layouts.
- Removed disposable MongoDB services. Physical devices, hosted games
  and separate Next.js browser tests skipped for this Godot change.
- No local blockers. Next review PR #69 CI before manual merge.

### G6.21 Godot personal session recap — 2026-12-25

Branch `codex/g621-session-recap` from `2b16a67c`, implementation
`d9f8b38b`, fixture adjustment `6eadc565`, [PR #68](https://github.com/24-HUB/poker-game/pull/68)
targeting `dev`. No pending edits. At 13:47 UTC the five-hour window
had 72% remaining (reset Dec 25 17:23 UTC) and the weekly window 42%
(reset Dec 27 06:11 UTC).

[Final standings](prototype/web/README.md#final-standings) offer an
optional recap of completed hands, personal wins including shared wins,
and verified tickets. Reads every history page on request and clears
the recap on navigation. No backend changes or deployment.

- Frozen install and `pnpm check` passed including typechecks, nine
  restore checks, 499 package tests and production builds. No lint script.
- Godot 4.5.1 import, both headless suites, Web export and preparation
  passed after correcting an incomplete receipt fixture. Local Chromium
  passed at 1280×720 and 360×640 with three history pages. Inspected
  both layouts after aligning sample chip and ticket totals.
- Removed disposable MongoDB services. Physical devices, hosted games
  and separate Next.js browser tests skipped for this Godot change.
- No local blockers. Next review PR #68 CI before manual merge.

### G6.20 Godot session net chips — 2026-12-24

Branch `codex/g620-session-net` from `3b9f6667`, implementation
`860631d1`, [PR #67](https://github.com/24-HUB/poker-game/pull/67)
targeting `dev`. No pending edits. At 13:38 UTC the five-hour window
had 46% remaining (reset Dec 24 17:17 UTC) and the weekly window 49%
(reset Dec 27 06:11 UTC).

[Final standings](prototype/web/README.md#final-standings) show each
player’s net chips using the equal starting stacks and conserved total.
No backend changes or deployment.

- Frozen install passed. The first check reported AUTH_FAILED for both
  generated restore accounts. Cause unconfirmed. The unchanged rerun of
  `pnpm check` passed typechecks, nine restore checks, 499 package tests
  and production builds. No lint script.
- Godot 4.5.1 import, both headless suites, Web export and preparation
  passed. Local Chromium passed at 1280×720 and 360×640. Inspected
  both layouts including six players, ties, zero net and a zero stack.
- Removed disposable MongoDB services. Physical devices, hosted games
  and separate Next.js browser tests skipped for this Godot change.
- No local blockers. Next review PR #67 CI before manual merge.

### G6.19 Godot hand history refresh — 2026-12-24

Branch `codex/g619-history-refresh` from `23b5c2b2`, implementation
`483beb9f`, mobile spacing `1fda1664`, [PR #66](https://github.com/24-HUB/poker-game/pull/66)
targeting `dev`. No pending edits. At 13:17 UTC the five-hour window
had 60% remaining (reset Dec 24 17:17 UTC) and the weekly window 52%
(reset Dec 27 06:11 UTC).

[Hand history](prototype/web/README.md#hand-history) flags new results
without changing the selected hand. Failed or stale refreshes preserve
verified hands and the older-page cursor. No backend change or deployment.

- Frozen install and `pnpm check` passed including typechecks, nine
  restore checks, 499 package tests and production builds. No lint script.
- Godot 4.5.1 import, both headless suites, Web export and preparation
  passed. Local Chromium passed at 1280×720 and 360×640 including the
  new result, failed refresh and retry. Inspected both layouts and reran
  Godot and browser tests after correcting mobile button spacing.
- Removed disposable MongoDB services. Physical devices, hosted games
  and separate Next.js browser tests skipped for this Godot change.
- No local blockers. Next review PR #66 CI before manual merge.

### G6.18 Godot hand history retry — 2026-12-24

Branch `codex/g618-history-retry` from `5a0f3753`, implementation
`970a8b55`, [PR #65](https://github.com/24-HUB/poker-game/pull/65)
targeting `dev`. No pending edits. At 12:52 UTC the five-hour window
had 70% remaining (reset Dec 24 17:17 UTC) and the weekly window 53%
(reset Dec 27 06:11 UTC).

[Hand history](prototype/web/README.md#hand-history) keeps verified
results available when an older page fails. Retry requests the same
page. Failed identity checks still clear cached hands. No backend
changes or deployment.

- Frozen install and `pnpm check` passed including typechecks, nine
  restore checks, 499 package tests and production builds. No lint script.
- Godot 4.5.1 import, both headless suites, Web export and preparation
  passed. Local Chromium passed at 1280×720 and 360×640 including
  failure and retry with the same cursor. Inspected both layouts.
- Removed disposable MongoDB services. Physical devices, hosted games
  and separate Next.js browser tests skipped for this Godot change.
- No local blockers. Next review PR #65 CI before manual merge.

### G6.17 Godot turn clock in Room and History — 2026-12-24

Branch `codex/g617-away-clock` from `8a45a7e9`, implementation
`699a3fdc`, browser fixture `64f864e8`, [PR #64](https://github.com/24-HUB/poker-game/pull/64)
targeting `dev`. No pending edits. At 12:42 UTC the five-hour window
had 78% remaining (reset Dec 24 17:17 UTC) and the weekly window 54%
(reset Dec 27 06:11 UTC).

[Live poker](prototype/web/README.md#live-poker) shows the server’s
remaining turn time on the return button in Room and Hand history.
No backend changes or deployment.

- Frozen install passed. The first check required a clean commit.
  The committed rerun of `pnpm check` passed typechecks, nine restore
  checks, 499 package tests and production builds. No lint script.
- Godot 4.5.1 import, headless smoke, Web export and preparation passed.
  Fixed a fixture that read receipts from an active hand. Chromium passed
  at 1280×720 and 360×640 including expiry and preserving the selected
  hand during a turn update. Removed disposable MongoDB services.
- Physical devices, hosted games and separate Next.js browser tests
  skipped for this Godot change. No local blockers.
- Next review PR #64 CI before manual merge.

### G6.16 Godot table history shortcut — 2026-12-24

Branch `codex/g616-table-history` from `ab5b1ce7`, implementation
`d3beabfb`, [PR #63](https://github.com/24-HUB/poker-game/pull/63)
targeting `dev`. No pending code edits. At 12:28 UTC the five-hour window
had 86% remaining (reset Dec 24 17:17 UTC) and the weekly window 56%
(reset Dec 27 06:11 UTC).

[Hand history](prototype/web/README.md#hand-history) opens directly
from the live table or through Room. Both controls wait for sync.
No backend changes or deployment.

- Frozen install passed. The first check lacked age-keygen on PATH.
  With the existing age tools on PATH, `pnpm check` passed including
  typechecks, nine restore checks, 499 package tests and production builds.
  No lint script. Removed disposable MongoDB services.
- Godot 4.5.1 import, headless tests, Web export and preparation passed.
  Chromium passed at 1280×720 and 360×640 with local fixtures, including
  retry, matching history via both routes and no extra poker actions.
- Physical devices, hosted games and separate Next.js browser tests
  skipped for this Godot change. No local blockers.
- Next review PR #63 CI before manual merge.

### G6.15 Godot end-of-hand presentation — 2026-12-23

Branch `codex/g615-hand-results` from `504beef3`, implementation
`06726d73`, [draft PR #62](https://github.com/24-HUB/poker-game/pull/62)
targeting `dev`. No pending code edits. At 13:19 UTC the five-hour window
had 10% remaining (reset Dec 23 17:10 UTC) and the weekly window 58%
(reset Dec 27 06:11 UTC).

[Live poker](prototype/web/README.md#live-poker) highlights winning seats
and shows the outcome, personal net chips and ticket receipt after the
server commits the hand. No backend change or deployment.

- Frozen install and `pnpm check` passed, including typechecks, nine
  restore checks, 499 package tests and production builds. No lint script.
- Godot 4.5.1 import, Web export, preparation and headless tests passed.
  Chromium passed at 1280×720 and 360×640 with local fixtures, including
  countdown stability and clearing the panel on the next hand.
- Removed disposable services. Physical devices, hosted games and
  separate Next.js browser tests skipped for this Godot change.
- No local blockers. Next review PR #62 CI before manual merge.

### G6.14 Godot winning hands — 2026-12-23

Branch `codex/g614-winning-hands` from `5bc60843`, implementation
`0afe175b`, [draft PR #61](https://github.com/24-HUB/poker-game/pull/61)
targeting `dev`. No pending code edits. At 13:03 UTC the five-hour window
had 22% remaining (reset Dec 23 17:10 UTC) and the weekly window 60%
(reset Dec 27 06:11 UTC).

[Hand history](prototype/web/README.md#hand-history) → Cards → Best five
shows each showdown winner’s combination, card sources, kickers and
share by pot. No backend change or deployment.

- Frozen install and `pnpm check` passed, including typechecks, nine
  restore checks, 499 package tests and production builds. No lint script.
- Godot 4.5.1 import, Web export, preparation and headless checks passed.
  The first browser run caught incorrect board labels and a missing
  mobile action. Fixed numeric comparisons and added a JSON regression.
  Both Chromium reruns passed. Inspected a split straight flush at
  1280×720 and three queens with two kickers at 360×640.
- Used fixtures and removed disposable services. Physical devices,
  hosted games and separate Next.js browser tests skipped.
- No local blockers. Next review PR #61 CI before manual merge.

### G6.13 Godot hand outcomes — 2026-12-23

Branch `codex/g613-hand-outcomes` from `daa25199`, implementation
`5f9d1be9`, [draft PR #60](https://github.com/24-HUB/poker-game/pull/60)
targeting `dev`. No pending code edits. At 12:52 UTC the five-hour window
had 33% remaining (reset Dec 23 17:10 UTC) and the weekly window 62%
(reset Dec 27 06:11 UTC).

[Hand history](prototype/web/README.md#hand-history) now shows the board,
public showdown cards, hand names and fold outcomes. Folded cards stay
hidden. No backend change or deployment.

- Frozen install and `pnpm check` passed, including typechecks, nine
  restore checks, 499 package tests and production builds. No lint script.
- Godot 4.5.1 import, Web export and preparation passed. Headless and
  Chromium checks passed at 1280×720 and 360×640 after adjusting spacing.
- Local NestJS bot check missed the session-end transition once. The
  isolated rerun passed and showed a preflop fold without revealing cards.
  Services removed. Physical devices and separate Next.js browser checks
  skipped for this Godot change.
- No local blockers. Next review PR #60 CI before manual merge.

### G6.12 Godot pot details — 2026-12-23

Branch `codex/g612-pot-details` from `d973cf39`, implementation
`c5e953d9`, [draft PR #59](https://github.com/24-HUB/poker-game/pull/59)
targeting `dev`. No pending code edits. At 12:39 UTC the five-hour window
had 42% remaining (reset Dec 23 17:10 UTC) and the weekly window 63%
(reset Dec 27 06:11 UTC).

[Hand history](prototype/web/README.md#hand-history) shows eligibility
and payouts by pot with uncalled chips listed separately. Old hands and
payout mismatches retain the summary. No backend change or deployment.

- Frozen install and `pnpm check` passed, including typechecks, nine
  restore checks, 499 package tests and production builds. No lint script.
- Godot 4.5.1 import, Web export and preparation passed. Headless and
  Chromium checks passed at 1280×720 and 360×640.
- Local NestJS practice confirmed a 20-chip pot and 10-chip return to
  Bot 1. Disposable services removed. Physical devices and separate
  Next.js browser checks skipped for this Godot change.
- No local blockers. Next review PR #59 CI before manual merge.

### G6.11 Godot bet sizing — 2026-12-23

Branch `codex/g611-bet-presets` from `3550265b`, implementation
`62fbbbe5` and mobile adjustment `1dfaaa4e`,
[draft PR #58](https://github.com/24-HUB/poker-game/pull/58) targeting
`dev`. No pending code edits. At 12:26 UTC the five-hour window had
60% remaining (reset Dec 23 17:10 UTC) and the weekly window 66%
(reset Dec 27 06:11 UTC).

[Live poker](prototype/web/README.md#live-poker) offers Min, ½ pot, Pot
and Max before submission. The current bet determines the raise label.
No backend change or deployment.

- Frozen install and `pnpm check` passed, including typecheck, nine
  restore checks, 499 package tests and production builds. No lint script.
- Godot 4.5.1 import, export, preparation and headless checks passed at
  both sizes. Desktop Chromium passed. Mobile navigation initially hit
  ERR_NO_BUFFER_SPACE and passed in a fresh browser. After fixing a
  six-player overlap, headless and mobile checks passed again.
- Local NestJS confirmed one pot raise to 60 after explicit submission
  on a disposable replica set. Services removed. Physical devices,
  separate Next.js browser tests and backup rehearsal skipped.
- Next review PR #58 CI before manual merge.

### G6.10 Godot table clocks — 2026-12-23

Branch `codex/g610-table-clocks` from `61a7b303`, implementation
`46a2a780`, [draft PR #57](https://github.com/24-HUB/poker-game/pull/57)
targeting `dev`. No pending code edits. At 12:14 UTC the five-hour window
had 87% remaining (reset Dec 23 17:10 UTC) and the weekly window 70%
(reset Dec 27 06:11 UTC).

[Live poker](prototype/web/README.md#live-poker) keeps turn deadlines
across room navigation and shows server-timed hand and session countdowns.
No backend change or deployment.

- Frozen install passed. `pnpm check` passed typecheck, nine restore
  checks and 217 package tests before interruption during server tests.
  After restarting Docker, the 282 server tests and production builds
  passed separately. No lint script.
- Godot 4.5.1 import, export, preparation, headless UI and lobby checks
  at both sizes and four bridge tests passed. Chromium verified expired
  input and countdowns at 1280×720 and 360×640. Local NestJS practice
  confirmed the session countdown and standings. Test services removed.
  Physical devices, Next.js browser tests and backup rehearsal skipped.
- Next review PR #57 CI before manual merge.

### G6.9 Godot final standings — 2026-12-22

Branch `codex/g69-session-results` from `1c9e6f90`, implementation
`4ab418df`, [draft PR #56](https://github.com/24-HUB/poker-game/pull/56)
targeting `dev`. No pending code edits. At 14:41 UTC the five-hour window
had 45% remaining (reset Dec 22 17:15 UTC) and the weekly window 75%
(reset Dec 27 06:11 UTC).

[Final standings](prototype/web/README.md#final-standings) show tied
places and link to the completed session’s history. Leaving, disconnecting,
reloading or starting a new session clears the summary. No server or
economy changes and no deployment.

- Frozen install passed. `pnpm check` passed typecheck and 43 checks
  before an isolated restore subprocess reported `ISOLATION_FAILED`.
  The cause is unknown. All nine restore checks passed on retry at the
  same commit. Separate package tests (499) and production builds passed.
  No lint script.
- Godot 4.5.1 import, Web export, preparation, headless UI and lobby
  checks at both sizes and three room bridge tests passed. Chromium
  room smoke passed twice at 1280×720 and 360×640.
- A local NestJS practice session on a disposable replica set passed
  host-requested ending, standings and history. Test services removed.
  Physical devices, Next.js browser tests and backup rehearsal skipped.
- Next review PR #56 CI before manual merge.

### G6.8 Godot hand history — 2026-12-22

Branch `codex/g68-hand-history` from `6046d8a0`, implementation `e279d627`,
[draft PR #55](https://github.com/24-HUB/poker-game/pull/55) targeting
`dev`. No pending code edits. At 12:58 UTC the five-hour window had
63% remaining (reset Dec 22 17:15 UTC) and the weekly window 78%
(reset Dec 27 06:11 UTC).

[Hand history](prototype/web/README.md#hand-history) shows committed
results during the current session. Play continues while browsing.
No server changes, migration or deployment.

- Frozen install and `pnpm check` passed, including typecheck, nine
  restore checks, 499 package tests and production builds. No lint script.
- Godot 4.5.1 import, headless UI and lobby checks at both sizes, Web
  export and preparation passed. Chromium room checks passed at 1280×720
  and 360×640, including retry, pagination, live updates and table return.
- The local integration run initially overlapped a NestJS rebuild.
  After the rebuild, Chromium showed the committed practice hand against
  NestJS and a disposable replica set. Services were removed. Physical
  devices, separate Next.js browser tests and backup rehearsal were skipped.
- Next review PR #55 CI before manual merge.

### G6.7 Godot bot seats — 2026-12-22

Branch `codex/g67-godot-bots` from `6b09ab67`, implementation `57ecf804`
and `52012c20`, [draft PR #54](https://github.com/24-HUB/poker-game/pull/54)
targeting `dev`. No pending code edits. At 12:37 UTC the five-hour window
had 80% remaining (reset Dec 22 17:15 UTC) and the weekly window 81%
(reset Dec 27 06:11 UTC).

[Private rooms](prototype/web/README.md#private-rooms) let the controlling
host manage bots while waiting. Bot sessions earn no tickets. No server
or economy change and no deployment.

- Frozen install passed. `pnpm check` passed typecheck and 43 checks
  before the restore runner rejected a dirty checkout. On the clean
  commit, separate runs passed all nine restore checks, 499 package
  tests and production builds. No lint script.
- Godot 4.5.1 import, headless UI and lobby checks at both sizes,
  Web export and preparation passed. Chromium room smoke passed at
  1280×720 and 360×640, including bot commands and reconnect.
- A local Chromium run with NestJS and a disposable replica set passed
  bot addition, removal, re-addition and practice start. Physical phones,
  separate Next.js browser tests and backup rehearsal were not tested.
- Next review PR #54 CI before manual merge.

### G6.6 Godot ticket wallet and hand rewards — 2026-12-16

Branch `codex/g66-ticket-rewards` from `ba4beb9a`, implementation
`9df5830c`, [draft PR #53](https://github.com/24-HUB/poker-game/pull/53)
targeting `dev`. Verification notes pushed in `753181a8`. No pending
code edits. At 04:55 UTC the five-hour window had 9% remaining
(reset Dec 16 08:00 UTC) and the weekly window
86% (reset Dec 23 03:00 UTC).

[Tickets](prototype/web/README.md#tickets) shows verified wallet data,
UTC earning progress and the player's committed hand receipt. No economy
change or deployment.

- Frozen install and `pnpm check` passed, including 499 package tests,
  nine restore checks, typecheck and production builds. No lint script.
- Godot import, headless UI and lobby at both sizes, Web export and
  preparation passed. Chromium passed desktop auth and both sizes for
  practice, wallet, room and reward flows.
- After a second-browser startup timeout, the isolated two-player retry
  passed with a longer startup window. Both private receipts matched the
  balances and allowances on a disposable replica set. Services removed.
  Separate Next.js browser and backup checks were not rerun.
- Next review the latest PR #53 CI checks before manual merge.

### G6.5 Illustrated Godot rewards — 2026-12-16

Branch `codex/g65-cosmetic-reveals` from `798209fe`, implementation
`0c806b20`, [draft PR #52](https://github.com/24-HUB/poker-game/pull/52)
targeting `dev`. No pending code edits. At 04:30 UTC the five-hour
window had 37% remaining (reset Dec 16 08:00 UTC) and the weekly window
90% (reset Dec 23 03:00 UTC).

[Cosmetic pulls](prototype/web/README.md#cosmetic-pulls) show committed
artwork and selectable results. Collection previews use the same textures.
Run `node prototype/web/stage-cosmetics.mjs` before import. This branch
shares the staging script with #51 and builds independently. No server,
economy or deployment changes.

- Frozen install and `pnpm check` passed with 499 workspace tests, nine
  restore checks, typecheck and production builds. No lint script.
- Godot 4.5.1 import, headless UI and lobby at both sizes, Web release,
  preparation, four bridge tests and Wrangler dry run passed. Chromium
  passed desktop auth and both sizes for practice, rooms and poker. The
  mobile test visited all ten results and returned to the first with one
  POST and one receipt lookup after simulated response loss.
- Local NestJS and a disposable replica set passed Chromium reload recovery,
  both purchase sizes, ledger, balance, ownership and equip. Test services
  were removed. Physical devices, separate Next.js browser tests and backup
  rehearsals were not run. Next review #52 CI and #51 before manual merge.

### G6.4 Godot table cosmetics — 2026-12-16

Branch `codex/g64-table-cosmetics` from `012e749e`, implementation
`0b28a2a6`, [PR #51](https://github.com/24-HUB/poker-game/pull/51)
targeting `dev`. The branch incorporated `origin/dev` through `f31a73d8`
after PRs #50, #52 and #53 merged. At 04:19 UTC the five-hour window
had 57% remaining (reset Dec 16 08:00 UTC) and the weekly window 93%
(reset Dec 23 03:00 UTC).

Run `node prototype/web/stage-cosmetics.mjs` before Godot import.
[Live poker](prototype/web/README.md#live-poker) uses the hand snapshot
for portraits and concealed opponent backs. No backend change or deployment.

- Frozen install and `pnpm check` passed, including typecheck, 9 isolated
  restore checks, 499 workspace tests and production builds. No lint script.
- Godot 4.5.1 import, UI and lobby checks at both sizes, Web release,
  preparation, four pull bridge tests and Wrangler dry run passed.
  Chromium passed desktop auth and desktop and mobile practice and room
  flows. Artwork comparisons verified reconnect and next-hand defaults.
- Two disposable NestJS players on a local replica set played through
  showdown. Resetting both slots mid-hand changed the snapshot on hand two.
  Test services were removed. Physical phones, separate Next.js Chromium
  and backup rehearsals were not tested here.
- Next review PR #51 checks before manual merge.

### G6.3 Godot cosmetic pulls — 2026-12-16

Implementation `1f44fa8a` merged in [#49](https://github.com/24-HUB/poker-game/pull/49)
while verification was underway. [Draft PR #50](https://github.com/24-HUB/poker-game/pull/50)
from `codex/g63-godot-pulls` to `dev` adds integration test `ce668606`
and verification notes `aae3132c`. The branch lacks merge commit `012e749e`.
No pending code edits. At 03:26 UTC the five-hour window had 80%
remaining (reset Dec 16 08:00 UTC) and the weekly window 97%
(reset Dec 23 03:00 UTC).

[Cosmetic pulls](prototype/web/README.md#cosmetic-pulls) use the existing
banner and wallet. Recovery checks for a receipt before resubmitting the
saved request. No backend change, migration or deployment.

- Frozen install, typecheck and production builds passed. No lint script.
  Godot 4.5.1 import, headless UI and lobby checks at both sizes, Web
  export, preparation, Wrangler dry run and four bridge tests passed.
- Chromium room smoke passed twice at 1280×720 and 360×640, including
  single and ten pulls with contract fixtures, lost replies and one POST
  per purchase. Separate auth, practice, Next.js and backup checks not rerun.
- After starting Docker, the [local integration test](prototype/web/README.md#local-purchase-integration-test)
  passed against NestJS and a disposable replica set. A seeded wallet
  funded a single pull recovered after response loss and reload, then a
  ten-pull. Receipts, debits, inventory and equipment after reload matched.
  The disposable services were removed.
- `pnpm check` passed typecheck, database initialization, deployment,
  economy, provisioning and operator checks, then stopped in restore
  because age was missing from PATH. With age 1.4.0 and a clean commit,
  `pnpm test:restore-accounts` passed 9/9. Separate recursive package
  tests passed 499/499 and `pnpm build` passed. The aggregate command was
  not repeated end to end. CI passed on `cca3cc27`. Next review the
  latest PR #50 checks before manual merge.

### G6.2 Godot equipment — 2026-12-15

Review [#46](https://github.com/24-HUB/poker-game/pull/46) first. The
user requested [draft #47](https://github.com/24-HUB/poker-game/pull/47)
on `codex/g62-godot-equipment` stacked against `codex/g61-godot-collection`
at `c9bf694d`. Implementation `78d0cfd5` is pushed. No pending code edits.
Codex usage windows and reset times were unavailable at 07:34 UTC.

The [Collection controls](prototype/web/README.md#collection) equip owned
items and restore either default through the existing versioned PUT.
A conflict refreshes the view without resubmitting. No backend changes,
purchases, ticket spending, game changes or deployment.

- Godot 4.5.1 import, headless UI and lobby tests, Web export, preparation
  and Wrangler dry run passed. Chromium passed auth on desktop and practice
  and room smokes at 1280×720 and 360×640. Two disposable accounts on a
  local replica set verified ownership rejection, both equips, a real 409,
  manual retry and both defaults. Native tests covered duplicate clicks,
  delayed responses, account switches and sign-out during identity checks.
- Frozen install, typecheck, production build and all six server equipment
  tests passed. The first `pnpm check` failed at the loopback deployment
  smoke. Database initialization, deployment, economy, provisioning and
  operator tests passed on rerun. Windows PowerShell 5 rejection and safe
  wrapper error tests skipped on Linux. No lint script.
- Docker Corepack could not fetch pnpm 10.33.0 from registry.npmjs.org in
  `test:restore-accounts`, including a direct retry. Restore and the full
  recursive package suite remain unverified for this stack. Separate backup,
  Next.js Chromium and OpenNext Worker checks were not rerun.
- Next run `pnpm check` on an isolated runner with Docker registry access.
  After #46 merges, retarget #47 to `dev` if needed and review the diff
  and CI before manual merge.

### G6.1 Godot Collection — 2026-12-15

Branch `codex/g61-godot-collection` from `origin/dev` at `f6e9c0c9`,
[draft PR #46](https://github.com/24-HUB/poker-game/pull/46) targeting `dev`.
Implementation `455e8f46` and browser verification update `e9988524` are
pushed. No pending implementation edits. Codex usage windows and
reset times were unavailable at 07:19 UTC.

The signed-in lobby reads the wallet and paginated inventory, resolves
both equipped slots and rechecks identity. A wallet GET can initialize a
zero wallet. Demo values remain offline. No new API, ownership changes,
equipment writes or deployment. See the [Collection guide](prototype/web/README.md#collection).

- Godot 4.5.1 import, UI and lobby smokes at both sizes, Web release,
  preparation and Wrangler dry run passed. Chromium passed auth on desktop
  and practice, Collection, room and poker smokes at 1280×720 and 360×640
  after timing retries. Two disposable NestJS accounts showed empty defaults
  through the live lobby. Populated results used contract fixtures. The
  native lobby smoke checked late responses across accounts.
- Frozen install, replica initialization, typecheck, deployment tests,
  economy, operator, applicable provisioning, contract, engine and web tests,
  production builds, OpenNext Worker and encrypted backup rehearsal passed.
  Linux skipped Windows PowerShell 5 rejection and safe wrapper error checks.
  No lint script. The separate Next.js Chromium suite was not run.
- The initial server run had failures in gateway, proxy, database, bootstrap,
  catalogue and poker-recovery around a disposable replica crash. All six
  passed after restart. The rerun passed 281/282 with an onlyOneOwnerCommits
  timeout. The isolated authority rerun passed 8/8.
- `pnpm check` stopped in `test:restore-accounts` on Docker Corepack fetch.
  The Cloud proxy helper reached a Playwright CDN 403. A disposable Debian
  Chromium fallback passed 7/9. The age pipeline failed ISOLATION_FAILED
  and network-none containment reported SOURCE_CONFIG. No isolation checks
  were disabled. Next run `pnpm check` on a clean isolated runner with
  Docker build access and review PR CI before manual merge.

### G5 Godot live poker — 2026-12-14

Branch `codex/g5-live-poker` connects the [Godot Web table](prototype/web/README.md#live-poker)
to the existing authoritative session and game contracts. Hosts can start a
session and request its end. Players see their projected hand, legal actions,
timer, public results and subsequent deals. Reconnects synchronize the active
session. Two local Chromium accounts played through showdown and reached
hand two against NestJS and a disposable replica set. No deployment or
backend change. Standalone play stays scripted. Hosted playtesting, bot
management and the collection UI remain separate work.

### G4 Godot private rooms and reconnect — 2026-12-14

Branch `codex/g4-room-transport` adds an opt-in [same-origin room client](prototype/web/README.md#private-rooms)
to the Godot Web export. It uses existing membership, invitation, seat,
controller and leave contracts. The local Chromium tests use Socket.IO
with a fixture server and cover desktop and portrait reconnects, duplicate
command protection and stale snapshots. The standalone demo stays offline.
No backend changes or deployment. Live poker actions and real-host testing
remain follow-up work.

### G3 Godot login and animated lobby — 2026-12-13

Branch `codex/g3-godot-lobby` adds a [Godot sign-in and lobby](prototype/godot/README.md)
using the G2 fields, buttons, portraits and cards. The default standalone
build uses a sample identity and simulated rooms. The optional same-origin
session client was tested with Playwright fixtures. Desktop and portrait
Godot and local Chromium flows passed. No live deployment, account changes
or backend changes. Real room transport and reconnect remain G4 work.

### G2 reusable Godot UI — 2026-12-13

Branch `codex/g2-godot-ui` extracts the Looking Glass Club palette and eight
[reusable scenes](prototype/godot/README.md#reusable-ui). The scripted table
and a local component gallery exercise the shared controls. Godot 4.5.1
desktop and portrait checks and local Wrangler Chromium checks passed.
The hosted Worker remains on G1. Login, lobby and server integration are
outside this phase. The next proposed phase is the Godot login and lobby.

### G1 standalone Godot web validation — 2026-12-13

The selected client direction is standalone Godot with the existing NestJS
backend and MongoDB. The current Next.js app stays in place during validation.
Branch `codex/g1-godot-web` includes the prototype from PR #39 and adds a
[separate Cloudflare preview](prototype/web/README.md). Godot 4.5.1 Web export,
local Wrangler, Chromium desktop and emulated touch, release file integrity
and Wrangler dry run passed. The 38,034,280-byte engine fits as a 9,331,566-byte
gzip asset. The [live preview](https://looking-glass-g1-preview.nearyou1474.workers.dev/)
on PR #40 passed file integrity checks and Chromium raise/replay tests on desktop
and emulated mobile. WebKit with iPhone 13 emulation rendered Call and Replay
but logged WebGL framebuffer errors. Physical device testing remains pending.
No backend connection, database change or production cutover.

### Godot visual experiment — 2026-12-13

Branch `codex/godot-table` adds a standalone [six-seat table](prototype/godot/README.md)
using the approved Looking Glass Club direction. Godot 4.5.1 desktop and
portrait window captures and scripted action tests passed on PR #39. Browser and device testing remain pending.
No change to the accepted web stack, live game or M5 deployment status.

### Hosted M5 preflight in progress — 2026-10-23

- User requested executing the post-merge release plan. Task 1 read-only preflight
  is in progress on `codex/m5-hosted-preflight`, from clean/fresh `origin/dev`
  `a181a076`. PR #37 is merged; older draft/pending entries are historical.
- Merged-dev CI 39615760009/job/119276224168 was inspected successful, including
  aggregate checks, backup/restore, Worker and Chromium. PR37 final CI 39615094415
  is listed successful. No local application suite or CI rerun.
- After human provider sign-ins, observed Render live `a181a076`, deploy
  `dep-dbccv50473hc73ab35og`; sessions true/economy false, auto-deploy after CI,
  Blueprint Auto Sync Yes. Worker `e4cfba62` at 100% retains `0d4ae28a`, builds
  disabled. Runtime sources match across these revisions; no deployment needed
  merely for documentation. Provider usage is within observed included amounts.
- Brevo 300/300 daily emails remain; configured sender matches the verified
  sender privately. Freemail/DKIM/DMARC warning remains; delivery is unproven.
  Atlas FREE active, 143.78/512 MB; temporary provisioning user/rule absent,
  current IP not allowlisted. No access renewed or provider controls changed.
- Projected source baseline at 21:39:47 Bangkok: A/B verified, wallets 0/revision 0,
  no current-day earnings (20 allowance each), no receipts/ownership/progression
  or active/non-left memberships. Schema 1–7, expected celestial-v1/hash; one live
  authority epoch 38. No exact-name Verification Probe C exists. No raw private
  identity/session/card data retained. No global economy audit claimed.
- First two smoke attempts failed: shell 200, readiness not JSON during cold
  startup. Subsequent direct health/readiness JSON checks and final normal smoke
  passed. R1 idle interval/90-second recovery was not certified; no code fix made.
- Current evidence, R2/R3 blocked method decisions and proposed 90-minute A1
  packet are in `docs/releases/2026-10-19-m5-completion.md`. Read-only inspection
  is authorized; mail/account/provider mutation windows remain unapproved.
  No mail, signup/reset, gameplay/pull, deliberate restart, backup or deployment ran.
- Save point: evidence committed/pushed as `04379405`; draft PR #38 targets dev:
  https://github.com/24-HUB/poker-game/pull/38. Current changes only add this
  handoff. All 56 local file links, mirrored checkpoints, conflict scan and
  whitespace passed; fresh review found no Important/Critical issue. PR38 CI is
  pending; inspect its final head separately. User merges manually.
- Exact next step: confirm A/B inbox ownership, C disposition/owned alias entered
  privately and approve the concrete account/mail packet (12 sends maximum,
  4 each A/B/C, human passwords/codes). Recheck candidate/flags/quota/baseline at
  entry, record actual operator/window, then begin A1. R2/R3 prevent M5 closure.
- Usage observed 2026-10-23 21:42:38 Bangkok: five-hour 56%, weekly 93% remaining;
  resets 2026-10-24 00:15:04 and 2026-10-30 19:15:04 Bangkok.

### PR #35 merged; remaining-work forward plan — 2026-10-21

- User requested checking PR #35 first, then creating the remaining implementation
  plan. Fresh Git and GitHub show #35 merged as `a76e51da` at 20:50 Bangkok.
  Final PR CI 39611351308 and merged-dev CI 39611611127 completed/success;
  the final PR verify job includes aggregate checks, backup, Worker and Chromium.
  No formal #35 reviews displayed; prior #36 fixes remain in merged history.
- Planning branch `codex/post-merge-release-plan`, from clean freshly fetched
  `origin/dev` `a76e51da`; plan commit `2253030c` is saved/pushed. Draft PR #37
  targets `dev`: https://github.com/24-HUB/poker-game/pull/37. User merges manually.
- New plan: `docs/superpowers/plans/2026-10-21-post-merge-release.md`.
  Nine tasks cover fresh preflight/method feasibility, accounts, poker/rewards,
  collection, faults, real restore, six humans, conditional fixes and later M6/M7.
  Existing response-loss/restore tools stay completed. Updated current pointers
  and execution record; historical entries below retain their original dates.
- Hosted gates remain open. R2 controlled overlap/lost-ack and R3 runtime DB loss
  need a safe approved method. Provider/account/mail read-only preflight still needs
  its missing named approval; no provider/source/mail/game/deployment/backup ran.
- Verification passed: full documentation diff, 57 local links, checkpoint mirror,
  nine tasks/eleven gates, marker scan and whitespace. No local application suite
  rerun; CI observations above are remote results. PR #37 CI is pending; recheck
  its final head after this evidence-only follow-up. Final fetch contains latest
  `origin/dev` `a76e51da` (0 behind).
- Exact next step: review the new plan, then Task 1's named read-only
  Render/Cloudflare/Atlas/Brevo preflight approval and current inventory.
  Resume with status/current branch, usage, fresh fetch and this save point;
  do not repeat A/B provisioning or silently renew an expired live window.
- Usage observed 2026-10-21 21:10 Bangkok: five-hour 83%, weekly 87% remaining;
  reset times 2026-10-22 00:26:22 and 2026-10-27 15:04:19 Bangkok.

### Consolidated onto PR #35 — 2026-10-21

- User requested one PR and approved moving the implementation/review fixes from
  PR #36 onto the existing PR #35, then closing #36 as superseded. Neither PR
  is merged. Continue on `codex/remaining-m5-plan`, targeting `dev`:
  https://github.com/24-HUB/poker-game/pull/35.
- Combined the original planning history at `19f1bfd5` with all implementation
  and review-fix commits through `8d0fd7b6` using a history-preserving branch
  merge. Documentation conflicts preserve both dated handoffs and updated plans;
  executable files are unchanged from the verified implementation branch.
- Rechecked final implementation CI 39264756336 and fix CI 39263455539: both
  completed/success. Prior local evidence: 551 tests, typechecks/builds, backup
  1/1, operator 7/7, restore/cleanup 9/9 and affected Chromium 1/1. No code was
  changed or tests rerun during this PR consolidation; new-head CI is pending.
- Consolidation checks: executable-tree identity, documentation links, mirrored
  checkpoints, conflict-marker scan and whitespace. Latest fetched `origin/dev`
  remains `4f1e0e9b` and is contained. Hosted M5 gates remain open; no provider,
  source-data, deployment or billing action ran.
- Next: inspect PR #35 final-head CI, review the combined diff and merge manually
  when satisfied. PR #36 is superseded; preserve its branch and review history.
- Usage observed at session start 2026-10-21 Bangkok: five-hour 94%, weekly 89%
  remaining. Reset times: 2026-10-22 00:26:22 and 2026-10-27 15:04:19 Bangkok.

### PR #36 review follow-up — 2026-10-19

- User requested fixes for comment 6268654341 on the existing PR #36 targeting
  `dev`: https://github.com/24-HUB/poker-game/pull/36#issuecomment-6268654341.
  Continue branch `codex/m5-operator-tools`; executable fix commit `89976560`.
- P1: shared launcher disables Playwright automatic SIGINT/SIGTERM/SIGHUP closure.
  Real Chromium regressions emit each signal, reload the same pending receipt,
  assert one forwarded purchase/debit and retain the context until human closure.
  The default-handler regression failed before the fix, then passed.
- P2: attempt both restore-container removals, verify exact names absent and fail
  closed on retained workloads or unavailable verification. Sanitized
  `CLEANUP_INCOMPLETE` recovery instructions propagate through the PowerShell
  wrapper; successful account verification cannot certify failed teardown.
  Real age restore fault injection confirmed both containers remained, the call
  rejected and recovery cleanup removed them. Failure regressions ran red/green.
- Verification at 89976560: pinned frozen install and `pnpm check` passed all
  551 tests, typechecks and configured production builds; includes operator 7/7
  and restore/cleanup 9/9. Generated encrypted backup rehearsal passed 1/1.
  PowerShell parser and whitespace checks passed. Affected collection Chromium
  flow passed 1/1 (52.8 seconds).
- Fresh origin fetch confirms `origin/dev` 4f1e0e9b is contained (0 behind).
  Code is pushed to PR36; this evidence follow-up contains only task-owned docs.
  CI 39263455539 is running; prior b7249420 CI completed successfully.
- Remaining hosted M5 gates and provider-access blockers below are unchanged.
  No provider/source operation ran for this review. PR is open, user-marked ready;
  user merges manually. Next: inspect final-head CI; the review fixes and evidence
  are saved on this branch. Resume with status/usage/fetch before further work.
- Usage observed 2026-10-19 20:54 Bangkok: five-hour 32%, weekly 59% remaining;
  resets 2026-10-20 00:49:36 and 2026-10-25 07:52:38 Bangkok.

### Remaining M5 local operator tooling — 2026-10-19

- User requested implementation of PR #35. Branch `codex/m5-operator-tools`,
  draft PR #36 targeting dev: https://github.com/24-HUB/poker-game/pull/36.
  Verified tooling commit `9f224b6e`; clean/fresh task base `4f1e0e9b`.
  Final fetch confirms origin/dev is still 4f1e0e9b and is contained (0 behind).
  PR #35 is still open/unmerged; its approved reference spec/plan are included.
- Task 2 local tooling complete: pinned human-run headed response-loss CLI,
  identity/confirmation guards, one no-retry/no-redirect forward, validated 201,
  same-page normal GET recovery and exact five-ticket debit. Route abort completes
  before unroute. Terminal EOF/graceful interrupt retains unresolved browser state
  until human closure; a forced OS/browser crash requires the approved source
  receipt audit before another purchase. No credential/state recordings.
- Task 7 local tooling complete: reviewed clean-source prebuilt image, authenticated
  network-none tmpfs MongoDB/shared app/browser namespace, actual containment/TCP
  probes before decryption and after browser execution, streamed age restore with
  both exits checked, namespace mapping, full manifest comparison before app writes,
  A/B normal UI login, committed receipt replay, unchanged durable economy/progression.
  Restore-only navigator online hint enables loopback UI; physical egress stays denied.
  Only generated fixtures were used; no retained real archive/source operation.
- Verification on executable 9f224b6e: frozen install; pnpm check 544 tests,
  all typechecks and configured production builds; operator 5/5 and restore 4/4
  included. Backup rehearsal 1/1 and PowerShell/JavaScript syntax passed.
  Full Chromium suite passed 35/35 (4.2 minutes); final operator identity/
  confirmation/lifecycle guards passed 5/5. Linux tooling CI 39259100767 completed/success, including pnpm check,
  backup, Worker bundle and full Chromium. Later evidence/test heads need their
  own CI result; the final follow-up adds documentation and a guard assertion.
- Independent review found two Important issues: both addressed with real age
  pipeline coverage and retained unresolved browser lifecycle. The close-on-exit
  regression was observed RED then GREEN. Separate one-forward race regression
  also failed then passed. No Critical finding. Local Docker/operator trust remains
  part of clean archive/candidate-label provenance; no cryptographic attestation.
- Current packets and exact remaining gates: docs/releases/2026-10-19-m5-completion.md.
  Tasks 3–6/8, real-archive Task 7 and current provider/account/mail preflight remain
  pending named approvals, fresh evidence and human participation. R2 controlled
  overlap/lost-ack and R3 runtime DB-failure methods remain blocked, without waiver.
  No deployment, source restore, email, hosted poker/pull or billing action ran.
- Automatic approval review rejected opening the signed-in Render dashboard,
  treating private provider metadata inspection as outside implementation approval.
  No alternate provider channel attempted. Explicit read-only approval is required
  for named Render/Blueprint, Cloudflare Worker, Atlas project/cluster and Brevo
  sender/quota preflight. No retained A/B/provider tabs in available inventory;
  actual session/progression/access-expiry freshness remains unverified.
- Known provisioning path-with-spaces minor: owner future Codex defect task;
  reproduce in a disposable spaced checkout before a narrow separate-PR fix.
- Exact next step: review PR36/final-head CI and obtain explicit read-only
  Render/Cloudflare/Atlas/Brevo preflight approval. Resume with status/usage/fetch,
  inspect the pinned inventory and prepare current named live-stage packets;
  no expired window/credential is renewed. User merges manually.
  Final evidence/test follow-up contains only task-owned files; 21 local links,
  mirrored checkpoints and whitespace checks passed; no upstream integration.
- Usage observed 2026-10-19 20:28 Bangkok: five-hour 57%, weekly 63% remaining;
  resets 2026-10-20 00:49:36 and 2026-10-25 07:52:38 Bangkok.

### Remaining M5 specification and implementation plan — 2026-10-19

- User requested specifications and an implementation plan for all remaining M5
  work. Planning only: both artifacts are draft for review; no new live action,
  account, operator tool, dependency or product behavior was implemented.
- Branch `codex/remaining-m5-plan`, from clean/fresh `origin/dev` `4f1e0e9b`.
  PR #35 targets dev: https://github.com/24-HUB/poker-game/pull/35. Last completed
  planning commit `74aa6257`; base `4f1e0e9b`. PR #34 is merged, and its
  merged-candidate CI run 39135639483 was rechecked completed/success.
- New spec: `docs/superpowers/specs/2026-10-19-m5-completion-design.md`.
  New plan: `docs/superpowers/plans/2026-10-19-m5-completion.md`.
  Nine tasks cover current preflight, response-loss tooling, accounts/mail,
  gameplay/rewards, collection, interruption/faults, isolated restore tooling,
  six-person acceptance/safe exit and conditional reproduced-defect fixes.
- Preserved October 18 A/B setup/source-baseline evidence with its date; do not
  recreate/reset accounts or treat old balances, sessions, quota or access as fresh.
  Temporary source provisioning access has exceeded its scheduled six-hour life;
  recheck actual expiry without automatically renewing it or deleting game users.
- Explicit proposals for review: dedicated unverified C for normal verification;
  revised 12-send distribution (3 planned + 1 delivery reserve each A/B/C);
  operator-owned hosted response-loss runner; isolated network-none restored-app
  runner; stage-specific packets. None grants execution permission. Unsupported
  DB-fault/controlled-overlap methods stay blocked; no implicit waiver/paid upgrade.
- Primary documentation checked: Render free/deploy constraints, Playwright route
  delivery behavior and Atlas optional billed Free backup subscription. Corrected
  current operations wording while retaining the selected $0 encrypted manual
  procedure and dated maintenance history. Updated checklist/older plan pointers.
- Task-owned changes: planning/reference/checkpoint documents only. Validation
  passed: 68 local links, all 11 gates/9 tasks, placeholder/fence/whitespace scan,
  mirrored checkpoint comparison and source/reference/full-diff review.
  No app tests run or required for these documentation-only changes.
- Exact next step: user reviews the written spec and plan in PR #35, including
  the explicit proposed additions, before code execution;
  retain sequential inline execution. After approval start plan Task 1 with fresh
  status/usage/fetch and a current execution packet; no live window is renewed.
- Usage observed 2026-10-19 about 19:41 Bangkok: five-hour 60%, weekly 70%
  remaining; resets 2026-10-19 19:49:17 and 2026-10-25 07:52:38 Bangkok.
  User merges manually.

### Friends playtest readiness specification — 2026-10-18

- Spec/plan, Package A and the exact temporary-access package approved. User
  requested NEW A/B accounts using two + aliases, then direct database creation
  without verification email. Supersedes existing-account/registration handoffs.
- Branch `codex/friends-playtest-spec`, draft PR #34 targeting `dev`; last completed
  helper commit `b5f4e87a`. Fresh `origin/dev` `fe654481` included (0 behind).
  Current follow-up adds safe wrapper diagnostics and single-Node resolution;
  no app deployment or agent source database operation.
- Applied custom role `playtestAccountProvisioner20261018`: find+insert only on
  `poker_playtest.user` and `.account`; no wildcard/inherited roles. Applied one
  six-hour current-IP rule, comment `friends-playtest-provisioning-20261018`.
  Corrected the shortcut's initial nonexpiring rule by replacing only that new
  entry; existing three rules untouched. IP expiry around 2026-10-19 02:31 Bangkok.
- Operator created `poker_provisioner_20261018` privately. User row verifies SCRAM,
  exact custom role, one cluster (Cluster0 selected in setup), six-hour countdown.
  No password/URI loaded by agent. Operator attempt stopped at ArgumentList
  before Node launched or a database write. A later generic helper failure has
  unknown apply mode. The initial “already create” report was then clarified
  as dry-run planned after B login mismatch.
  Following the explicit -Apply handoff, operator now confirms status created.
  No auth reset/fix or duplicate apply. Agent independently verified normal
  A/B login, reload persistence and UI baselines at 21:08–21:10 Bangkok.
- Reviewed helper `scripts/operations/` uses masked PowerShell 7 prompts,
  stdin-only secrets, default dry run, exact apply phrase, pinned Atlas host
  `cluster0.lxb4kqs.mongodb.net` / database `poker_playtest`, pinned Better Auth
  hashing and one transaction for two new preverified user/credential pairs.
  Refuses existing aliases; no ticket/cosmetic/session grants or deployed auth
  change. Normal login initializes zero wallets. Personal progression preserved.
- Checks previously passed: frozen install; `pnpm check` 533 tests, typechecks and
  configured builds; final `pnpm test:provision` 2/2 after reproduced RED validator
  fix; Node/PowerShell syntax. Independent review: no Critical, Important fixed.
  Remaining minor: helper test path cannot handle spaces. PowerShell version
  guard corrected after the operator reported the 5.1 null ArgumentList error.
  Linux CI run 39098342866 on `32e12ad5` completed/success, verify steps passed.
  Follow-up verification completed 20:48 Bangkok: frozen install, typecheck,
  full pnpm test (534 passed; provisioning 3/3), production builds, PowerShell 7
  syntax and diff check passed. Disposable local MongoDB only; new-head CI pending.
- Latest local verification 20:57 Bangkok: frozen install and pnpm check passed
  (535 tests, provisioning 4/4, typechecks/builds); PowerShell 7 syntax/diff passed.
  Helper-head CI b5f4e87a run 39133807763 rechecked 21:07 Bangkok: completed/
  success. Subsequent documentation heads are not covered by that result.
- Fresh public smoke: Worker shell HTTP 200/readiness ready. Chrome access recovery
  resolved to Sign in after its Lobby was brought into view; no timed wake gate.
- Hosted setup verified in separate Chrome A / in-app B contexts: Playtest A/B,
  0 tickets, 20 daily allowance, Alice avatar / Club default card back equipped,
  all six nondefault avatars and six card backs Not owned. Reload retained each
  identity, balance and collection. No pulls, equips, game or economy action.
  Local sanitized proofs: player-a-verified-baseline.jpg / player-b-verified-baseline.jpg.
  Both sessions remain signed in and tabs preserved for continuation.
- Read-only source baseline 21:17–21:18 Bangkok through existing Atlas Data Explorer
  (no new access): exactly A/B, verified true by override, one zero/revision-0 wallet
  each, earned 0 for UTC 2026-10-18; ownership/equipment/pull/reward/ledger/progress
  and memberships all zero. Catalogue celestial-v1/hash recorded, migrations 1–7,
  global active participants/memberships 0, one live authority lease/epoch 34.
  No full economy or validator/index certification claim. Sanitized result/query/
  screenshot source-account-baseline files retained outside Git; no IDs/emails/
  credentials/private cards/session/challenge data. Audit tab preserved.
- Exact next step: resume remaining P1/A1 prerequisites in the execution record:
  current sender/quota and provider inventory evidence, then approved email
  recovery/sign-out/switch/revocation checks with operator
  password/code handoff. Preverified accounts do not pass mailbox verification.
  Do not repeat provisioning/reset/adopt accounts. Do not start Package B until
  exact methods/prerequisites and its separate live-action approval are resolved.
  Temporary access must expire as configured; recheck expiry on later resumption.
- New A/B setup and read-only baseline complete; P1/A1 mailbox and later gameplay,
  outage/restore/friends gates remain pending or blocked. Execution record:
  `docs/releases/2026-10-18-friends-playtest.md`; helper instructions:
  `scripts/operations/README.md`. PR stays draft; user merges manually.
- Usage observed 2026-10-18 about 21:20 Bangkok: five-hour 41%, weekly 78%
  remaining; resets 2026-10-19 01:25:56 and 2026-10-25 07:52:38 Bangkok.
  Resume with status/current branch, usage, fresh origin fetch and this entry.

### Hosted release execution — 2026-10-17

**20:25 Bangkok: approved maintenance complete, backend online.** This supersedes
the historical suspended-state notes below. Operator privately submitted the new
matching proxy credential. Worker Secret is encrypted, configuration version
`e4cfba62-ffca-4f1e-9864-eda43f85f3a0`, Ready/100%. Resume alone kept old backend
config (smoke timeout/403); deployment of saved environment on the same candidate
fixed it. A transient post-deploy 503 settled and smoke passed. Final same-SHA deployment
`dep-db9ndnss728c73cb5p40` is Live (40.8 s); admission true/economy false,
Render after-CI deploys, Blueprint sync Yes and Worker builds enabled are restored
and read back. Final public smoke passes shell 200/readiness ready. Reader audit
20:25:49 confirms schema 001–007, six validators/three required indexes, unchanged
durable progression/economy, one live authority and zero active participants.
Recovery copy/evidence retained unchanged; temporary accounts expire naturally.
Same task branch/draft PR #33, prior commit `64917e9a`; no merge. Next: prepare
designated-account/sender/quota and concrete hosted acceptance scope; full email,
game/economy/interruption/restored-auth release gates still need evidence and any
separately required authorization. Usage 20:25:32 Bangkok: five-hour 50%, weekly
46% remaining, resets 2026-10-18 00:49:02 and 2026-10-22 13:13:35 Bangkok.

20:12 Bangkok live save point: approved maintenance is in progress on existing
task branch/draft PR #33, prior commit `ce4d1494`. Both scoped temporary accounts
connect. Render Auto-Deploy Off, Blueprint Auto Sync No, Worker builds disabled;
admission/economy false and named backend suspended (HTTP 503 verified). An initial
masked admission edit did not persist; read-back caught it and corrected restart
`dep-db9n4j3ncjis739v0m60` on `0d4ae28a` passed. Reader found no active participants.
Consistent encrypted hosted backup retained on D:, all 25 collection metadata,
counts and fingerprints unchanged during capture. Isolated authenticated tmpfs/
network-none restore passed identical metadata/fingerprints and economy, 5,453 ms.
Initial index-list ordering mismatch was Windows/Linux locale sorting; code-point
normalization fixed the private verifier without changing compound-key order.
`pnpm db:migrate` twice exited 0. Read-back confirms 001–007, six exact validators,
three required indexes and unchanged durable progression/economy. Full paths/hash
and encrypted manifests are recorded in the release record/checkpoint.
**Service remains suspended.** Human must run private proxy-generation helper,
paste matching new value into prepared Render (Save only) and Worker Secret
(Deploy), then reply “both saved”. Old-secret reveal was rejected by automatic
approval review as unnecessary; no bypass. After entry, record Worker version,
resume same SHA closed, verify health/public smoke/progression, restore admission
true/economy false and original auto-updates. Full hosted acceptance remains open.
Usage before migrations: five-hour 74%, weekly 50% remaining, reset times below.

19:54–19:58 Bangkok: Atlas confirms operator-created six-hour scoped reader.
Prepared the matching Cluster0-only temporary migrator form with `readWrite` and
`dbAdmin` on `poker_playtest`; human password/submission pending. A syntax-checked
private-profile PowerShell helper collects both passwords with secure prompts and
Windows user encryption outside Git; no credentials collected yet. Next: operator
creates migrator and runs the helper, then verify permissions/connectivity before
downtime. Candidate CI recheck remains successful on `0d4ae28a`; fresh fetch passed.
Usage: five-hour 93%, weekly 53% remaining, reset times unchanged below. No data
changes, suspension, backup or migrations performed in this follow-up.

Resumed 19:49 Bangkok: operator explicitly approved the concrete attended
maintenance package (“yes run it now”). Clean existing branch, successful fetch;
`origin/dev` remains included at `0d4ae28a`, task HEAD `c5c2c399`. Prepared the
unsubmitted six-hour Cluster0-only reader form (`read@poker_playtest`) for human
password entry/submission. No live mutation or downtime yet. Next: complete that
credential handoff, prepare the migrator, freshly recheck providers/CI, then run
the approved shutdown, encrypted backup, isolated restore and migration gates.
Usage at 19:51:18 Bangkok: five-hour 97%, weekly 54% remaining; resets
2026-10-18 00:49:02 and 2026-10-22 13:13:35 Bangkok. No usage blocker.

Maintenance preparation **13:26–13:39 Bangkok**: operator reports the masked
handwritten-key sample recovery succeeded. A new synthetic MongoDB→age→retained
D:→age→restore test passed with records/indexes/validators matched and no plaintext
disk archive; container networking was disabled, data held in tmpfs. Full active
Worker ID `483fb438-be71-4020-81ea-497013ebf36f` captured; backend remains candidate
`0d4ae28a`. The existing [release record](docs/releases/2026-10-17-private-release.md)
now contains a concrete maintenance package with exact targets, scoped temporary
roles, writer/consistency gates, encrypted dump/isolated audit, migrations 006–007
and replay, human-entered proxy rotation, reopening and failure rules. It awaits
explicit operator approval and a no-active-players window; no live mutation/dump.
Prior saved commit `c0acb8fe`, same draft PR #33/task branch. Usage at 13:26:55
Bangkok: five-hour 99% remaining, weekly 57%; resets recorded in `CHECKPOINT.md`.
Restore-isolation preflight now passes with network-none MongoDB and a companion
Node audit namespace, no published ports/default route, authenticated read-only
verification and write denial. The failed host-port/internal-network arrangement
is excluded. The v2 local audit bundle reuses unchanged code/contracts and 13
installed dependencies; no application or dependency edits. Fixtures cleaned up.
Handoff at 13:39:26 Bangkok: five-hour 83% remaining (reset 18:26:56 today),
weekly 55% (reset 2026-10-22 13:13:35). No usage blocker. Follow-up documentation
self-review, whitespace and 13 relative file links passed.

Follow-up **12:34 Bangkok**: user reports handwritten offline recovery-key copy;
retention attested, actual decryption from that copy still pending. Original key
through stdin successfully decrypts the harmless sample; a masked PowerShell 7
entry command is verified for the operator's paper test. Runtime URI hostname
privately matches Atlas `poker_g/Cluster0`; credentials re-masked, none in Git.
Docker startup subsequently succeeded (engine 28.3.3); isolated containers provide
dump/restore 100.14.0. `pnpm test:backup` passed 1/1 at 12:35 Bangkok, including
dependency/server builds and local metadata/auth/receipt/equipment/economy recovery:
797 ms restore, 7,254 ms procedure, zero fixture progress lost. These are synthetic
results. Encrypted staging is unverified after BitLocker access denial.
No hosted backup/migration/restore occurred. Prior saved
commit `73927b80`, same draft PR #33. Next: masked handwritten-key sample recovery,
then resolve staging/streaming and finish the concrete maintenance package.

Storage follow-up **11:56 Bangkok**: user selected `D:\PokerBackups` and accepted
that D: is the internal SSD containing the repository, with about 104 GiB free.
Private destination/key-directory ACL checks passed. Official age v1.3.2 archive
digest was verified; retained key stays separately in the private Windows profile,
outside Git and archives. A synthetic encrypted sample retrieved from D: decrypted
to identical bytes; wrong-key and tampered-file rejection passed. No plaintext
sample file, database access or hosted backup occurred. Operator offline-key copy
and retrieval, encrypted staging and full-writer shutdown remain gates before
the concrete backup/migration authority package. Same draft PR #33/task branch;
prior saved commit `9795c30f`. Follow-up documentation self-review, whitespace and
13 relative file links passed; no application-suite rerun. Usage observed
2026-10-17 11:56:18 Bangkok: five-hour
60% remaining (reset today 12:40:06), weekly 60% remaining (reset 2026-10-22
13:13:35). No paid service or billing action.

Implementing the hosted-release plan in [PR #32](https://github.com/24-HUB/poker-game/pull/32)
inline on clean new branch `codex/hosted-release-inventory` from fetched `origin/dev`
`0d4ae28a9c404de8d7d9db089543a60e1fe18673`. The plan PR is still open; the execution
record is [the dated inventory](docs/releases/2026-10-17-private-release.md).
Task 1 remains in progress. Exact candidate CI verify job was inspected successful;
both Render and active Worker use that revision (Worker prefix `483fb438`, 100%
traffic). Render sessions are enabled, purchases disabled, CI Auto-Deploy and
Blueprint Auto Sync enabled. Worker also has native Git builds on `dev`.

Runbooks now distinguish those flags from absent production defaults and derive
schema versions from the candidate registry, currently 001–007. Inventory records
the Worker name mismatch and the proxy credential stored as a plaintext Variable;
coordinated rotation to a Secret and matching Render credential is required before
acceptance. Atlas sign-in/metadata inspection is complete: Free `Cluster0` in
project `poker_g`, MongoDB 8.0.34/AWS Singapore contains `poker_playtest` with
25 collections, 44 indexes and stored account/ticket progression. Its actual schema
history has only 001–005, missing required 006–007. Confirm runtime/cluster pairing
privately, retain a backup and obtain scoped migration authority before acceptance.
Full Worker ID, progression value/classification, Brevo verification, independent
offline-key recovery and verified writer shutdown remain pending. Local storage
selection and synthetic test results are recorded in the follow-up above.
Preserve all existing data while classification is unknown. No hosted mutation,
deployment, email, backup or restore occurred. Tasks 2–7 remain dependent on these
decisions and exact live-action authority; release is not complete.

Complete documentation diff self-review, whitespace and 14 relative file links
passed; final fetch confirms latest `origin/dev` is included. Initial inventory
commit `40d9f7a2` is pushed in draft [PR #33](https://github.com/24-HUB/poker-game/pull/33),
base `dev`; Atlas findings saved/pushed in `522e0958`. Final whitespace/link checks
passed again, working tree was clean and latest `origin/dev` is included.
No application tests rerun for documentation.
Next: confirm runtime/cluster pairing privately, then prepare the scoped
backup/shutdown/migration/credential-rotation package and finish inventory gates.
See `CHECKPOINT.md` for branch/publication and resume details. Usage observed
2026-10-17 10:25:38 Bangkok: five-hour 75% remaining (reset 2026-10-17 12:40:06),
weekly 62% remaining (reset 2026-10-22 13:13:35). No billing action.

### Bot-player CI regression follow-up — 2026-10-16

Continued `codex/bot-player-plan` and [PR #31](https://github.com/24-HUB/poker-game/pull/31)
from `0886609e`; application implementation remains complete. Latest CI
`38742584198` passed aggregate checks (all 282 server tests), migrations,
backup/restore and Worker packaging, but exposed two browser timing assumptions.
Reproduced both locally, then scoped wallet assertions across delayed access
recovery and explicitly tested publication-driven guest revocation. Bounded
actions and concurrent cleanup now preserve useful failure diagnostics.

Fresh verification: affected cases **6/6** over three repetitions each; full
`CI=true` Chromium **35/35 passed** in 4.2 minutes; web typecheck and whitespace
checks passed. Only browser tests/documentation changed. Logs are ignored under
`.artifacts/bot-players-2026-10-15/`. Fetch confirms `origin/dev` `17a43ba5` is
included. Publish the follow-up and inspect its CI before marking ready; consult
the PR's live checks for subsequent status. User merges manually; no deployment
or hosted migration. `CHECKPOINT.md` records the precise publication sequence.

Usage observed 2026-10-16 **20:00 Bangkok**: five-hour **83% remaining**, resets
2026-10-17 **00:10:34**; weekly **68% remaining**, resets 2026-10-22 **13:13:35**
Bangkok. No usage blocker or billing action.

### Bot-player verified implementation save point — 2026-10-15

Implementation is complete on `codex/bot-player-plan`, [PR #31](https://github.com/24-HUB/poker-game/pull/31)
targeting `dev`; last code/test commit `004760ea`. Fresh local Chromium **35/35**,
contracts **19/19**, engine **21/21**, frontend **177/177**, economy audit **29/29**,
affected server **56/56**, and production builds passed. Mobile/desktop screenshots
were inspected. Independent review fixes passed; no remaining Important findings.
Local aggregate had one five-second catalogue setup timeout among 282 server
tests; the isolated catalogue rerun passed **2/2**. The
[Linux implementation run](https://github.com/24-HUB/poker-game/actions/runs/38741106896)
passed `pnpm check`, migration idempotency, encrypted backup/restore and Worker
packaging; its final Chromium step was still running at this save point.

No application work remains. Keep PR draft until current required CI succeeds,
then mark ready; user merges manually. This save-point update is documentation
only. No deployment or hosted migration. Resume with status/branch, usage and
fetch, then inspect latest PR CI (including the documentation rerun); preserve
completed work. Prior fetch confirmed latest `origin/dev` `17a43ba5` is included.
Exact logs and resume details are in `CHECKPOINT.md`.

Usage observed **2026-10-15 20:24 Bangkok**: five-hour **5% remaining**, reset
2026-10-16 **00:03:39**; weekly **72% remaining**, reset 2026-10-22 **13:13:35**
Bangkok. Save-point threshold reached; no billing/reset-credit action.

### Bot-player implementation — verification in progress, 2026-10-15

The user approved the plan; implementation on `codex/bot-player-plan` updates
[draft PR #31](https://github.com/24-HUB/poker-game/pull/31), targeting `dev`.
Commits through `0fce9719` implement host-owned bots, frozen practice mode with
no economy effects, restricted casual decisions, fenced clocks/retries,
presence pause/cleanup and practice UI/history. Two review-discovered timer
recovery bugs and a final asynchronous lease-loss race were reproduced and fixed.
Independent focused follow-up found no remaining Important findings.

Passed: frozen install; contracts 19/19; engine 21/21; frontend 177/177;
economy audit 29/29; actual Socket.IO observer/revocation/reconnect; latest
affected server suites 56/56. Solo Chromium acceptance passed, including 1–5
bot roster controls, practice history/no rewards and later human-only rewards;
360px/1440px room/table screenshots were inspected. Mixed browser acceptance,
full Chromium regression and latest CI/Worker packaging remain pending.
Aggregate rerun is in progress after updating a catalogue migration-count
assertion from six to seven (the previous run passed 280 server tests).
See `CHECKPOINT.md` and ignored `.artifacts/bot-players-2026-10-15/` logs for
exact resume details. The generated `next-env.d.ts` dev-path change should be
restored by the production build. No deployment or hosted migration; user merges
manually. Latest fetched `origin/dev` `17a43ba5` is included.

Usage observed 2026-10-15 20:14 Bangkok: five-hour **16% remaining**, reset
2026-10-16 **00:03:39**; weekly **74% remaining**, reset 2026-10-22 **13:13:35**
Bangkok. Complete verification/save before substantial additional work.

### Bot-player implementation plan — 2026-10-15

The user requested implementation of [PR #31](https://github.com/24-HUB/poker-game/pull/31),
approving its written specification. Continue its existing clean branch
`codex/bot-player-plan`; the authenticated PR read confirmed open/draft with base
`dev` and no inline review comments. Prior published head: `bf78510d`.
The [implementation plan](docs/superpowers/plans/2026-10-15-bot-player-implementation.md)
now maps contracts/legacy compatibility, roster/admission, durable practice reward
guards and migration 007, restricted strategy, fenced timers/presence pause,
UI/browser acceptance and final verification to seven sequential tasks.

No application implementation has begun; all execution checkboxes remain open.
The writing-plans workflow requires user plan review before executing Task 1
inline on this same branch/PR. Resume with status/branch, usage and fetch, then
the approved plan; do not repeat completed design work. Only plan/spec/checkpoint
documentation changed. Documentation checks cover source/link accuracy,
specification coverage/self-review, placeholders, whitespace and complete diff;
application tests have not run for this step. Successful fetch confirms the branch
contains latest `origin/dev` `17a43ba5`. Publish to existing draft PR #31, targeting
`dev`; the user merges manually. No deployment or hosted database operation.

Usage observed 2026-10-15 19:34 Bangkok: five-hour **85% remaining**, reset
2026-10-16 **00:03:39**; weekly **85% remaining**, reset 2026-10-22 **13:13:35**
Bangkok. No usage threshold blocker or billing action.

### Bot-player specification — 2026-10-15

New task branch `codex/bot-player-plan` starts from freshly fetched `origin/dev`
`17a43ba5`. The user approved the combined bot design after seven focused choices:
host-added bots for solo/friends; no tickets for an entire bot session; add/remove
only before sessions; one casual difficulty; 1–3 second turns; end when all humans
bust; pause without connected humans and allow two minutes to reconnect.

The [written specification](docs/superpowers/specs/2026-10-15-bot-player-design.md)
also defines proposed engineering defaults: separate bot roster and human account
identity, server-owned practice mode, no bot/practice economy writes, restricted
strategy observations, deterministic legal actions, cancellable clock-driven
turns, presence pause/resume, legacy-data compatibility and a new prepared
migration. It preserves six seats, existing stack/blind values, human host
authority, free-tier admission and normal human-only rewards.

Status: product design approved; written spec awaiting user review; implementation
plan and application code not begun. Specification commit `fbb711f1` is published
in [draft PR #31](https://github.com/24-HUB/poker-game/pull/31), targeting `dev`
and attached to this chat; this publication-record correction follows that commit.
Source-path/placeholder checks, accuracy/self-review, full documentation diff
review and working-tree/staged/full-task whitespace checks passed. Final fetch
confirms the task branch contains latest `origin/dev` `17a43ba5`. Application
tests were not run for documentation only; no deployment or database operation.

Next: the user reviews the written spec, then writing-plans produces the
implementation plan on this same branch/PR after approval. No application
changes are pending. The user merges manually. Resume with usage, Git
status/branch, fetch and this checkpoint.
Usage observed 2026-10-15 19:21 Bangkok: five-hour **90% remaining**, reset
2026-10-16 **00:03:39**; weekly **86% remaining**, reset 2026-10-22 **13:13:35**
Bangkok. Below 10% in either window triggers the repository's save-point decision.

### Automatic server recovery implementation — 2026-10-14

The user requested implementation of [PR #30](https://github.com/24-HUB/poker-game/pull/30).
Implementation commit `e2dd67a5` on `codex/server-recovery-spec` adds one shared
session GET recovery coordinator: 90-second wall-clock deadline, five-second
post-response spacing, 20-second request/body bound and 18-request cap. It pauses
hidden/offline work, rejects stale reads, honors Retry-After, and stops after a
verified account or 401. Shared status and keyboard Retry preserve privacy and
move focus to the recovered account/Sign in. Recovery retains existing room/game
and purchase state without resubmitting pending mutations. The current destination
stays mounted through checks, but new pathnames must pass navigation gating.

Verified frozen install; `pnpm check` (server 236/236, contracts 16/16, engine
21/21, script suites, typechecks/builds); final frontend 174/174 plus frontend
typecheck/production build; fresh full CI-mode Chromium 33/33. One-minute delayed
recovery, lifecycle cancellation, terminal restart, keyboard focus, desktop/mobile
layout, real Socket.IO and isolated replica-set behavior ran. Independent final
review found no remaining Important issues. No lint script exists.

The existing PR targets `dev`; the user merges manually. Final pre-publication
fetch includes latest `origin/dev` `af8aaa02`. Next: publish this checkpoint and
inspect PR #30's latest CI/Worker packaging, then review for manual merge. No
deployment or natural Render sleep/wake drill was performed or authorized.
Detailed evidence/resumption commands are in `CHECKPOINT.md`. Final usage at
approximately 22:36 Bangkok: 53% five-hour and 46% weekly remaining, resetting
2026-10-15 02:40:01 and 2026-10-20 12:12:42 Bangkok respectively.

### Automatic server recovery specification — 2026-10-14

The user requested an implementation specification after live first-open session
checks returned 504 `Backend timeout` at approximately 15.7 seconds, then recovered
to ready/200 and signed-out/401 in under one second. This strongly supports a
Render cold start; instance logs were not inspected. The current 15-second Worker
timeout and manual-only session recovery explain the blocked Sign in presentation.

[Specification](docs/superpowers/specs/2026-10-14-server-recovery-design.md) on
`codex/server-recovery-spec`, based on fetched `origin/dev` `af8aaa02`, proposes
one shared visible-page session GET recovery loop: 90-second wall-clock window,
five-second post-response spacing, no overlapping probes, bounded cancellation,
honest terminal/rate-limit errors and no automatic mutation replay or keep-alive.
Implementation and deployment are pending. The diagnostic 29/29 baseline tests
do not verify this proposed behavior. Specification commit `0ba10c4c` is published
in [draft PR #30](https://github.com/24-HUB/poker-game/pull/30), targeting `dev`.
Documentation self-review, local link validation and working-tree/branch diff
checks passed. Final fetch confirms latest `origin/dev` `af8aaa02` is included.
Next: review the spec before requesting implementation; see `CHECKPOINT.md` for
resumption evidence. The user merges manually. Usage at 2026-10-14 21:48 Bangkok:
96% five-hour and 52% weekly remaining,
resetting 2026-10-15 02:40:00 and 2026-10-20 12:12:41 Bangkok respectively.

### PR #29 CI follow-up — 2026-10-14

Same task/branch `codex/hand-result-ux-spec`, PR #29 targeting `dev`; prior published
head `28f3f7d8` failed Linux browser acceptance (26/28). A stale history disclosure
request reopened history in a new session. The regression reproduced RED and
passes GREEN after scoping requests to account, room and session. Browser result
assertions now select the live table. The subsequent poker start timeout did not
reproduce locally; an unfinished previous session may have triggered the global
active-session limit, but that remains an inference. Public start diagnostics were
added without changing timeouts or server rules.

Verified frozen install, frontend 145/145, typecheck, production build and full
CI-mode Chromium 28/28. Independent review found no Important issues. Next: commit
and push the follow-up to this PR, inspect fresh Linux CI and fetch origin before
handoff; the user merges manually. Usage at 2026-10-14 17:55 Bangkok: 18% five-hour
and 55% weekly remaining, resetting 2026-10-14 21:20:51 and 2026-10-20 12:12:42
Bangkok. See CHECKPOINT.md for the follow-up and historical implementation evidence.

### Hand-result implementation — locally verified, 2026-10-14

The user requested implementation of PR #29's design and updates to the same PR.
Commit `74d87b98` on `codex/hand-result-ux-spec` implements committed public
showdown/fold presentation, deterministic best five/combination/kicker details,
actual final board, public identity, per-pot awards and separate returns. Folded
private cards remain recipient-only; legacy records use an honest detail fallback.
The inline table result and history share presentation, with award/net/final-stack
labels, authorized seat reveals, winner badges and distinct session standings.

The existing five-second progression now has server timestamp/intent contracts.
Receipt-time clock synchronization survives rerender/remount; reconnect, ending,
pause and zero states do not advance locally or promise an unsupported next hand.
Terminal board survives cleanup. Confirmed results remain visible during transition
failure, removed-control focus is recovered and cards have accessible rank/suit roles.
The completed room keeps table layout to prevent mobile navigation covering cards.

Passed: frozen install; `pnpm check` (server 236/236, contracts 16/16, engine 21/21,
script suites, typechecks and builds); final frontend 144/144, frontend typecheck
and production build after review fixes; full Chromium 28/28. Real Socket.IO
privacy/reconnect and isolated MongoDB settlement/history checks passed. Responsive
two-/six-player results were inspected at 1440×900, 900×900, 390×844, 355×767 and
360×480; keyboard, reduced motion, four-colour suits and the 200% zoom-equivalent
viewport passed. Independent re-review found no Critical/Important blockers.

See [the implementation plan](docs/superpowers/plans/2026-10-14-hand-result-implementation.md)
and `CHECKPOINT.md` for the evidence and fixture corrections. This documentation
save point follows `74d87b98`. Implementation/checkpoints are pushed through
`b1b8afd1`; [PR #29](https://github.com/24-HUB/poker-game/pull/29) has an implementation
description and base `dev`. This follow-up records publication. CI was in progress;
next inspect the latest head's Linux CI/Worker packaging, then review and merge
manually after checks pass. Final fetch at 2026-10-14 17:41 Bangkok confirms
`origin/dev` `7927a9c4` is contained. Hosted acceptance, native
screen-reader and physical-phone checks remain playtest gates; no deployment.
Usage at 2026-10-14 17:37:44 Bangkok: five-hour 27%, weekly 56% remaining;
resets 2026-10-14 21:20:51 and 2026-10-20 12:12:42 Bangkok respectively.

### Hand-result UX/UI specification — 2026-10-14

- Requested scope: documentation only, based on the supplied showdown and
  win-by-fold references. See [the proposed specification](docs/superpowers/specs/2026-10-14-hand-result-ux-design.md).
- Branch: `codex/hand-result-ux-spec`, from fetched `origin/dev` `7927a9c4`.
  [Draft PR #29](https://github.com/24-HUB/poker-game/pull/29) targets `dev`;
  specification/correction pushed through `aef8c416`. No application changes.
- Covers persistent results, authorized reveals, best-five explanation, chip
  accounting, session transitions, responsive/accessibility criteria and history.
  Records missing public result/transition data rather than claiming UI-only work.
- Existing five-second server progression is preserved. Review the proposed
  design before requesting implementation planning; no milestone status changes.
- Documentation review and both working-tree/full-task whitespace checks pass
  after correcting one trailing space. Application tests not run (Markdown only).
- Final fetch at 2026-10-14 16:38 Bangkok confirms latest `origin/dev` `7927a9c4`
  is contained. Latest handoff usage: five-hour 74%, weekly 64% remaining.
  Resets: 2026-10-14 21:20:50 / 2026-10-20 12:12:42 Bangkok, respectively.
- Next: review the specification in PR #29 and request revisions or implementation
  planning. The user merges manually; this follow-up records the completed handoff.

### PR #28 CI corrections — Linux verification passed, 2026-10-13

Commit `4d2ec8ab` resolves the mock-account sign-in ambiguity and mobile action
geometry failures. [Fresh Linux CI](https://github.com/24-HUB/poker-game/actions/runs/38407645869)
passed, including full Chromium **27/27**, aggregate checks, backup rehearsal
and Worker build. This save point changes documentation only; its normal CI may
run again. No application work is pending. Next: review PR #28's latest checks;
the owner merges manually. See CHECKPOINT.md for the exact fixes and evidence.

Usage at final CI check: five-hour **5% remaining** (reset 2026-10-13 23:39:47
Bangkok), weekly **69% remaining** (reset 2026-10-20 12:12:41 Bangkok). Below-10%
decision: preserve the verified remote fix, finish this bounded save point and
stop implementation. Recheck usage/Git state and fetch on resumption. No billing
or reset-credit action. The CI-pending entry below is historical.

### PR #28 CI follow-up — local verification complete, fresh CI pending

- Resumed on clean `codex/room-ux-audit` after fetch; previous save point was
  `6309b6db`. [CI run 38405004222](https://github.com/24-HUB/poker-game/actions/runs/38405004222)
  failed on the ambiguous mock-account sign-in selector and mobile action-panel
  geometry (791px bottom in a 767px viewport). Prior Windows 27/27 evidence did
  not establish Linux CI success; the PR was not ready to merge.
- Scoped mock-account sign-in to the header banner. The regression now deliberately
  visits signed-out Collection, where header and inline sign-in controls coexist;
  the original selector reproduced RED and the scoped selector passed GREEN.
- Put the mobile amount slider beside the numeric field, removing a separate
  32px slider row plus its gap. Only the redundant numeric output is hidden;
  cards, numeric input, slider, presets and primary legal actions remain visible.
  Kept viewport assertions unchanged, added fallback-font coverage and explicit
  input/slider/preset visibility checks. The original Linux overflow is CI evidence;
  it did not reproduce with the local Arial fallback before the fix.
- Passed: frozen install; CI-mode release/mock-account browser tests **4/4**;
  fresh `pnpm check` (frontend **131/131**, backend **233/233**, shared suites,
  typechecks and production builds); complete focused diff and whitespace checks.
  This follow-up did not rerun all Chromium tests locally. Fresh full Linux CI
  is required before calling the PR ready to merge.
- Next: push this checkpoint/fix commit to the same PR, inspect its latest CI run,
  and let the owner merge manually only after checks pass. If it fails, retrieve
  its `verify` job logs and fix the specific failure; do not loosen assertions.
  Resume starts with `git status --short --branch`, usage check and
  `git fetch origin --prune`. No deployment, production data or billing action.
- Usage observed 2026-10-13 13:44:50 UTC: five-hour **10% remaining**,
  reset 2026-10-13 16:39:47 UTC /23:39:47 Bangkok; weekly **70% remaining**,
  reset 2026-10-20 05:12:41 UTC /12:12:41 Bangkok. Below 10% triggers a bounded
  completion/save-point decision; this verified correction is being saved before
  further implementation. No reset-credit action.


### UX audit fixes — implemented and pushed, 2026-10-13

- Owner requested implementation of the audit handoff and updates to the same PR.
  Branch `codex/room-ux-audit`; implementation commit `37964d3e` is pushed in
  [PR #28](https://github.com/24-HUB/poker-game/pull/28), base `dev`.
- Implemented layout-owned Socket.IO continuity, readiness gating after reconnect,
  cancellation/account/room fencing, stale-room isolation and synchronization retry.
  Mobile actions/results occupy document flow; waiting-room actions precede seats.
  Join/create forms retain drafts/errors through authentication, contextual signed-out
  destinations offer inline access, and zero-ticket players have earning guidance
  and a safe play route. Alice is the free default avatar; selected equipment is
  read from the server. Cosmetic-pull navigation, invitation expiry, touch targets,
  accessible player-name disclosure and bet/raise draft boundaries are corrected.
- Native session-end confirmation is retained. Real dialog-aware tests verify cancel,
  confirm, ending state, committed settlement/standings and refresh. The original
  audit automation stall is not classified as a proven ordinary-user failure.
- Independent read-only review found four Important issues; all have regression
  coverage and fixes. Draft remount, reconnect readiness, cross-room state and
  expanded-name overlap were reproduced RED-to-GREEN. Full browser testing also
  reproduced/fixed a host-start/guest-sync race against the latest room snapshot.
- Passed with Node 22.16.0/pnpm 10.33.0: frozen install; final `pnpm check`
  (frontend **131/131**, backend **233/233**, contracts **15/15**, engine **18/18**,
  configured script suites, typechecks and production builds); full Chromium
  `pnpm --filter @poker/web test:e2e` **27/27**; diff/whitespace checks and
  Impeccable detector `[]`. Earlier failed fixture selectors and sync/geometry
  regressions were corrected; the final complete runs passed. No lint script exists.
- Browser evidence includes six players, own/opponent turns, invalid amount, privacy,
  real takeover/reconnect, unequal all-ins/side pots, rewards, session end, auth draft
  recovery and full-room errors. Own-turn geometry passed at 355x767, 360x800,
  390x844 and 1440x900; 360x480 controls remained reachable. Expanded-name geometry
  passed without covering cards. Screenshots/logs are ignored local artifacts.
- Deferred minor polish: lobby avatar request failure has no dedicated retry
  presentation; some internal recovery/collection copy retains themed invitation
  language. Physical phone keyboards, comprehensive screen-reader/text-scaling and
  hosted acceptance remain playtest checks. Standard PR CI includes the Worker
  bundle check, which was not rerun locally. No deployment/production operation.
- Final fetch confirms the branch includes `origin/dev` `502d50e8`; no merge/rebase.
  Local browser services and the disposable MongoDB containers were stopped.
  Only task-owned files were committed; generated Next.js drift is excluded.
- Next: review PR #28 and its CI (including the Worker bundle), then the owner
  merges manually. No automatic merge, branch deletion, deployment or billing action.
- Usage observed 2026-10-13 13:24:58 UTC / 2026-10-13 20:24:58 Bangkok:
  five-hour **18% remaining**, reset 2026-10-13 16:39:47 UTC /
  2026-10-13 23:39:47 Bangkok; weekly **71% remaining**,
  reset 2026-10-20 05:12:42 UTC / 2026-10-20 12:12:42 Bangkok.
  Recheck on resumption; below 10% in any applicable window triggers a save-point
  decision. No reset-credit or billing action was taken.


### UX audit implementation brief — PR handoff, 2026-10-13

The user requested the live and local two-player UX audit as a Markdown
implementation handoff. The [brief](docs/superpowers/specs/2026-10-13-ux-audit-implementation.md)
is committed as `d2dfaf7c` on `codex/room-ux-audit`, based on `origin/dev`
`502d50e8`. It records prioritized findings, proposed remedies, acceptance checks,
evidence limits and usage save-point rules. No application fixes are implemented.
Read the latest `CHECKPOINT.md` entry for exact evidence and pending work.

Documentation was checked against source, observed browser evidence, this plan
and the existing poker-room specification; the brief's staged whitespace check
passed. Application tests were not rerun for this documentation-only handoff.
Local two-player observations do not prove full multiplayer acceptance; the
native session-end confirmation stalled automation and remains unverified.

The user explicitly approved remote publication after the initial automatic-review
blocker. The branch is now pushed and [PR #28](https://github.com/24-HUB/poker-game/pull/28)
targets `dev`. The blocker is resolved. Next: review the PR and CI; the owner merges
manually. On implementation resumption, check usage, Git state and fresh origin
before reproducing UX-01 mobile overlap and UX-02 control loss.

Usage observed 2026-10-13 12:01:51 UTC /19:01:51 Bangkok: five-hour **80% remaining**
(reset 16:39:47 UTC /23:39:47 Bangkok); weekly **81% remaining** (reset October 20,
05:12:42 UTC /12:12:42 Bangkok). These readings are historical. If any applicable
window falls below **10%**, assess a bounded completion versus save point and
update both existing checkpoint locations with commit/PR, pending work, actual
checks, blocker and exact next action. No automatic billing/reset-credit action.

### Account email codes — implementation complete, 2026-10-13

Owner directed immediate implementation on `codex/account-email-codes`, overriding
the additional plan-review pause. Commit `67c34997` implements the
[email-code spec](docs/superpowers/specs/2026-10-12-account-email-codes.md) and is
pushed in [PR #27](https://github.com/24-HUB/poker-game/pull/27), base `dev`.
Six-digit ten-minute challenges replace both link flows; durable attempt/rate
controls, atomic recovery, no automatic login, retained-email forms, native fixture
verification and coordinated old-link retirement are implemented.

Pinned frozen install and `pnpm check` passed. Final full backend/frontend suites
passed 233/233 and 121/121, complete Chromium passed 23/23, final typechecks/builds
passed, and the Worker bundle passed in disposable Linux. Independent review's
three Important findings and the trailing-slash public-origin edge case have
RED-to-GREEN regressions. No local blockers remain; GitHub PR CI and owner review
are pending. Final fetch confirms current `origin/dev` `bf472463` is included.
Complete evidence, implementation decisions and usage are in `CHECKPOINT.md`.

Next: owner reviews CI and merges manually. Migration 006 and coordinated rollout
require separate live authorization and follow `docs/deployment.md`; old-link
acceptance must remain disabled during rollback. No deployment/live migration or
actual Brevo/public-route acceptance occurred. The reported production failure
remains unverified. Usage observed at 02:42 UTC (09:42 Bangkok): five-hour 38%
remaining (reset 12:23:57 Bangkok); weekly 27% (reset October 18, 12:12:40 Bangkok).

### Account email codes — implementation plan, 2026-10-13

The owner requested implementation of the written spec, approving its scope and
technical defaults. Clean branch `codex/account-email-codes` starts at freshly
fetched `origin/dev` `bf472463`. The [executable plan](docs/superpowers/plans/2026-10-13-account-email-codes.md)
is written and self-reviewed against the installed provider, native auth mount,
migration ledger, UI, fixtures and configured verification. No application code,
live database, deployment or hosted acceptance changes have occurred.

Plan commit `1f241ea4` is pushed in draft [PR #27](https://github.com/24-HUB/poker-game/pull/27),
base `dev`. Documentation diff/whitespace checks passed; final fetch confirms the
branch contains current `origin/dev`. Application tests and normal PR CI are not
claimed complete.

The writing-plans skill requires owner review and execution-method selection
before product implementation. Next: review the plan, select native (recommended)
or subagent execution, then execute Task 1 on the same branch after fetch and
usage recheck. Evidence and remote-save state are in `CHECKPOINT.md`; the owner
merges manually. Usage observed at 01:48 UTC (08:48 Bangkok): five-hour 94%
remaining (reset 12:23:57 Bangkok), weekly 36% (reset October 18 at 12:12:40 Bangkok).

### Account email codes — specification review, 2026-10-12

The owner reports production is configured but email-verification links leave the
account unverified. The live cause has not been reproduced. The grill-me interview
selected six-digit, 10-minute codes for verification and password reset, newest
code only, password sign-in after success, one reset form, email verification on
successful reset, and old-link retirement. The
[written spec](docs/superpowers/specs/2026-10-12-account-email-codes.md) records those
confirmed choices separately from proposed attempt/rate/storage controls.

Documentation task branch `codex/auth-code-spec` started clean from freshly fetched
`origin/dev` `4c6b39b3`. Application implementation, production diagnosis, real
email acceptance, deployments and live migrations are not part of this save point.
Next: review/approve the spec, then write its executable implementation plan.
Specification commit `786237ec` is pushed in draft
[PR #26](https://github.com/24-HUB/poker-game/pull/26), base `dev`. Document/diff
review and whitespace checks passed. The final fetch confirms the task branch
contains current `origin/dev`; normal PR CI and spec approval remain pending.
Detailed evidence is recorded in `CHECKPOINT.md`.
Usage observed at 14:42 UTC (21:42 Bangkok): five-hour 86% remaining (reset
2026-10-13 01:58:12 Bangkok); weekly 42% (reset 2026-10-18 12:12:40 Bangkok).

### Automatic Render deployment requested — 2026-10-12

The user requested automatic backend updates after asking about manual Render
deployment. Branch `codex/render-auto-deploy` starts clean from freshly fetched
`origin/dev` `0975b321` (PR #24 merged). Change `render.yaml` to
`autoDeployTrigger: checksPass` for `dev`; the existing CI push trigger supplies
the checks. Owner PR merge remains manual. Native Render deployment needs no
GitHub deploy workflow or provider credential in CI. Cloudflare automation is
outside this change. See `docs/deployment.md` for migration/Blueprint-sync pauses
and active-play drain before a release. Operator reports hosted setup progress,
but this task does not claim hosted acceptance or perform provider/live-data work.
Verification and PR handoff are recorded in `CHECKPOINT.md`.
Implementation `a4b8ac7e` is pushed in draft
[PR #25](https://github.com/24-HUB/poker-game/pull/25), base `dev`.
YAML/CI parsing, semantic comparison and diff checks passed; normal PR CI and
hosted activation remain pending. User merges manually.

### Render Free Blueprint validation fix — 2026-10-12

The operator's Render creation screen rejected `services[0].maxShutdownDelaySeconds`
because explicit shutdown-delay configuration is unsupported on Free services.
Clean task branch `codex/render-free-blueprint` starts from freshly fetched
`origin/dev` `1bb1b639`. Remove only that field and retain the Free plan, Singapore,
manual deployments and closed admission/economy controls. Configuration inspection
reproduced the incompatible pair before removal; hosted revalidation remains pending
manual PR merge and operator refresh. See `CHECKPOINT.md` for verification/handoff.
Implementation `78b655ba` is pushed in draft
[PR #24](https://github.com/24-HUB/poker-game/pull/24), base `dev`.
YAML parsing and semantic comparison confirm this is the only service config
change; full diff review and `git diff --check` pass. Application tests not rerun;
normal PR CI and operator-hosted revalidation remain pending.
No provider creation, deployment, secrets or live database operations performed.

### Local test account password login — 2026-10-12 11:31 Bangkok (04:31 UTC)

User decision: prepare local test accounts, then let the user enter email/password
in the normal form; remove shortcut login buttons/endpoints. Branch
`codex/local-test-login` starts clean from fetched `origin/dev` `66b36fcc` after
PR #21 merged. Implementation `d66e6f2d`, draft
[PR #22](https://github.com/24-HUB/poker-game/pull/22), base `dev`. The loopback harness
saves generated credentials to an ignored local file outside public assets, rotates
them on fresh launch and keeps native signup/verification/identity checks. No
credentials in source, logs or HTTP endpoints. Local acceptance 19/19 Chromium with
zero retries; frozen install and aggregate check pass 381 tests/types/builds.
Reviewer found no major issue; the credential spec disables tracing to prevent
password retention. Exact-head Linux CI pending; see `CHECKPOINT.md` for next steps
and usage. Owner signs in and merges manually; no deployment/live data/billing change.

### M5.1a room UI refinement — 2026-10-12 11:02 Bangkok (04:02 UTC)

Following the user's live-preview feedback, continue `codex/m5-predeploy-ux` and
draft [PR #21](https://github.com/24-HUB/poker-game/pull/21), base `dev`, last commit
implementation `a1bc9fa4` following `4ed3f977`; fresh fetch still contains `origin/dev` `623749f0`. The room now has
visible equipped/default portraits, an acting-seat timer ring, larger private cards,
readable chip/dealer/blind markers, optional four-colour suits, dashed board slots,
fixed Fold/Call-or-Check/Raise positions, collapsed off-turn amount controls and
server-clamped pot/all-in presets. Clear Lobby confirmation and gear options replace
ambiguous navigation. Numbered dismissible results never label the next live hand;
the ended-session final result remains visible. Backend authority/privacy/economy
are preserved. Focused tests 29/29; desktop/mobile captures and original geometry
gates pass. Full browser run 18/19 exposed a legacy absence assertion for observer
Check, now correctly expecting disabled state. Final release rerun 2/2 passes,
including 4.5:1 control contrast. Frozen install and aggregate check pass 383 tests,
types/builds; final web follow-up passes 116 tests/build. The final public showdown
comes from the selected committed result when the live hand clears. New-head CI
pending; see `CHECKPOINT.md` for precise evidence and next commands.
No deployment or live data/billing changes. Owner merge remains manual.

### M5.1a final acceptance — 2026-10-12 10:12 Bangkok (03:12 UTC)

`codex/m5-predeploy-ux`, [PR #21](https://github.com/24-HUB/poker-game/pull/21), base `dev`:
implementation/test head `2f73ba30` passed [Linux CI](https://github.com/24-HUB/poker-game/actions/runs/38198327488),
including 374 tests, typechecks/builds, migration idempotency, encrypted backup/isolated
restore, Worker packaging and 19/19 Chromium with zero retries. Docker is healthy;
three unchanged local collection repeats and the diagnostic run pass. The preceding
intermittent collection failure has unproven cause and remains documented; added
strict commit/status diagnostics without changing product code or timeout bounds.
Inspect final documentation-head CI, fetch/check freshness (`origin/dev` `623749f0`
included at last fetch), then leave the PR for manual owner review/merge. See
`CHECKPOINT.md` for evidence, deferred minor, usage and next steps. Hosted/provider
work remains separately authorized; no deployment or live data/billing changes.

### M5.1a collection recovery investigation — 2026-10-12 10:03 Bangkok (03:03 UTC)

Continue `codex/m5-predeploy-ux`, draft [PR #21](https://github.com/24-HUB/poker-game/pull/21),
base `dev`, last commit `d442a329`; fresh fetch still contains `origin/dev` `623749f0`.
Although application `6f358fa1` passed all Linux gates, the Markdown-only rerun on
`d442a329` finished Chromium 18/19: the committed-pull reload did not reveal within
the original five-second assertion. Cause unproven. Three unchanged local repeats
passed 3/3 with zero retries. Test-only diagnostics now validate HTTP 201 and the
strict receipt before reload and report status codes/named recovery states on failure;
no timeout relaxation or speculative product fix. Web typecheck and diagnostic
browser run 1/1 pass; new-head CI pending. See `CHECKPOINT.md` for exact next steps and usage
(five-hour 24%, weekly 65% remaining at investigation start). Keep the PR draft until
new-head checks pass. Owner merge and hosted/provider work remain separate.

### M5.1a verified implementation — 2026-10-12 09:41 Bangkok (02:41 UTC)

Tasks 1–4 are implemented and verified on `codex/m5-predeploy-ux` /
[PR #21](https://github.com/24-HUB/poker-game/pull/21), base `dev`. Application commit
`6f358fa1` passed [Linux CI](https://github.com/24-HUB/poker-game/actions/runs/38196054989):
374 aggregate tests, types/builds, migrations, backup/restore rehearsal, Worker
packaging and 19/19 Chromium with zero retries. Mobile own-turn/waiting geometry,
private cards, timer/controls, long names and 1280×720 visibility retain the original
acceptance bounds. Initial auth loading no longer loses an opened form. See
CHECKPOINT.md for exact evidence, inspected captures and the deferred cached-history
minor. Final fetch succeeded; the branch contains current `origin/dev` `623749f0`.

The user reviews/merges manually. Next milestones remain storage/key selection
and separately authorized hosted playtesting; no live deployment/database/billing
work occurred. A Markdown-only follow-up records the completed application gates.

### M5.1a resumed local verification — 2026-10-12 08:58 Bangkok (01:58 UTC)

Continued `codex/m5-predeploy-ux` / [PR #21](https://github.com/24-HUB/poker-game/pull/21),
base `dev`, preserving `f7619764` and `032f885c`; fresh `origin/dev` is still `623749f0`.
Resolved mobile table/control overlap, desktop action overflow and truncated caller
identification, with real own-turn/observer geometry assertions that run in CI.
Fixed the initial-authentication lobby remount race with a RED→GREEN regression.
Full local Chromium passed 19/19 with zero retries; final aggregate passed 372 tests,
types/builds, followed by native history HTTP guard coverage and server typecheck
(identity 18/18). Production chunks exclude mock controls/helper strings. Local
captures were inspected at all required breakpoints. Restart recovery now passes
at original bounds on fresh services; its earlier historical failure cause remains
unproven and no production restart fix is claimed. See CHECKPOINT.md for details.

Follow-up `2f09c749` passed Linux aggregate, backup and Worker steps but failed the
new mobile viewport assertion (828px versus 800px); 17 browser cases passed and one
was skipped. Corrected redundant turn rows and header width sharing without relaxing the
gate; the next Linux run must verify the correction. Remote Linux CI remains the
final gate before marking the PR ready. Latest local aggregate passed 374 tests,
types/builds; scoped final capture flows and isolated reconnect passed. A Windows
socket-buffer error in one capture was traced and recorded, not treated as a server
failure or masked with a weaker assertion. The user
merges manually; no deployment/live database/billing work occurred. Continue the
same branch and PR if CI reports a failure. Hosted M5/friends gates remain pending.

### M5.1a implementation save point — 2026-10-11 13:32 UTC

Tasks 1–4 are implemented on `codex/m5-predeploy-ux` from freshly fetched
`origin/dev` `623749f0`. Current-room recovery/leave, legal poker controls/metadata,
committed private history, code-only invitations and native loopback mock accounts
have focused passing evidence. Review regressions and the history receipt projection
were corrected. Final poker/history/reconnect Chromium passed 3/3, but full-suite
restart-after-game recovery is unresolved. Visual inspection found mobile panel/card
overlap and 1280×720 controls below the viewport. Keep M5.1a release gates unchecked
and save a draft PR targeting `dev`; the user merges manually. Final `pnpm check`
passed 370 tests, types and production builds; mock UI/helper strings are absent
from production browser chunks. Commit and PR are recorded in CHECKPOINT.md.
No deployment occurred.

Implementation commit `f7619764` is pushed in draft
[PR #21](https://github.com/24-HUB/poker-game/pull/21), base `dev`. Continue this
branch/PR for the remaining acceptance work; do not create another implementation.

Read CHECKPOINT.md for exact evidence, local captures and resume commands. Next:
fix responsive layout with real viewport assertions, diagnose the isolated
active-room + backend-restart sequence, then run full CI-mode Chromium, aggregate
checks and Linux Worker CI. Usage at 13:32 UTC: five-hour 9%, weekly 81% remaining;
reset 2026-10-11 15:49:58 UTC and 2026-10-18 05:12:40 UTC respectively.

### Detailed poker-room UX/UI specification added — 2026-10-11 12:13 UTC

Resumed clean `codex/predeploy-ux-plan` on draft
[PR #20](https://github.com/24-HUB/poker-game/pull/20), base `dev`; previous handoff
commit `0b0ac710` is preserved. Fetch succeeded before this follow-up.
Saved the user's full UX/UI specification and expanded M5.1a Task 2 to cover page
order, stable seats/cards/bets/markers, synchronized legal input/slider/presets,
submission feedback, responsive safe areas, history and accessible timer behavior.
Live metadata/history gaps have explicit server-read/projection tasks; no poker rules
or production authentication changes are planned. Task 1 now reconciles collapsed
destinations and Back to lobby through deliberate leave with consequence-only confirmation.
No application code changed; all new implementation gates remain unchecked.
Specification/plan commit `76020ee7` is pushed to PR #20; final fetch succeeded
and the branch contains current `origin/dev` `fc6cb0dc`.
Next: review this planning follow-up in PR #20 and merge manually, then implement
M5.1a Task 1 on its task branch when requested. See CHECKPOINT.md for validation.
Usage observed 12:13 UTC: five-hour 65%, weekly 90% remaining; reset times unchanged.
Handoff observation 12:17 UTC: five-hour 61%, weekly 89% remaining.

### Pre-deployment UX implementation-plan update — 2026-10-11 12:03 UTC

Branch `codex/predeploy-ux-plan` starts from freshly fetched `origin/dev` `fc6cb0dc`.
The user authorized restoring only Next-generated `apps/web/next-env.d.ts` changes
before the clean branch start. No application code was changed in this task.
Added M5.1a in the existing implementation plan, with task interfaces, files, regression
cases and verification commands for active-room recovery/navigation lock, playing-room
layout/control clarity, code-only invites and two ready local test accounts. The
last task also fixes the reproduced sign-in 403 error-classification problem and
records the verified Windows pinned-pnpm launch approach.

Release checklist now treats these new items as blockers before the next hosted
candidate and production; earlier gameplay checks do not verify them. All new
implementation boxes remain unchecked. Provider accounts/storage/key selection
and separately authorized hosted/production work still remain pending. Next step:
review/merge the planning PR manually, then start Task 1 of M5.1a on a fresh task
branch after status/usage/checkpoint/fetch checks. Planning commit `0f7f807c` is pushed
in draft [PR #20](https://github.com/24-HUB/poker-game/pull/20), targeting `dev`;
final fetch succeeded and the branch contains current `origin/dev` `fc6cb0dc`.
See CHECKPOINT.md for validation and the exact next step.
Usage observed 12:03 UTC: five-hour 76% remaining, weekly 91%; handoff observation
12:08 UTC: five-hour 70%, weekly 90%. No reset credit used.

### M5.1 multiplayer gameplay acceptance — 2026-10-10 07:17 UTC

Resumed `codex/m5-gameplay-acceptance` from fetched `origin/dev` `5decc3eb`,
preserving its unfinished six-player browser test. Local scope adds six-player
unequal all-ins/chip conservation/private-card/result-reload acceptance and
heads-up disconnect/reconnect/takeover. Fixed missing post-persistence disconnect
publication and settled-pot projections (including uncalled returns); live pots
show their total, settled pots have main/side labels. Felt text contrast improved
from 4.11:1 to 5.04:1; desktop/mobile captures and keyboard/touch/reduced-motion
checks were inspected. No deployment or live database operation occurred.

Implementation `d4c2373c` is pushed in draft [PR #18](https://github.com/24-HUB/poker-game/pull/18),
base `dev`. Frozen install and `pnpm check` passed 327 tests, typechecks and production
builds; focused browser 2/2, three repeat rounds 6/6 and final full Chromium 16/16
passed without retries. Final production route generation, web typecheck and diff
checks passed. An intermediate full run failed the six-player actor wait;
atomic locator reads remove a selector race, with sanitized diagnostics retained,
but its original exact cause remains unproven. Review's uncalled-return finding
was fixed and regression-tested; no remaining actionable review findings.

Only this documentation follow-up remains to commit/push. Latest fetch contains current dev. See
[CHECKPOINT.md](CHECKPOINT.md) for commands, failures and exact resume steps.
Usage readings are unavailable in this session. After local completion, inspect
final-head PR #18 Linux/Worker CI, then resolve external backup destination/key access
before requesting concrete hosted authorization; the user merges manually.

### M5.1 admission and maintenance controls — 2026-10-08 13:53 UTC

Branch `codex/m5-maintenance-controls`, draft [PR #17](https://github.com/24-HUB/poker-game/pull/17),
base `dev`. Implementation `c4462714` is committed/pushed from freshly fetched
`origin/dev` `08e67c82` (M5.2 PR #16 merged). This documentation follow-up records
the handoff; the user merges manually. A fresh fetch still contains latest dev;
merged dev CI passed. Inspect the final PR head separately.

This bounded M5.1 slice implements validated server-only startup gates, production
defaults closed, one global ACTIVE-session admission inside the existing shared
authority fence, blocked new purchases/equipment changes without durable effects,
and retained committed identities/receipt replay and admitted settlement/rewards.
Flags require restart and do not freeze auth, wallet-read initialization, leases
or admitted work. Operations docs require full writer shutdown for backups.
No deployment, live database operation, email or dependency change occurred.

Frozen install and `pnpm check` passed 324 tests (191 server, 68 web, 15 contracts,
18 engine, 29 economy, three scripts), all typechecks and production builds.
Final Chromium passed 14/14 without retries; focused restart 6/6; final route
type generation, web typecheck and diff whitespace passed. Independent review
found no actionable issue. Initial browser failure exposed collection-test
capacity leakage, corrected with real session completion. A later transient
restart assertion failure did not reproduce; its cause is unestablished and
sanitized diagnostics remain. CHECKPOINT.md records RED/GREEN, failures and rulings.

Next: commit/push this docs follow-up, fetch, inspect final-head PR #17 Linux/
Worker/browser checks. Keep draft while evidence is pending. Then continue
remaining M5.1 expanded gameplay/visual gates; external encrypted destination/
budget/key access and separately authorized hosted M5.3 remain pending. On
resume use usage/status/branch/fetch checks; do not repeat completed recovery work.
Usage at 13:53 UTC: five-hour 58% remaining (reset 2026-10-08 18:05:52 UTC),
weekly 62% remaining (reset 2026-10-14 03:43:34 UTC). No reset credit used.

### M5.2 local recovery tooling — 2026-10-07 12:45 UTC

Branch `codex/m5-backup-rehearsal`, draft [PR #16](https://github.com/24-HUB/poker-game/pull/16),
base `dev`. Implementation `9ec83a8e` is pushed; this documentation follow-up records
the handoff. Created clean from freshly fetched `origin/dev` `4d9fb000` (M5.1 PR #15
merged). The user merges manually. Final freshness fetch confirmed that same dev
revision is contained in the task branch; no upstream integration performed.

Local M5.2 audit/runbooks/rehearsal are implemented: read-only consistent snapshot,
explicit operator target mode, counts-only output, reciprocal wallet/receipt/hand
checks, catalogue/ownership/progress/equipment checks, isolated encrypted dump/restore
with independent scoped credentials and all source writers closed/revoked. Full
metadata/counts, restored real sign-in, stable identity, receipt replay without charge,
ownership and equipment passed. Repeatable audit runs in the aggregate; the independent
restore drill also runs in CI. No live data, deployment or email action occurred.

Final local checks passed: frozen pnpm 10.33.0 install; `pnpm check` with 174 server,
68 web, 15 contract, 18 engine, 29 economy and three existing script tests, typechecks
and production builds; two `pnpm test:backup` drills; JS syntax and diff whitespace.
Final restore: 12:37:48 UTC, Database Tools 100.14.0, 862 ms archive restoration,
14,341 ms measured procedure, zero fixture loss. Checksum/timings and scale limits
are in `docs/operations.md`; all generated containers and temporary archives were
removed. Review's default-equipment-without-wallet defect was reproduced RED, fixed,
and aggregate rerun green. SSR eligible-pool audit coverage is a documented deferred
minor. Initial receipt `_id`, fractional aggregate, container ownership and scoped
migration permission failures were corrected; runtime roles were not widened.

Approved operator/cadence/retention/recovery targets are recorded in section 15.
Storage destination/budget/key access remain pending. Hosted Atlas permissions,
writer shutdown/outbound isolation, authority recovery, compatible rollback artifacts,
operator response and recovery loss/time remain unverified. M5.1 remaining controls
and expanded visual gates are unchecked. These local results do not verify the
complete M5 release or authorize M5.3. [Implementation-head CI](https://github.com/24-HUB/poker-game/actions/runs/37623352933/job/112798842571)
was running at 12:45 UTC; inspect the docs follow-up's final PR head before review.

Exact next step: inspect final PR #16 checks; obtain encrypted destination/budget
and retained-key access details from the operator; finish remaining M5.1 gates before
preparing any separately authorized hosted actions. Commit/push this documentation
follow-up on the same branch/PR; no other task-owned changes are pending here.
Usage at 12:45 UTC: five-hour 30% remaining, reset 2026-10-07 14:30:43 UTC; weekly
86% remaining, reset 2026-10-14 03:43:34 UTC. No reset credit used. Resume with
usage/status/checkpoint/fetch checks and preserve completed work.

### M5.1 timer correction - 2026-10-07 12:00 UTC

Continuing `codex/m5-release-gates`, draft PR [#15](https://github.com/24-HUB/poker-game/pull/15)
to `dev`; correction `b614e003` is pushed. The system clock now reschedules early
native timers until their absolute deadline, retaining cancellation and unref
semantics. Five deterministic tests and sanitized collection wait diagnostics
were added. Browser sequence, wait bounds and zero retries remain unchanged.

Native probe RED: 11/500 timers fired one millisecond early; game deadline guards
could then discard a callback without rescheduling. Deterministic early/cancel
regressions failed before the fix. Fixed probe GREEN: zero early callbacks out
of 500. Aggregate passed 174 server, 68 web, 15 contracts, 18 engine and three
script tests, typechecks and production builds; two full Chromium runs passed
28/28 under CI settings. Focused review found no clock correctness issue and its
minor diagnostic auto-wait issue was corrected. No harness listeners remain.

Earlier Linux on `2db3aaef` passed 13/14 browsers but failed the collection turn
wait; its exact cause was not captured. Speculative setup changes were withdrawn.
See `CHECKPOINT.md` for intermediate failed runs and resolved Docker/import issues.
[Linux CI for the correction](https://github.com/24-HUB/poker-game/actions/runs/37617148673/job/112778136755)
passed all steps, including uncached backend, migration idempotency, aggregate,
OpenNext Worker packaging and full Chromium 14/14. The docs-only follow-up triggers
another run; inspect its final head before manual merge. Fresh fetch confirms
`origin/dev` remains `d0883bac`, contained in the branch.

Next: inspect final-head checks, investigate failures without retries, then
continue M5.1's maintenance/admission race and receipt replay tests and controls
on this branch/PR. Expanded gameplay/visual, hosted/live email and restore gates
remain unchecked. No deployment or live database action occurred; user merges
manually. Usage observed 2026-10-07 11:59 UTC: five-hour 70% remaining (reset
2026-10-07 14:30:43 UTC), weekly 93% (reset 2026-10-14 03:43:34 UTC).

### M5.1 CI/build slice - 2026-10-06 13:45 UTC

Branch `codex/m5-release-gates`, draft PR [#15](https://github.com/24-HUB/poker-game/pull/15)
to `dev`; verified implementation commit `f6b2577a` is pushed. Shared
`pnpm build:server` fixes the uncached Render dependency build and runs before
other CI builds. CI retains migrations, aggregate checks and Worker packaging,
adds full Chromium acceptance, rejects `.only`, and uploads no browser media or
raw reports. The [release checklist](docs/release-checklist.md) preserves all
remaining release gates. The user merges manually.

Actual evidence: old clean-source Render build failed without poker-engine;
new exact command passed with all backend `dist` directories absent. Frozen
installs, two isolated migration runs, sequential aggregate (169 server, 68 web,
15 contracts, 18 engine and three script tests, typechecks/builds), full Chromium
under CI settings 14/14, YAML parsing, independent review and diff whitespace
checks passed. Earlier Docker outage blocked the first aggregate; it was resolved
before the passing rerun. No browser harness listeners remain. No deployment,
live email or live database operation occurred.

Fresh fetch confirms latest `origin/dev` at `d0883bac` is contained. Linux CI
on implementation commit is in progress at this save point; Worker/candidate
Linux evidence remains pending. Check the final docs-follow-up head too. Resume
on this branch/PR after usage/status/checkpoint/fetch checks: write M5.1's failing
maintenance/admission race and receipt replay tests, then implement the two
server-only controls and one active session room. Expanded gameplay/visual,
hosted/live email and restore gates remain unchecked. See CHECKPOINT.md for exact
resume details; do not repeat completed CI/build steps.

Usage observed 2026-10-06 13:42 UTC: five-hour 82% remaining (reset 2026-10-06
17:15:35 UTC), weekly 89% remaining (reset 2026-10-13 02:15:10 UTC).

### README conflict resolution - 2026-10-02 14:29 UTC

The user requested resolution of PR [#14](https://github.com/24-HUB/poker-game/pull/14)
on `codex/repository-readme` after M4 PR #13 merged. Fresh `origin/dev` is
`1054e977`; its integration is resolved on this existing task branch. Both documentation
histories are retained, including all M4 evidence and approved decisions.
README.md now describes merged M0-M4 and local catalogue publication. M5,
hosted acceptance and live email delivery verification remain pending.

Last completed README handoff commit before this resolution: `c665de83`.
Validation passed: ten local links, pinned versions, eleven package scripts,
harness setup, conflict markers, Markdown fences and whitespace. All original
dev checkpoint entries, handoffs and approved decisions are preserved exactly.
Only the three Markdown files differ from dev; application files match it.
The complete diff was reviewed and `git diff --check` passed. Application tests
were not rerun locally for this docs-only resolution. No deployment or live
database operation occurred. The merge commit containing this checkpoint saves
the resolution. Next: commit/push, fetch and confirm PR #14 is mergeable, then
review final-head CI before manual merge.
Usage at 2026-10-02 14:29 UTC: five-hour 86% remaining (reset 2026-10-02
19:02:07 UTC), weekly 9% remaining (reset 2026-10-06 01:38:22 UTC).
Below-10% save-point assessment: finish this bounded verified resolution and
remote save; begin no substantial new work. No reset credit used.
See CHECKPOINT.md for verification and next steps. All older handoffs below are
historical. The user merges manually.

### Historical repository README task - 2026-10-02

The documentation-only task is on `codex/repository-readme`, created clean from
freshly fetched `origin/dev` at `a3cb9794` (merged M3). `README.md` now explains
actual setup, package scripts, configuration and local verification. It clarifies
that `next dev` serves only the frontend and the browser-test harness supplies
the complete loopback stack. M4 remains implemented in open
[PR #13](https://github.com/24-HUB/poker-game/pull/13), pending manual merge;
hosted M5 acceptance and live email verification remain pending. The older
handoffs below are historical.

README commit `3aaf96ca` is pushed in
[PR #14](https://github.com/24-HUB/poker-game/pull/14) targeting `dev`. All eight
local links, pinned versions, ten package scripts, harness path, Markdown fences
and whitespace checks passed; the complete diff was reviewed and
`git diff --check` passed. Application checks were not rerun locally for this
docs-only task. Handoff fetch succeeded; `origin/dev` remains `a3cb9794` and is
contained in the branch. No implementation work or local blocker remains.
Next: review PR #14 and its final-head CI before manual merge. This handoff
update triggers CI again. No deployment or database operation occurred.
Usage at 2026-10-02 14:20 UTC: five-hour 90% remaining (reset
2026-10-02 19:02:07 UTC), weekly 10% remaining (reset
2026-10-06 01:38:22 UTC). See `CHECKPOINT.md` for the task handoff. The user
merges manually.

### M4 local implementation and CI verified - 2026-10-02

M4 is implemented on `codex/m4-cosmetic-collection`, PR
[#13](https://github.com/24-HUB/poker-game/pull/13) targeting `dev`.
Implementation commit `0b3ab8b3` and shutdown checkpoint `c89772ee` are pushed.
[Linux CI on the saved head](https://github.com/24-HUB/poker-game/actions/runs/36879381633/job/110426938910)
passed frozen install, replica initialization, migration idempotency, aggregate
checks and Cloudflare Worker packaging. Existing local tests include server
169/169, web 68/68, contracts 15/15, engine 18/18 and Chromium 14/14; fresh UI
verdict is **ship**, all six findings resolved. No application change was needed
on resumption. This evidence-only follow-up triggers final-head CI; inspect it
before manual merge. Fresh `origin/dev` remains `a3cb9794` and is contained.

The user merges manually. M5.1 follows that review/merge as a new task from
fresh `origin/dev`; no M5, hosted acceptance, live email, deployment or live
catalogue publication is claimed. See CHECKPOINT.md for next steps.
Usage observed 2026-10-02 14:04:29 UTC: five-hour 98% remaining (reset 2026-10-02
19:02:07 UTC), weekly 11% remaining (reset 2026-10-06 01:38:22 UTC).

### M4 shutdown save point - 2026-10-01 14:48 UTC

The user requested stop before closing the PC. M4 implementation commit
`0b3ab8b3` is pushed on `codex/m4-cosmetic-collection`, draft PR
[#13](https://github.com/24-HUB/poker-game/pull/13) targeting `dev`. Local checks
and fresh UI verdict pass as detailed below; Linux CI/Worker packaging has not
yet been inspected. Keep the PR draft. Fresh `origin/dev` remains `a3cb9794`
and is contained in this branch. No task process is still running, no live
publication/deployment occurred, and the user merges manually.

Resume by checking usage/status/branch, fetching origin, then inspecting the
final PR head's [checks](https://github.com/24-HUB/poker-game/pull/13/checks).
Do not repeat completed M4 work. See CHECKPOINT.md for exact steps and evidence.
Usage at 2026-10-01 14:47:52 UTC: five-hour 51% remaining (reset 2026-10-01
18:27:23 UTC), weekly 12% remaining (reset 2026-10-06 01:38:22 UTC).

### M4 local implementation verified - 2026-10-01

M3 PR #12 is merged. Branch `codex/m4-cosmetic-collection` starts from fresh
`origin/dev` at `a3cb9794`. M4 launch rules and the original twelve-asset celestial
catalogue are approved (section 5). Local code implements immutable catalogue
publication, migration 005, atomic idempotent pulls, saved pending identities,
collection/equipment and durable next-hand cosmetic snapshots. No live catalogue
publication or deployment occurred.

Sequential `pnpm check` passed (168 server, 65 web, 15 contracts, 18 engine tests,
script tests, typechecks and production builds). Later suites passed 169 server
and 68 web tests; final typecheck/backend build passed. Chromium passed 14/14;
the focused M4 capture flow passed 1/1. Fresh UI verdict is **ship**, all six
findings resolved. Commit/PR and Linux Worker CI remain pending. See
`CHECKPOINT.md` for precise evidence and next commands.

Usage observed 2026-10-01 14:40 UTC: five-hour 60% remaining (reset 2026-10-01
18:27:23 UTC), weekly 13% remaining (reset 2026-10-06 01:38:22 UTC). No reset
credit used. The user merges manually. Hosted acceptance and live Brevo delivery
remain separate M5 gates.

### Historical M3 handoff - 2026-09-30

**M3 local implementation verified — 2026-09-30:** Branch
`codex/m3-persistent-tickets`, PR [#12](https://github.com/24-HUB/poker-game/pull/12)
to `dev`, implements verified accounts and password recovery, atomic versioned
hand rewards, authenticated wallet reads and account invalidation, and wallet/
hand-reward UI. Existing accounts verify their original email without changing
identity or balances; no historical reward backfill occurs.

PR #12 review follow-up wraps the provider's password-reset endpoint in one
MongoDB transaction: token consumption, password change and prior-session
deletion either commit together or roll back for a retry. Recovery integration
passed 12/12 with real-write interruption and concurrent-token regressions.
Frozen install, sequential `pnpm check` (136 server, 56 web, 12 contract and
18 engine tests, script tests, typechecks and production builds), and mobile
Chromium recovery 1/1 passed. A concurrent aggregate encountered the previously
recorded authority startup timeout; focused authority 8/8 and sequential checks
passed. Fix commit `727b1a71` is pushed and [Linux CI](https://github.com/24-HUB/poker-game/actions/runs/36714901253/job/109885310270)
passed, including migration idempotency and Worker packaging. PR #12 includes
the fix and verification results. This documentation follow-up triggers another
CI run; inspect its final head before manual merge. Fresh `origin/dev` is
`7dd93e3e` and is contained in the branch. M4 follows review/merge of M3.
Usage observed 2026-09-30 12:26 UTC:
five-hour 58% remaining (reset 2026-09-30 16:02:07 UTC), weekly 20% remaining
(reset 2026-10-06 01:38:22 UTC). See `CHECKPOINT.md` for the follow-up evidence.

Earlier M3 verification before this review follow-up:
`pnpm check` passed with 129 server tests, 56 web tests, 12 contract tests,
18 engine tests, typechecks and production builds. Later focused settlement
15/15 and recovery 8/8 passed. Full Chromium passed 13/13 with desktop/mobile
checks. Final review fixes cover coherent wallet snapshots, revoked socket auth
refresh, trusted client-IP limits and account cache clearing. [Linux CI](https://github.com/24-HUB/poker-game/actions/runs/36706649965/job/109858354540?pr=12)
passed on code commit `6c3b9493`, including migrations, aggregate checks and
Cloudflare Worker packaging. Live Brevo delivery and hosted
acceptance require separate authorization in M5. No deployment or live database
operation occurred. The user merges manually; M4 is the next implementation
milestone after M3 review/merge. See `CHECKPOINT.md` for evidence and exact status.
**Usage policy update:** Follow `AGENTS.md` for implementation usage checks.
Less than 10% remaining in any applicable window triggers a save-point assessment,
superseding the older 5%/6% thresholds in historical notes. Save resumable progress
in the existing checkpoint files; never automatically redeem reset credits.

**Latest planning handoff:** M2 PR #9 is merged into freshly fetched
`origin/dev` at `d3aa002b`. **M3 persistent tickets is next.** The
[M3 through production plan](docs/superpowers/plans/2026-09-30-m3-through-production.md)
now details M3 tickets, M4 collection, M5 hosted friends acceptance, and proposed
M6 production cutover/M7 operations phases. M6/M7 expand the original release
work; they add no gameplay scope. Reward, gacha, recovery and operating-policy
proposals remain subject to the decision gates in that plan. Preparing it does
not authorize deployment or mark any remaining milestone implemented.

The implementation evidence below is historical; its former PR-review state
is superseded by the merge above. No application checks were rerun for this
documentation-only planning update. Deployed acceptance is still pending.

M0/M1 local implementation and the recorded Linux CI verification are present on
`origin/dev` at `4ccd2daf`; detailed execution evidence remains in `CHECKPOINT.md`
and section 19. Deployed acceptance is **not run — deployment not authorized**.
The historical planning checkpoint below describes the earlier design branch,
not the current implementation status.

**M2 — Poker sessions** was reviewed on `codex/m2-poker` in PR #9 (now merged).
The user approved the [M2 Poker Sessions](docs/superpowers/plans/2026-09-29-m2-poker.md)
plan and its gameplay defaults for this implementation. Contracts, the pure
engine, session lifecycle, chip settlement, private delivery/recovery, and a
playable table are committed and pushed to the task branch. Three review
regressions were reproduced in CI, fixed, and passed the follow-up CI run.
The focused poker browser flow passed 1/1 and the full local Chromium suite
passed 12/12 after Docker Desktop and the disposable MongoDB replica set were
available. See `CHECKPOINT.md` for the historical execution evidence.
No M2 deployment is claimed. Tickets
remain M3 and collection remains M4. Deployment and production database
operations still require separate authorization.

### Historical design-branch checkpoint

Checkpoint date: **2026-09-26**.

| Item | Saved state |
|---|---|
| Planning artifact | `plan.md` is the sole tracked file on `codex/system-design` |
| Git shape | History begins with independent root `92cba88`; subsequent documentation commits preserve the single-file tree |
| Existing checkout | Reviewed planning and prototype artifacts are committed on `dev`; implementation uses `codex/m0-m1-foundation` from fetched `origin/dev` |
| Completed planning | Consolidated system design plus detailed M0/M1 implementation tasks in section 19; deployment health and authority handoff clarified |
| Runtime status | M0–M5 are planned; no application builds, gameplay tests, or deployment are claimed complete |
| Latest usage checkpoint | Five-hour window: 79% remaining; weekly window: 66% remaining after implementation-plan drafting. Account-wide historical snapshot, not a live reading |
| Checkpoint location | This section, inside `plan.md`; no separate checkpoint file belongs on the planning branch |
| Next action | User reviews section 19 and selects inline or subagent execution; then create an isolated implementation branch from this planning branch and begin task 1 |

When resuming, read this file first, refresh account usage, and verify the branch's file list. At or below 5% remaining in either usage window, update this checkpoint before starting further substantial work. Do not redeem reset credits automatically. Keep secrets and account identifiers out of this document. Provider quotas and integration guidance should be rechecked when actual provisioning begins.

Verification for this artifact: inspect Markdown structure and internal consistency, ensure there are no required relative links to missing repository files, and verify the committed Git tree contains exactly `plan.md`. The planning branch is local unless explicitly pushed in a later action.

Git recovery note: `codex/system-design` already exists. Update it using an isolated temporary Git index and a commit whose parent is its current tip; compare-and-swap the branch reference against that tip. Verify `git ls-tree -r --name-only codex/system-design` returns only `plan.md`. Never clear the working directory, recreate the root, or reset the existing checkout to achieve the single-file branch.

## 19. M0/M1 Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans for inline execution, or superpowers:subagent-driven-development if the user selects delegation. Steps use checkbox syntax for tracking. This implementation plan is awaiting review; no checkbox below is evidence of work already performed.

**Goal:** Deliver a deployed sign-in and private-room lobby that proves the selected hosting path and server authority before implementing poker.

**Architecture:** Build two applications in a fresh pnpm workspace. The Cloudflare frontend proxies the separate NestJS process; NestJS authenticates commands, serializes room changes, and persists room membership through MongoDB transactions. Live room state belongs to one fenced backend process.

**Tech stack:** Section 7, including Next.js App Router on Workers, NestJS/Express on Node.js LTS, Socket.IO, Better Auth, native MongoDB driver, Zod, Jest with `@nestjs/testing`, Vitest, and Playwright.

**Spec:** Sections 1–17 of this same file. No existing application code is a dependency. M2–M5 remain future milestones, including poker rules, wallet rewards, pulls, cosmetics, and full backup/restore release acceptance.

### Global constraints and execution setup

- Implement on `codex/m0-m1-foundation`, created from freshly fetched `origin/dev`. Preserve `dev`; do not merge, reset, rebase, or delete branches automatically.
- Use strict TypeScript, explicitly exported types, Zod at HTTP/socket/config boundaries, and the `{ data, error }` application envelope. Auth-provider responses keep their native format.
- Browser identity comes from the server session. Neither room IDs, client account IDs, forwarding headers, nor invitation possession grants host permissions.
- One active room initially; two to six seats; one backend authority. No database calls from Next.js, Redis, separate game microservices, or paid infrastructure.
- Every database transaction uses one `ClientSession`, sequential operations, snapshot reads and majority writes. Publish only after commit; never publish from a retryable callback.
- Pin supported compatible versions, the pnpm version, Node LTS, and Workers compatibility date in task 1. Record the actual version matrix here during execution; do not invent an untested lockfile in the plan.
- Each task follows failing behavior test -> minimal implementation -> relevant tests -> commit. Configuration-only steps use build/runtime checks instead of artificial tests of file contents. Stage only that task's files.
- Use package names `@poker/contracts`, `@poker/server`, and `@poker/web`. `pnpm check` runs workspace typechecks, unit/integration suites, and production builds; browser/deployed acceptance runs separately.
- M1 uses confirmed invite-only email/password login, participant-only room access, and explicit control takeover. No poker/economy tuning needs to be decided before M2.
- Technical defaults for M0/M1: invitation lifetime 24 hours, 32 random token bytes, six seats numbered 0–5, maximum 24 characters in a room title, and no user-entered HTML. Invitation links carry the token in a URL fragment; the client removes it immediately and submits it through the authenticated socket. Tokens never enter page requests, logs, analytics, or public snapshots.
- Local/CI tests use a disposable replica set. Provider credentials are configured in dashboards or ignored environment files, never in this plan or test recordings. Actual cloud checks require account access; if unavailable, record M0 deployment as blocked and continue independent local M1 work without claiming M0 verified.

### Review focus

These five failure cases receive explicit tests below:

1. A replacement backend passes provider health but cannot yet own rooms: clients see a bounded startup state, and exactly one owner writes (tasks 3 and 6).
2. A session is revoked while a socket remains connected: the next command fails and further private delivery stops (tasks 5 and 8).
3. Two people claim the last seat or one browser retries after losing an acknowledgement: no duplicate room/seat and no leaked invitation (tasks 7 and 8).
4. A page reload during backend sleep: the shell renders, identity is not falsely treated as signed out, and mutations are not replayed with new IDs (tasks 6 and 9).
5. A second tab takes control, then an older disconnect arrives: the new controller retains its lease and the old tab cannot mutate (tasks 7–9).

### Task 1 — Bootable workspace and shared response contracts

**Files:** Create root `package.json`, `pnpm-workspace.yaml`, `pnpm-lock.yaml`, `.gitignore`, `.env.example`, `.node-version`, `tsconfig.base.json`; `packages/contracts/{package.json,tsconfig.json,src/index.ts,src/common.ts,src/common.test.ts}`; `apps/server/{package.json,tsconfig.json,nest-cli.json,jest.config.ts,src/main.ts,src/app.module.ts,src/health/health.controller.ts,test/bootstrap.e2e-spec.ts}`; `apps/web/{package.json,tsconfig.json,vite.config.ts,wrangler.jsonc,src/app/layout.tsx,src/app/page.tsx,src/app/globals.css}`. Each path in braces denotes a separate file.

**Interfaces:** Contracts export `AppError = { code: string; message: string }` and `Result<T> = { data: T; error: null } | { data: null; error: AppError }`; `resultSchema<T extends z.ZodType>(dataSchema: T)` produces its Zod schema. Nest exports `createApplication(): Promise<INestApplication>`; `main.ts` alone binds `0.0.0.0` and the validated `PORT`. `GET /health/live` returns HTTP 200 and `{ status: 'ok' }` after initialization.

- [ ] Write `rejectsBothResultBranches` in `common.test.ts`: for `{ data: {}, error: { code: 'X', message: 'x' } }`, `expect(parsed.success).toBe(false)`. Write `bootsRealNestModule` in `bootstrap.e2e-spec.ts`: `expect(response.status).toBe(200)` for `/health/live` on an ephemeral port, with real decorator-based dependency injection.
- [ ] Establish test/config scaffolding and run `pnpm --filter @poker/contracts test` and `pnpm --filter @poker/server test --runInBand bootstrap.e2e-spec`; confirm failures come from missing response validation/endpoint rather than a broken test runner.
- [ ] Implement the response schemas, Nest boot factory and minimal App Router shell. Use the documented Worker integration; prove ESM-only auth dependencies can be imported by the chosen Nest build/test configuration before building domain modules. Keep application bootstrap reusable for integration tests.
- [ ] Run the two suites, workspace typechecks, Nest production build and Worker production build. Expect passing suites and both build artifacts. Record pinned versions and build commands in this section.
- [ ] Commit: `chore: establish web server and contracts workspace`.

### Task 2 — Replica-set database and controlled schema setup

**Files:** Create `compose.yaml`, `scripts/init-replica-set.mjs`; `apps/server/src/database/{database.module.ts,database.tokens.ts,transactionRunner.ts,migrate.ts,migrations/001-foundation.ts}`; `apps/server/test/{database.e2e-spec.ts,support/testDatabase.ts}`. Modify root/server package scripts and `.env.example`.

**Interfaces:** Export injection tokens `MONGO_CLIENT`, `MONGO_DB`, and `TRANSACTION_RUNNER`. `TransactionRunner.run<T>(work: (session: ClientSession) => Promise<T>): Promise<T>` owns session lifetime. `applyMigrations(db: Db): Promise<void>` records applied versions. `createTestDatabase(): Promise<{ client: MongoClient; db: Db; dispose: () => Promise<void> }>` allocates a unique test database and only drops that database on disposal.

- [ ] Write `rollsBackBothWrites`: deliberately fail after the first insert; `expect(await collection.countDocuments({})).toBe(0)` for both affected collections. Write `rejectsDuplicateOccupiedSeat`: the second identical `(roomId, seat)` insertion fails with duplicate-key code 11000; multiple unseated memberships remain valid.
- [ ] Start the isolated single-member replica set using `docker compose up -d --wait`, then `pnpm db:init`; run `pnpm --filter @poker/server test --runInBand database.e2e-spec`. Confirm the missing runner/index causes failure.
- [ ] Implement the singleton client, bounded pool, transaction runner, and additive migration command `pnpm db:migrate`. Create room/membership/authority collections, validators, and section 11 indexes needed by M0/M1. Keep future economy collections for their milestones. Auth-owned schema/indexes are added through the supported adapter setup in task 5. Production startup checks migrations; it never runs destructive resets.
- [ ] Run migration twice, the database suite, and a standalone-Mongo negative case; expect migration idempotency, complete rollback, correct uniqueness, and explicit rejection of non-transactional deployment. Ensure failed tests dispose sessions/connections.
- [ ] Commit: `feat: add replica set persistence and schema checks`.

### Task 3 — Authority ownership, startup cleanup and deployment health

**Files:** Create `apps/server/src/authority/{authority.module.ts,authorityLease.ts,startupCleanup.ts}`; `apps/server/src/health/health.service.ts`; `apps/server/test/authority.e2e-spec.ts`. Modify bootstrap and health controller.

**Interfaces:** `AuthorityToken = { bootId: string; epoch: number }`. `AuthorityLease.acquire(): Promise<AuthorityToken | null>`, `renew(token: AuthorityToken): Promise<boolean>`, `fence(session: ClientSession, token: AuthorityToken): Promise<void>`, `release(token: AuthorityToken): Promise<void>`, and `isReady(): boolean`. `abortPreviousRooms(session: ClientSession, token: AuthorityToken): Promise<void>` closes rooms left by an older owner and clears their memberships. `GET /health/deploy` verifies dependencies/schema without ownership; `GET /api/health/ready` reports application readiness with 200 or 503.

- [ ] Write `onlyOneOwnerCommits`: acquire concurrently from two real Nest processes; `expect(tokens.filter(Boolean)).toHaveLength(1)`. Write `oldEpochCannotCommit`: after expiry/takeover, `expect(staleWrite).rejects.toMatchObject({ code: 'AUTHORITY_LOST' })`. Write `standbyCanPassDeployHealth`: `expect(deploy.status).toBe(200)` and `expect(ready.status).toBe(503)` for the standby.
- [ ] Run `pnpm --filter @poker/server test --runInBand authority.e2e-spec`; confirm failing ownership/health behavior.
- [ ] Implement conditional lease acquisition with MongoDB server time, monotonic epoch and revision, proposed 30-second expiry/5-second renewal. Use a conservative local monotonic validity deadline from the request start; pause on any failed renewal. Every lifecycle transaction conditionally updates the lease revision. Only the owner runs cleanup before readiness. Shutdown stops commands/timers/sockets before conditional release and database close; standby acquisition retries with bounded backoff.
- [ ] Run the suite with graceful release, killed owner, delayed renewal, and paused-process resume. Assert startup cleanup never runs on the standby, old room membership cannot be resumed after replacement, and completed persistent records are untouched. M2 extends cleanup to interrupted session/hand records when those schemas exist.
- [ ] Commit: `feat: fence backend ownership and separate deployment readiness`.

### Task 4 — Fixed-upstream Worker HTTP and Socket.IO proxy

**Files:** Create `apps/web/worker/{index.ts,proxy.ts,proxy.test.ts}`, `apps/web/vitest.config.ts`; `apps/server/src/common/proxyGuard.ts`; `apps/server/test/proxy.e2e-spec.ts`. Modify Worker config and bootstrap.

**Interfaces:** `proxyBackend(request: Request, env: BackendEnv): Promise<Response>`, with `BackendEnv = { BACKEND_ORIGIN: string; PUBLIC_ORIGIN: string; PROXY_SECRET: string }`. `verifyProxyRequest(headers: IncomingHttpHeaders): boolean` validates the injected secret before application/auth/socket handling. Health paths expose no private details and are the only direct-host exceptions.

- [ ] Write `ignoresClientChosenUpstream`: `expect(forwardedUrl.origin).toBe(configuredBackendOrigin)` for hostile URL/header input. Write `preservesCookieRedirectAndUpgrade`: `expect(response.status).toBe(302)` with all `Set-Cookie` values preserved and a separate real upgrade test with `expect(upgrade.status).toBe(101)`. Write `rejectsDirectBackendSpoof`: `expect(response.status).toBe(403)` without the proxy secret even with forged forwarding headers.
- [ ] Run `pnpm --filter @poker/web test -- proxy.test` and the server proxy suite; confirm missing proxy/guard failures.
- [ ] Implement exact prefix routing for `/api` and `/socket.io`, fixed HTTPS upstream, overwritten trusted forwarding/secret headers, manual redirect handling, and uncached streaming responses. Strip untrusted proxy headers; never forward the secret to external redirects. Preserve socket upgrades without consuming their body. Pass other paths to the frontend runtime. Enforce explicit public-origin checks on browser mutations and socket handshakes.
- [ ] Run tests in the Workers Vitest runtime, production Worker build, and real polling-to-WebSocket upgrade against Nest. Test upstream timeout and malformed path handling. HTTP fetch mocks alone do not satisfy the socket acceptance check.
- [ ] Commit: `feat: proxy api and realtime through the public worker`.

### Task 5 — Real session authentication across HTTP and sockets

**Files:** Create `apps/server/src/modules/identity/{identity.module.ts,auth.ts,identity.service.ts,identity.controller.ts}`; `apps/server/src/common/{httpSessionGuard.ts,socketSessionGuard.ts,zodValidationPipe.ts,httpExceptionFilter.ts,socketAckFilter.ts}`; `apps/server/src/realtime/{realtime.module.ts,game.gateway.ts}`; `apps/server/test/identity.e2e-spec.ts`; `apps/web/src/lib/auth-client.ts`; `apps/web/src/features/auth/SignInButton.tsx`. Modify Nest bootstrap, module imports and environment example.

**Interfaces:** `VerifiedIdentity = { accountId: string; sessionId: string; expiresAt: Date }`. `IdentityService.resolve(headers: Headers): Promise<VerifiedIdentity | null>` performs an uncached session lookup. `GET /api/me` returns `Result<{ accountId: string; displayName: string }>` or 401. A temporary `connection:check` acknowledgement returns `Result<{ accountId: string }>` after the same identity check; task 8 replaces its smoke-test role with room commands.

- [x] Write `nativeAuthBodyReachesHandler` using the real mounted auth handler: valid sign-in input is parsed exactly once and native redirect/cookie responses are not enveloped. Write `revokedSocketCannotCommand`: revoke the stored session after connection; `expect(ack.error.code).toBe('UNAUTHENTICATED')` on the next command. Write `accountIdentityCannotBeForged`: sending another `accountId` never changes the resolved caller.
- [x] Run `pnpm --filter @poker/server test --runInBand identity.e2e-spec`; confirm missing mounting/guard behavior fails.
- [x] Mount Better Auth before bounded application body parsers using `bodyParser: false`. Configure email/password, an exact signup before-hook that validates and strips the shared registration code, the stable public base URL, trusted origins, secure HTTP-only cookies, database sessions, and disabled cookie session caching. Revalidate on every protected command and before recipient delivery; disconnect on revocation/expiry. Implement explicit HTTP and socket guards/filters, one acknowledgement per command, no current-user mutable singleton. Disable payload logging for auth routes. See [Better Auth session revocation](https://better-auth.com/docs/concepts/session-management).
- [x] Run the suite against real adapter persistence, including invalid registration code, duplicate email, database outage (503, not logout), invalid Origin, missing ack callback, malformed payload, revoked/expired session, and HTTP/socket account agreement.
- [ ] Commit: `feat: authenticate http and realtime with shared sessions`.

### Task 6 — Prove the actual free-tier M0 deployment

**Files:** Create `render.yaml`, `.github/workflows/ci.yml`, `scripts/smoke-deployment.mjs`; modify `apps/web/wrangler.jsonc`, package scripts, and this plan's evidence/checkpoint. All these new files belong only to the implementation branch.

**Interfaces:** `pnpm smoke:deployment` reads `PUBLIC_ORIGIN` and checks public shell/health without secrets in output. CI runs `pnpm install --frozen-lockfile`, replica-set setup, migrations, `pnpm check`, and the Worker build. Render uses `/health/deploy` and manual deployments. Its free tier has no pre-deploy command; run controlled migrations from an authorized local/CI context before deploying. [Render deploy commands](https://render.com/docs/deploys#pre-deploy-command)

- [x] Add smoke assertions `expect(shell.status).toBe(200)` and readiness state validation; execute against an unavailable test origin and confirm a clear nonzero exit without credential output.
- [x] Prepare Render, Atlas, and Cloudflare configuration plus non-secret smoke tooling. Do not provision providers, apply production migrations, or configure live secrets in this task. Record deployed M0 acceptance as `not run - deployment not authorized`.
- [x] Verify local registration/sign-in cookies, `/api/me`, polling and WebSocket upgrade, direct-backend denial, and frontend reload. Keep private-account pages uncached.
- [ ] Let Render sleep naturally; open the shell and verify wake-up handling, then perform a controlled replacement with no active play. Observe standby deployment health, a visible readiness interval, old-owner shutdown, new-owner acquisition, and socket reauthentication. Record actual timings and results. No scheduled keepalive traffic.
- [ ] Mark M0 verified only when all local and deployed checks pass; otherwise record exactly which environment checks remain blocked. Commit: `chore: verify foundation deployment and record evidence`.

Local deployment-preparation evidence on 2026-09-28: the frozen install passed; controlled migrations passed twice against `poker_task10_acceptance`; `pnpm check` passed 121/121 tests, all typechecks, and the contracts/Nest/Next production builds; and the combined real Chromium suite passed 11/11. The OpenNext command passed its Next build but Windows denied a required symlink during bundle generation, so Linux CI remains the required Worker-bundle check. Render sleep/wake, provider limits, public-origin cookies, Cloudflare-to-Render HTTP/WebSocket proxying, Atlas transactions, and controlled replacement remain **not run—deployment not authorized**. M0 is not marked deployed or fully verified.

PR #6 CI follow-up on 2026-09-29: the Linux bootstrap step failed because `host.docker.internal:27018` did not identify the MongoDB container as its own replica-set member. A separate disposable-container regression reproduced that exact MongoDB error before the fix and passed after the Compose service and bootstrap URI were aligned on loopback port 27018. The first Linux rerun passed bootstrap and migrations, then exposed that a clean checkout lacks `@poker/contracts/dist` before root typechecking; root `pnpm typecheck` now builds contracts first. The second Linux rerun passed typechecking, then exposed Bash expansion of the unquoted `dist/**` contracts-test exclusion; that glob is now quoted. Local `pnpm check` passes 122/122 tests and configured builds. The [third Linux run](https://github.com/24-HUB/poker-game/actions/runs/36510938422/job/109222664262?pr=6) passes bootstrap, migrations, `pnpm check`, and the OpenNext Cloudflare Worker build. The running local database was not recreated. Deployed acceptance remains **not run—deployment not authorized**.

### Task 7 — Room commands, invitations, seats and tab ownership

**Files:** Create `packages/contracts/src/{rooms.ts,rooms.test.ts}`; `apps/server/src/modules/rooms/{rooms.module.ts,room.service.ts,room.repository.ts,roomRegistry.ts,roomController.ts,roomCommandCache.ts}`; `apps/server/src/projections/roomProjection.ts`; `apps/server/test/rooms.e2e-spec.ts`. Export contracts through the existing package entry.

**Interfaces:** `RoomView = { roomId: string; title: string; revision: number; hostAccountId: string; members: Array<{ accountId: string; displayName: string; seat: number | null; connected: boolean }>; control: { isController: boolean; epoch: number } }` is recipient-specific. `RoomContext = { identity: VerifiedIdentity; connectionId: string }`. `RoomService.execute(context: RoomContext, command: RoomCommand): Promise<Result<RoomReply>>`, where `RoomReply = { room: RoomView | null; invitation?: { token: string; expiresAt: string } }`. `RoomService.disconnect(connectionId: string): Promise<void>`. `projectRoom(room: InternalRoom, accountId: string, connectionId: string): RoomView` excludes invite hashes, sessions, tokens and transport IDs.

`RoomCommand` is a Zod discriminated union on `type`. Every mutation carries a UUID `commandId`, `authorityBootId`, and ISO timestamp `issuedAt`; reject timestamps over 60 seconds ahead or over 24 hours old. `room:create` additionally carries `{ title }`; `room:join` carries `{ token }`; `room:sync` carries only `{ roomId }` and no mutation metadata. Other commands carry `roomId`: `room:takeSeat` also has `{ seat, controlEpoch }`; `room:leave` and `room:rotateInvite` have `{ controlEpoch }`; `room:claimControl` explicitly requests takeover. Events use the same names as the discriminator. Only create/rotate responses to the host may include an invitation token. `InternalRoom` is a server-only type owned by `roomController.ts`, containing the public membership fields, controlling connection/epoch per account, invitation hash/expiry, and authority token; it is never exported through contracts.

- [x] Write `lastSeatHasOneWinner`: concurrent claims leave one occupant; `expect(successes).toHaveLength(1)`. Write `lostCreateAckDoesNotCreateAgain`: identical retry returns the same room/token; `expect(await rooms.countDocuments({ status: 'open' })).toBe(1)`. Write `oldDisconnectCannotRevokeNewControl`: after takeover and old disconnect, `expect(view.control.isController).toBe(true)` for the new connection. Write `outsiderCannotSync`: `expect(reply.error.code).toBe('FORBIDDEN')`.
- [x] Run shared room-schema tests and `pnpm --filter @poker/server test --runInBand rooms.e2e-spec`; confirm command and authorization failures.
- [x] Implement one global create queue and one queue per room, capped at one open room. Host is seated at 0 on creation; invitation join admits only an available seated participant, assigning the lowest free seat atomically. `room:takeSeat` moves an existing member to an empty seat. Host transfer selects the lowest-seat connected member. With nobody connected, retain the room for two minutes, then close it. Reconnect requires membership; replacement boot cleanup closes previous rooms.
- [x] Implement persisted invitation hash/expiry and fenced membership transactions. Generate tokens with secure randomness outside retryable callbacks. Deduplicate by `(accountId, commandId)` plus canonical payload hash before checking mutable room preconditions; identical retries return the recorded result, changed payloads return `COMMAND_CONFLICT`. Keep create/rotate token replies only in a private in-memory cache until their `issuedAt` replay window expires, with at most 1,000 entries per account; reject new commands with `RATE_LIMITED` when full rather than evict still-retryable IDs. Never execute an expired retry as a new operation. Close/cleanup invalidates invitations; the handshake boot ID rejects old-process retries with `ROOM_CLOSED` instead of recreating a room. A join retry by an already seated member never allocates another seat or implicitly takes control from another tab.
- [x] Extend the suite for expired/rotated token, full room, forged host, duplicate payload mismatch, cache saturation, stale boot ID, seat index bounds, observer-tab mutation, simultaneous joins/leaves, host disconnect, two-minute cleanup, and transaction failure before publication. Return tokens only to the creating/rotating host; test other projections contain none. Pass `pnpm --filter @poker/server test --runInBand rooms.e2e-spec` and contract tests.
- [x] Commit: `feat: add private rooms and authoritative seat control`.

### Task 8 — Gateway delivery, reconnect and abuse bounds

**Files:** Create `apps/server/src/realtime/{roomPublisher.ts,commandRateLimiter.ts}`; `apps/server/test/gateway.e2e-spec.ts`; modify gateway, guards, acknowledgement filter and contracts.

**Interfaces:** `ClientToServerEvents` maps task 7 event names to `(command, ack: (result: Result<RoomReply>) => void) => void`. `ServerToClientEvents` contains `connection:ready` with `{ authorityBootId: string }`, `room:snapshot` with `RoomView`, and `room:closed` with `{ roomId: string; reason: 'LEFT' | 'EMPTY' | 'RESTARTED' }`. `RoomPublisher.publish(roomId: string): Promise<void>` resolves each recipient's current authorization before projection. It subscribes to committed room changes and never runs inside a retryable transaction.

- [x] Write `guardAndPipeFailuresAckOnce`: actual Socket.IO clients receive exactly one error ack for unauthenticated and malformed commands; `expect(ackCount).toBe(1)`. Write `reconnectReauthenticatesAndSyncs`: missed notifications are recovered by `room:sync`, with `expect(sync.data.room.revision).toBe(currentRevision)`. Write `revokedRecipientReceivesNoSnapshot`: after revocation, `expect(receivedSnapshots).toHaveLength(0)`.
- [x] Run `pnpm --filter @poker/server test --runInBand gateway.e2e-spec`; confirm real transport failures without mocking the room service.
- [x] Delegate validated commands to `RoomService.execute`; derive account/connection context on the server. Limit each socket message to 16 KiB, each account to four sockets and 20 mutation attempts per 10 seconds, and create/join attempts to five per minute. Count retries for abuse limits; sync uses a separate 10-per-10-second allowance. Return `RATE_LIMITED` safely, bound queue depth to 100, and reject excess with `SERVER_BUSY`. Values are initial operational defaults, not throughput guarantees.
- [x] Run clients concurrently for seat races, duplicate sends, takeover, abrupt disconnect, reconnect, expiry/revocation, missing callback and queue overflow. Assert no observer command succeeds, no private token is broadcast, one room registry exists, and shutdown closes every socket. Verify unauthorized origins are rejected before joining any room channel.
- [x] Commit: `feat: deliver authorized room snapshots and reconnect flow`.

### Task 9 — Usable lobby and M1 end-to-end acceptance

**Files:** Create `apps/web/src/app/(game)/{lobby/page.tsx,rooms/[roomId]/page.tsx}`, `apps/web/src/providers/QueryProvider.tsx`, `apps/web/src/lib/{api.ts,server-api.ts,socket.ts}`, `apps/web/src/features/rooms/{Lobby.tsx,RoomLobby.tsx,InviteLanding.tsx,roomStore.ts,roomStore.test.ts,useRoomConnection.ts}`; `apps/web/{playwright.config.ts,e2e/lobby.spec.ts,e2e/support/accounts.ts}`. Modify layout, sign-in UI and plan evidence.

**Interfaces:** `apiGet<T>(path: string, schema: z.ZodType<Result<T>>): Promise<Result<T>>` validates uncached browser reads. `readServerSession(cookieHeader: string): Promise<Result<{ accountId: string; displayName: string }>>` uses the fixed upstream, proxy secret, a bounded timeout, and no shared cache. `useRoomConnection(roomId: string | null)` exposes `{ status, room, send, sync }`, where `send(command: RoomCommand): Promise<Result<RoomReply>>` preserves the command ID and boot ID while its outcome is uncertain. Store `applySnapshot(view: RoomView): void` ignores older revisions and `clear(): void` removes private room data on sign-out/table change.

- [x] Write `ignoresOlderSnapshot` with `expect(store.room.revision).toBe(7)` after applying revisions 7 then 6. In Playwright write `twoAccountsJoinSameRoom`, asserting distinct authenticated accounts occupy distinct seats and only the host sees invite rotation. Write `takeoverDisablesOldTab`, asserting the old tab cannot change seats while the new one can. Use local real persisted accounts and sessions.
- [x] Run `pnpm --filter @poker/web test -- roomStore.test` and `pnpm --filter @poker/web test:e2e`; confirm absent lobby behavior fails. The test account helper may seed only an isolated test database; no test-login endpoint may exist in production.
- [x] Implement responsive sign-in, create room, invitation import, seat display/change, copy invitation, leave, host indicator and explicit tab takeover. Use TanStack Query for account data and minimal Zustand for snapshots/connection state. Create sockets only inside client effects and close them on logout/unmount. Render accessible startup/reconnect/error states and keyboard-operable controls; show poker as a future milestone, not a functioning Start button.
- [x] On timeout, show an uncertain operation and reconcile using the same command identity or a fresh sync; never silently repeat a creation under a new ID. Preserve pending command identity in tab session storage for reload recovery, never store cookies there. Keep invitation tokens in transient memory and the copied fragment URL; the sole browser-storage exception is a pending invitation while a signed-out player completes sign-in, stored in tab session storage for at most 15 minutes and deleted on consumption, expiry or sign-out. Mount `InviteLanding` on the root page, remove the URL fragment before sign-in, and resume joining after authentication. If a lost host token cannot be recovered, the host explicitly rotates it.
- [x] Run browser cases for cold backend, refresh, failed sign-in, invite opened while signed out followed by successful sign-in, revoked session, six seats/full rejection, host disconnect, two-account cache isolation, older snapshots, two-tab takeover, and backend restart returning the user to the lobby with a clear interruption message. Verify expired pending invitations and command retries are rejected safely. Run `pnpm check` and browser suites locally; deployed repetition remains pending authorization.
- [ ] Mark M1 verified only after local and deployed evidence passes. Record commit, commands/results, deployment URL, known limitations and current usage in this file; leave M2–M5 planned. Commit: `feat: deliver authenticated private room lobby`.

Local Task 9 acceptance is complete on 2026-09-28: `pnpm check` passed 119/119 tests and all configured production builds, and the combined real Chromium suite passed 10/10 against the disposable replica set. Responsive room screenshots at 360×800, 900×900, and 1440×1000 were inspected with no horizontal overflow. Deployed M0/M1 acceptance is **not run—deployment not authorized**, so the final M1-verification item remains open.

### Plan review and handoff

Self-review completed for this document: M0/M1 requirements map to tasks 1–9; future poker/economy requirements remain explicitly deferred. The five review-focus failures each have assigned tests. Health paths distinguish provider deployment checks from game authority, transaction interfaces share one session, room commands share one schema, and room visibility/control are recipient-specific.

Recommended execution: **inline in this chat**, implementing tasks sequentially to conserve usage and keep shared contracts consistent. Delegated execution is an alternative if the user wants separate implementers/reviewers. Review this plan and the M1 defaults before creating application code. At a usage checkpoint, save the last completed task/commit, next failing test or command, unresolved deployment prerequisites and remaining usage here; do not add another checkpoint file to the planning branch.
