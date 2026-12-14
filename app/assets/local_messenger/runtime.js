
(function () {
  "use strict";
  var impl = null, nextId = 1, pending = {}, sockets = {}, startup = [];
  var send = function (m) {
    var s = JSON.stringify(m);
    if (window.ReactNativeWebView) window.ReactNativeWebView.postMessage(s);
    else window.parent.postMessage(s, "*");
  };
  var b64 = function (u8) {
    var s = "";
    for (var i = 0; i < u8.length; i += 0x8000) s += String.fromCharCode.apply(null, u8.subarray(i, i + 0x8000));
    return btoa(s);
  };
  var unb64 = function (s) {
    var bin = atob(s), u8 = new Uint8Array(bin.length);
    for (var i = 0; i < bin.length; i++) u8[i] = bin.charCodeAt(i);
    return u8;
  };
  var request = function (m, p) {
    return new Promise(function (resolve, reject) {
      var id = nextId++;
      pending[id] = { resolve: resolve, reject: reject };
      send({ k: "req", id: id, m: m, p: p });
    });
  };
  var toBytes = function (body) {
    if (body == null) return null;
    if (typeof body === "string") return { body: body };
    if (body instanceof ArrayBuffer) return { bodyB64: b64(new Uint8Array(body)) };
    if (ArrayBuffer.isView(body)) return { bodyB64: b64(new Uint8Array(body.buffer, body.byteOffset, body.byteLength)) };
    if (typeof URLSearchParams !== "undefined" && body instanceof URLSearchParams) return { body: body.toString() };
    throw new TypeError("unsupported request body");
  };
  window.fetch = function (input, init) {
    init = init || {};
    var url = typeof input === "string" ? input : String(input && input.url);
    var headers = {};
    var h = init.headers || {};
    if (typeof Headers !== "undefined" && h instanceof Headers) h.forEach(function (v, k) { headers[k] = v; });
    else Object.keys(h).forEach(function (k) { headers[k] = h[k]; });
    var p = { url: url, method: init.method || "GET", headers: headers, timeoutMs: init.timeoutMs };
    var b = toBytes(init.body);
    if (b) Object.assign(p, b);
    return request("net.fetch", p).then(function (r) {
      var status = r.status;
      var bodyless = status === 204 || status === 205 || status === 304;
      return new Response(bodyless ? null : unb64(r.bodyB64), { status: status, statusText: r.statusText, headers: r.headers });
    });
  };
  var WS = function (url, protocols) {
    var self = this;
    self.url = url; self.readyState = 0; self.binaryType = "arraybuffer";
    self.onopen = self.onmessage = self.onclose = self.onerror = null;
    self._q = [];
    request("ws.open", { url: url, protocols: protocols ? [].concat(protocols) : undefined }).then(function (id) {
      self._id = id; sockets[id] = self;
      self._q.forEach(function (d) { self._tx(d); }); self._q = [];
    }, function () {
      self.readyState = 3;
      if (self.onerror) self.onerror({ type: "error" });
      if (self.onclose) self.onclose({ type: "close", code: 1006 });
    });
  };
  WS.prototype._tx = function (d) {
    request("ws.send", typeof d === "string" ? { id: this._id, text: d } : { id: this._id, b64: b64(d instanceof ArrayBuffer ? new Uint8Array(d) : new Uint8Array(d.buffer, d.byteOffset, d.byteLength)) }).catch(function () {});
  };
  WS.prototype.send = function (d) {
    if (this.readyState !== 1) { if (this.readyState === 0) { this._q.push(d); return; } throw new Error("socket is not open"); }
    this._tx(d);
  };
  WS.prototype.close = function () {
    this.readyState = 2;
    if (this._id) request("ws.close", { id: this._id }).catch(function () {});
  };
  WS.CONNECTING = 0; WS.OPEN = 1; WS.CLOSING = 2; WS.CLOSED = 3;
  window.WebSocket = WS;

  var onSocket = function (e) {
    var s = sockets[e.id];
    if (!s) return;
    if (e.ev === "open") { s.readyState = 1; if (s.onopen) s.onopen({ type: "open" }); }
    else if (e.ev === "message") { if (s.onmessage) s.onmessage({ data: e.binary ? unb64(e.data).buffer : e.data }); }
    else if (e.ev === "error") { if (s.onerror) s.onerror({ type: "error" }); }
    else if (e.ev === "close") { s.readyState = 3; delete sockets[e.id]; if (s.onclose) s.onclose({ type: "close", code: e.code || 1006 }); }
  };

  // The host calls this (WebView: injected script; iframe: a message listener below).
  window.__decillionReceive = function (raw) {
    var m;
    try { m = JSON.parse(raw); } catch (e) { return; }
    if (m.k === "res") {
      var p = pending[m.id]; if (!p) return; delete pending[m.id];
      if (m.ok) p.resolve(m.v); else p.reject(new Error(m.e || "failed"));
    } else if (m.k === "ev") {
      if (m.n === "ws") onSocket(m.d);
    } else if (m.k === "req") {
      var fn = impl && impl[m.m];
      if (typeof fn !== "function") { send({ k: "res", id: m.id, ok: false, e: "no such method: " + m.m }); return; }
      Promise.resolve().then(function () { return fn.call(impl, m.p || {}); }).then(
        function (v) { send({ k: "res", id: m.id, ok: true, v: v === undefined ? null : v }); },
        function (err) { send({ k: "res", id: m.id, ok: false, e: String(err && err.message ? err.message : err) }); }
      );
    }
  };
  window.addEventListener("message", function (e) {
    if (e.source === window.parent && typeof e.data === "string") window.__decillionReceive(e.data);
  });

  window.Decillion = Object.freeze({
    register: function (i) { impl = i; },
    // A plugin that is not ready when its script ends (a compiled core still loading) hands in a promise; ready waits for it.
    pending: function (p) { startup.push(p); },
    emit: function (n, d) { send({ k: "ev", n: n, d: d }); },
    allow: function (url) { return request("host.allow", { url: url }); },
    store: Object.freeze({
      get: function (key) { return request("store.get", { key: key }); },
      set: function (key, value) { return request("store.set", { key: key, value: value }); },
      del: function (key) { return request("store.del", { key: key }); }
    }),
    // The compiled core this plugin's manifest names (manifest.wasm), pulled from the host in pieces; resolves to its bytes.
    asset: function (name) {
      return request("asset.meta", { name: name }).then(function (m) {
        var out = new Uint8Array(m.size), pos = 0;
        var next = function (i) {
          if (i >= m.chunks) return out;
          return request("asset.chunk", { name: name, index: i }).then(function (c) { var u = unb64(c); out.set(u, pos); pos += u.length; return next(i + 1); });
        };
        return next(0);
      });
    },
    b64: b64, unb64: unb64
  });
  window.__decillionReady = function () {
    Promise.all(startup).then(function () { send({ k: "ev", n: "ready" }); }, function (e) { send({ k: "ev", n: "error", d: String(e && e.message ? e.message : e) }); });
  };
})();
