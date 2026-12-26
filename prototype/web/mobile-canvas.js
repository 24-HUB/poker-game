// Inlined by prepare.mjs before the Web export creates its engine.
(() => {
  const canvas = document.getElementById("canvas");
  const apple = navigator.vendor === "Apple Computer, Inc." && /Mobile/.test(navigator.userAgent);
  if (!apple && !matchMedia("(pointer: coarse)").matches) return;

  // Avoid invalid framebuffer blits in mobile WebKit.
  // Only adjust the game's initial WebGL 2 request, leaving other canvases alone.
  if (apple) {
    const getContext = canvas.getContext;
    canvas.getContext = function (type, options) {
      if (type !== "webgl2") return getContext.call(this, type, options);
      delete this.getContext;
      return getContext.call(this, type, { ...options, antialias: true });
    };
    // A WebGL canvas can disappear in WebKit when its buffer is resized.
    // Keep a square buffer with the same pixel budget in both orientations.
    // The club maps its logical window to the CSS size on each resize.
    GODOT_CONFIG.canvasResizePolicy = 0;
    const side = Math.floor(Math.sqrt(innerWidth * innerHeight) * Math.min(devicePixelRatio, 1.5));
    canvas.width = canvas.height = side;
    canvas.style.width = "100vw";
    canvas.style.height = CSS.supports("height", "100dvh") ? "100dvh" : "100vh";
    canvas.dataset.fixedBuffer = "true";
    return;
  }

  if (devicePixelRatio <= 2) return;
  // Godot observes external canvas resizes with policy 0. The CSS rectangle
  // stays full size so Godot can map touches to the scaled backing store.
  GODOT_CONFIG.canvasResizePolicy = 0;
  function resize() {
    const scale = Math.min(devicePixelRatio, 2);
    const width = Math.floor(innerWidth * scale);
    const height = Math.floor(innerHeight * scale);
    canvas.style.width = innerWidth + "px";
    canvas.style.height = innerHeight + "px";
    if (canvas.width !== width) canvas.width = width;
    if (canvas.height !== height) canvas.height = height;
  }
  resize();
  addEventListener("resize", resize);
})();
