{{flutter_js}}
{{flutter_build_config}}

// The app's large files, cut into pieces by tool/web_pieces.dart after the
// build: {"main.dart.js": [["pieces/<hash>.bin", <bytes>], ...]}. Empty when
// that was not run (flutter run), and then Flutter loads them itself.
const pieces = {/* pieces */};

// Flutter asks for main.dart.js once, as one file of several megabytes: a
// connection that is cut on the way (a phone, a VPN) leaves the app on its
// splash for good. A piece is small, is asked for again until it is there, and
// stays in the browser's cache, so the next try goes on where this one ended.
// The whole files still come first: the browser keeps them compiled, which
// starts a slow phone about two seconds sooner on every later visit. A browser
// where they did not arrive uses the pieces from then on, for a week.
const tries = 8;
const silence = 10000; // ms without a byte before a file is asked for again
const atOnce = 4;
const pause = (ms) => new Promise((done) => setTimeout(done, ms));
const plainFetch = window.fetch.bind(window);

// The answer for [url] with its whole body, asked for until it came in full.
// [size] is its length where that is known.
async function fetchSurely(url, size) {
  for (let tried = 1; ; tried++) {
    const stop = new AbortController();
    let watch;
    const heard = () => {
      clearTimeout(watch);
      watch = setTimeout(() => stop.abort(new Error("no answer")), silence);
    };
    try {
      heard();
      const answer = await plainFetch(url, { signal: stop.signal, cache: tried > 1 ? "reload" : "default" });
      if (answer.status >= 500 || (size && !answer.ok)) throw new Error(`HTTP ${answer.status}`);
      const reader = answer.body.getReader();
      const chunks = [];
      for (;;) {
        const { done, value } = await reader.read();
        if (done) break;
        heard();
        chunks.push(value);
      }
      const body = new Blob(chunks);
      if (size && body.size != size) throw new Error(`${body.size} of ${size} bytes`);
      return new Response(body, { status: answer.status, headers: answer.headers });
    } catch (error) {
      if (tried == tries) throw new Error(`${url}: ${error.message}`);
      await pause(Math.min(500 * 2 ** (tried - 1), 5000));
    } finally {
      clearTimeout(watch);
    }
  }
}

// Until the first frame Flutter also waits for its lists and fonts under
// assets/, and asks for each of them once: they get the same care.
const assets = new URL("assets/", document.baseURI).href;
window.fetch = (what, options) =>
  typeof what == "string" && !options?.method && new URL(what, document.baseURI).href.startsWith(assets)
    ? fetchSurely(what)
    : plainFetch(what, options);
window.addEventListener("flutter-first-frame", () => (window.fetch = plainFetch), { once: true });

// The files of [paths], whole again, in the same order.
async function fetchWhole(paths) {
  const files = paths.map(() => []);
  const wanted = paths.flatMap((path, f) => pieces[path].map(([url, size], i) => ({ url, size, f, i })));
  const total = wanted.length;
  let have = 0;
  const work = async () => {
    for (let next; (next = wanted.shift()); ) {
      files[next.f][next.i] = await (await fetchSurely(next.url, next.size)).blob();
      window.tootiBoot?.progress(++have / total);
    }
  };
  await Promise.all(Array.from({ length: atOnce }, work));
  return files.map((parts, f) => new Blob(parts, { type: paths[f].endsWith(".js") ? "text/javascript" : "" }));
}

// Gives Flutter's loader the files it would ask for itself: CanvasKit, already
// started (window.flutterCanvasKit), and the address of the app's own script.
async function loadPieces() {
  const main = "main.dart.js";
  // As flutter.js chooses for canvasKitVariant "auto".
  const blink = navigator.vendor == "Google Inc." || navigator.userAgent.includes("Edg/");
  const small = blink && window.ImageDecoder && Intl.v8BreakIterator && Intl.Segmenter;
  const kit = small ? "canvaskit/chromium/canvaskit" : "canvaskit/canvaskit";
  const paths = [main, `${kit}.js`, `${kit}.wasm`];
  // A WebAssembly build (--wasm) names a dart2wasm build first and is left to Flutter.
  const build = _flutter.buildConfig.builds[0];
  if (build.mainJsPath != main || !paths.every((path) => pieces[path])) return;

  const [script, kitScript, kitWasm] = await fetchWhole(paths);
  const { default: canvasKit } = await import(URL.createObjectURL(kitScript));
  const wasm = await kitWasm.arrayBuffer();
  window.flutterCanvasKit = await new Promise((done, failed) => {
    canvasKit({
      instantiateWasm: (imports, ready) => {
        WebAssembly.instantiate(wasm, imports).then(({ instance, module }) => ready(instance, module), failed);
        return {};
      },
    }).then(done, failed);
  });

  // Dart looks for the parts it loads later beside its own script, which has no
  // place on the server now: they are beside this page.
  window.dartDeferredLibraryLoader = (uri, loaded, failed) => {
    const part = document.createElement("script");
    part.src = new URL(uri.slice(uri.lastIndexOf("/") + 1), document.baseURI).href;
    part.onload = () => loaded();
    // Dart asks four times in all; not all in the same bad second.
    part.onerror = () => pause(1000).then(() => failed(new Error(`${part.src} did not load`)));
    document.head.append(part);
  };
  build.mainJsPath = URL.createObjectURL(script);
}

const wholeFilesWait = 15000; // ms for the whole files before the pieces take over
const troubleKey = "tooti.web.trouble";

function hadTrouble() {
  try {
    return Date.now() - Number(localStorage.getItem(troubleKey)) < 7 * 24 * 3600 * 1000;
  } catch {
    return false;
  }
}

// Watches the whole files arrive, and starts over with the pieces when they do
// not. Returns what to call once the app's own script runs.
function watchWholeFiles() {
  const startOver = () => {
    try {
      localStorage.setItem(troubleKey, Date.now());
    } catch {
      return; // Nothing is remembered here, so starting over would do the same again.
    }
    location.reload();
  };
  const late = setTimeout(startOver, wholeFilesWait);
  const lost = (event) => event.target.src?.endsWith("/main.dart.js") && startOver();
  window.addEventListener("error", lost, true);
  return () =>
    window.flutterCanvasKitLoaded.then(() => {
      clearTimeout(late);
      window.removeEventListener("error", lost, true);
    }, startOver);
}

(async function () {
  let arrived = () => {};
  if (hadTrouble()) {
    try {
      await loadPieces();
    } catch (error) {
      window.tootiBoot?.failed(error.message);
      return;
    }
  } else if (pieces["main.dart.js"]) {
    arrived = watchWholeFiles();
  }
  // CanvasKit "auto" picks the smaller chromium variant when safe; entrypoint
  // and engine start without a legacy service worker.
  _flutter.loader.load({
    config: {
      canvasKitVariant: "auto",
    },
    onEntrypointLoaded: async function (engineInitializer) {
      arrived();
      const appRunner = await engineInitializer.initializeEngine({
        canvasKitVariant: "auto",
      });
      await appRunner.runApp();
    },
  });
})();
