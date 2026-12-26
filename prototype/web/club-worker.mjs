import app from "../../apps/web/worker/index.ts";
import { serveEngine } from "./worker.mjs";

export default {
  fetch(request, env, context) {
    const url = new URL(request.url);
    if (url.pathname !== "/club/index.wasm") return app.fetch(request, env, context);
    return serveEngine(request, env);
  },
};
