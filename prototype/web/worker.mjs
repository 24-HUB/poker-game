// The raw module exceeds the per-file limit. Stream its precompressed bytes
// without buffering or recompressing the engine in the Worker.
export async function serveEngine(request, env) {
  if (!["GET", "HEAD"].includes(request.method)) {
    return new Response(null, { status: 405, headers: { Allow: "GET, HEAD" } });
  }
  const url = new URL(request.url);
  url.pathname += ".gz";
  const asset = await env.ASSETS.fetch(url);
  if (!asset.ok) return new Response("Engine unavailable", { status: 502 });
  return new Response(request.method === "HEAD" ? null : asset.body, {
    encodeBody: "manual",
    headers: {
      "Content-Type": "application/wasm",
      "Content-Encoding": "gzip",
      "Cache-Control": "public, max-age=0, must-revalidate",
    },
  });
}

export default {
  fetch(request, env) {
    if (new URL(request.url).pathname !== "/index.wasm") return new Response("Not found", { status: 404 });
    return serveEngine(request, env);
  },
};
