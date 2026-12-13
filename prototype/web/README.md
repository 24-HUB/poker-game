# G1 · Looking Glass Club web preview

This isolated Worker serves the scripted Godot table. It has no custom routes,
API bindings, account data or connection to the live application. The web
client uses the single-threaded Compatibility renderer and needs WebGL 2.

## Build and test

Use Godot 4.5.1 with matching export templates, Node 22.16 and pnpm 10.33.0.
From the repository root in PowerShell, with Godot on PATH, run

```powershell
pnpm install --frozen-lockfile
pnpm --dir apps/web exec playwright install chromium
New-Item -ItemType Directory -Force prototype/web/dist
godot --headless --path prototype/godot --import
godot --headless --path prototype/godot --export-release Web
node prototype/web/prepare.mjs
pnpm --dir apps/web exec wrangler dev --local --config ../../prototype/web/wrangler.jsonc --port 8791
```

Stop if any build step fails. In another terminal at the repository root run

```powershell
node prototype/web/smoke.mjs
pnpm --dir apps/web exec wrangler deploy --dry-run --config ../../prototype/web/wrangler.jsonc
```

The smoke test compares the decoded WASM and game pack against the local
build. It checks the raise button, steps the bet, raises and replays using
mouse and emulated touch. Inspect the turn and river screenshots in
`prototype/web/dist`. The control timing includes browser polling and the
initial deal takes another 1.3 seconds. Local timing cannot predict network
performance or physical phone compatibility.

## Free-tier packaging

The [Workers static asset limit](https://developers.cloudflare.com/workers/platform/limits/)
is 25 MiB per file. The raw WASM is 38,034,280 bytes. Preparation writes only
the nine expected files into `dist/site`, including a 9,331,566-byte gzip
module and 2,174,708-byte game pack in the tested build. It rejects oversized
assets. The Worker streams the precompressed module at /index.wasm with
the WebAssembly MIME type and gzip encoding. This request invokes the Worker
and counts against its request quota. All other game files are static.
Keep the raw export, screenshots and generated site out of Git.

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
