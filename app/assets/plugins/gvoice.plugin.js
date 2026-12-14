/* Google Voice text messages, on the device. Protocol notes (endpoints, protobuf field numbers, headers, the SAPISIDHASH scheme) were
 * learned from reading mautrix-gvoice v0.2611.0 (AGPL-3.0); no code is copied, this is an independent client.
 * NOT verified against a live Google account. Google forbids unofficial clients; the web client's own anti-abuse check ("Waa", a
 * BotGuard attestation that needs Google's script run in a browser) is NOT done, so sending may be refused or rate limited.
 * Runs only where the host can send Cookie, Origin and Referer headers (the phone apps). */
(function () {
  "use strict";
  var ORIGIN = "https://voice.google.com";
  var API = "https://clients6.google.com/voice/v1/voiceclient";
  var KEY = "AIzaSyDTYc1N4xiODyrQYK0Kl6g_y279LjYkrBg";
  var UA = "Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/128.0.0.0 Safari/537.36";
  var CLIENT_VERSION = "665865172";
  var CLIENT_DETAILS = "appVersion=5.0+%28X11%29&platform=Linux+x86_64&userAgent=" + encodeURIComponent(UA).replace(/%20/g, "+");
  var LOGIN_STEP = {
    "process_id": "",
    "step_id": "cookies",
    "type": "cookies",
    "instructions": "Sign in to Google in the window that opens, with the account that has your Google Voice number. The app reads the session from the page; nothing is typed here.",
    "cookies": {
      "url": "https://voice.google.com/signup",
      "fields": [
        {
          "id": "OSID",
          "required": false,
          "sources": [
            {
              "type": "cookie",
              "name": "OSID",
              "cookie_domain": "voice.google.com"
            }
          ]
        },
        {
          "id": "COMPASS",
          "required": false,
          "sources": [
            {
              "type": "cookie",
              "name": "COMPASS",
              "cookie_domain": "clients6.google.com"
            }
          ]
        },
        {
          "id": "SID",
          "required": true,
          "sources": [
            {
              "type": "cookie",
              "name": "SID",
              "cookie_domain": ".google.com"
            }
          ]
        },
        {
          "id": "HSID",
          "required": true,
          "sources": [
            {
              "type": "cookie",
              "name": "HSID",
              "cookie_domain": ".google.com"
            }
          ]
        },
        {
          "id": "SSID",
          "required": true,
          "sources": [
            {
              "type": "cookie",
              "name": "SSID",
              "cookie_domain": ".google.com"
            }
          ]
        },
        {
          "id": "APISID",
          "required": true,
          "sources": [
            {
              "type": "cookie",
              "name": "APISID",
              "cookie_domain": ".google.com"
            }
          ]
        },
        {
          "id": "SAPISID",
          "required": true,
          "sources": [
            {
              "type": "cookie",
              "name": "SAPISID",
              "cookie_domain": ".google.com"
            }
          ]
        },
        {
          "id": "__Secure-1PSIDTS",
          "required": false,
          "sources": [
            {
              "type": "cookie",
              "name": "__Secure-1PSIDTS",
              "cookie_domain": ".google.com"
            }
          ]
        }
      ]
    }
  };
  var S = null;                  // { cookies: {name: value}, number, sync }
  var chats = {}, seen = {}, timer = null, polling = false, bad = false, versionToken = "";

  // ---- SHA-1 (SAPISIDHASH is "SAPISIDHASH <unix seconds>_<sha1 hex of 'seconds sapisid origin'>") ----
  function sha1hex(str) {
    var bytes = unescape(encodeURIComponent(str)).split("").map(function (c) { return c.charCodeAt(0); });
    var l = bytes.length, h = [0x67452301, 0xEFCDAB89, 0x98BADCFE, 0x10325476, 0xC3D2E1F0], i, j, w = new Array(80);
    bytes.push(0x80); while (bytes.length % 64 !== 56) bytes.push(0);
    var bits = l * 8; for (i = 7; i >= 0; i--) bytes.push(i > 3 ? 0 : (bits >>> (i * 8)) & 255);
    var rol = function (n, s) { return (n << s) | (n >>> (32 - s)); };
    for (i = 0; i < bytes.length; i += 64) {
      for (j = 0; j < 16; j++) w[j] = (bytes[i + 4 * j] << 24) | (bytes[i + 4 * j + 1] << 16) | (bytes[i + 4 * j + 2] << 8) | bytes[i + 4 * j + 3];
      for (j = 16; j < 80; j++) w[j] = rol(w[j - 3] ^ w[j - 8] ^ w[j - 14] ^ w[j - 16], 1);
      var a = h[0], b = h[1], c = h[2], d = h[3], e = h[4];
      for (j = 0; j < 80; j++) {
        var f, k;
        if (j < 20) { f = (b & c) | (~b & d); k = 0x5A827999; } else if (j < 40) { f = b ^ c ^ d; k = 0x6ED9EBA1; } else if (j < 60) { f = (b & c) | (b & d) | (c & d); k = 0x8F1BBCDC; } else { f = b ^ c ^ d; k = 0xCA62C1D6; }
        var t = (rol(a, 5) + f + e + k + w[j]) | 0; e = d; d = c; c = rol(b, 30); b = a; a = t;
      }
      h[0] = (h[0] + a) | 0; h[1] = (h[1] + b) | 0; h[2] = (h[2] + c) | 0; h[3] = (h[3] + d) | 0; h[4] = (h[4] + e) | 0;
    }
    return h.map(function (x) { return ("00000000" + (x >>> 0).toString(16)).slice(-8); }).join("");
  }
  function sapisidHash() { var ts = Math.floor(Date.now() / 1000); return "SAPISIDHASH " + ts + "_" + sha1hex(ts + " " + S.cookies.SAPISID + " " + ORIGIN); }
  function cookieHeader() { return Object.keys(S.cookies).map(function (k) { return k + "=" + S.cookies[k]; }).join("; "); }

  // ---- protobuf wire format (just enough to read responses) ----
  function readMsg(u8) {
    var out = {}, p = 0;
    function varint() { var r = 0, m = 1, b; do { b = u8[p++]; r += (b & 127) * m; m *= 128; } while (b & 128 && p < u8.length + 1); return r; }
    while (p < u8.length) {
      var key = varint(), n = Math.floor(key / 8), t = key % 8, v;
      if (t === 0) v = varint();
      else if (t === 2) { var len = varint(); v = u8.subarray(p, p + len); p += len; }
      else if (t === 5) { v = u8.subarray(p, p + 4); p += 4; }
      else if (t === 1) { v = u8.subarray(p, p + 8); p += 8; }
      else throw new Error("unreadable response from Google Voice");
      (out[n] || (out[n] = [])).push(v);
    }
    return out;
  }
  function str(u8) { try { return decodeURIComponent(escape(String.fromCharCode.apply(null, Array.prototype.slice.call(u8)))); } catch (e) { return String.fromCharCode.apply(null, Array.prototype.slice.call(u8)); } }
  function one(m, n) { return m[n] ? m[n][0] : undefined; }
  function sOf(m, n) { var v = one(m, n); return v ? str(v) : ""; }
  function many(m, n) { return (m[n] || []).map(readMsg); }
  function contactOf(u8) { var c = readMsg(u8); return { name: sOf(c, 1), phone: sOf(c, 2) }; }

  // ---- requests: bodies are "pblite" (a JSON array, field N at index N-1); answers are protobuf bytes ----
  function post(path, body) {
    var h = { "content-type": "application/json+protobuf", accept: "*/*", "accept-language": "en-US,en;q=0.5", cookie: cookieHeader(), authorization: sapisidHash(),
      origin: ORIGIN, referer: ORIGIN + "/", "user-agent": UA, "x-goog-authuser": "0", "x-client-version": CLIENT_VERSION, "x-clientdetails": CLIENT_DETAILS,
      "x-javascript-user-agent": "google-api-javascript-client/1.1.0", "x-requested-with": "XML" + "HttpRequest", "x-goog-encode-response-if-executable": "base64" };
    return fetch(API + path + "?key=" + KEY + "&alt=proto", { method: "POST", headers: h, body: JSON.stringify(body) }).then(function (res) {
      return res.arrayBuffer().then(function (buf) {
        if (res.status >= 300) {
          var e = new Error("Google Voice answered " + res.status); e.status = res.status;
          if (res.status === 401 || res.status === 403) { e.auth = true; if (!bad) { bad = true; Decillion.emit("status", { state: "error", reason: "Google signed this device out. Connect Google Voice again." }); } }
          throw e;
        }
        return unwrap(res, new Uint8Array(buf));
      });
    });
  }
  function unwrap(res, u8) {
    var ct = (res.headers.get("content-type") || "").split(";")[0].trim(), safe = (res.headers.get("x-goog-safety-content-type") || "").split(";")[0].trim();
    if (ct === "text/plain") {
      // "<length in UTF-16 units>\n<text>": the text is the base64 of the protobuf
      var txt = String.fromCharCode.apply(null, Array.prototype.slice.call(u8)), nl = txt.indexOf("\n"), n = parseInt(txt.slice(0, nl), 10);
      txt = txt.slice(nl + 1, nl + 1 + n);
      if (safe === "application/x-protobuf") return Decillion.unb64(txt);
      throw new Error("Google Voice answered in a format this app does not read (" + (safe || ct) + ").");
    }
    return u8;
  }

  // ---- shaping ----
  var OUT = { 7: 1, 11: 1, 14: 1 };
  function toMessage(m, chat) {
    var type = one(m, 5) || 0, text = sOf(m, 10), kind = "text", mms = m[15] ? readMsg(m[15][0]) : null;
    if (mms) { var mt = sOf(mms, 1); text = text || mt; (mms[3] || []).forEach(function (a) { var at = readMsg(a), mime = sOf(at, 1); kind = /^image\//.test(mime) ? "image" : "file"; text = text || "[" + (kind === "image" ? "photo" : "attachment") + "]"; }); }
    if (type === 2) text = "[voicemail] " + (m[7] ? sOf(readMsg(m[7][0]), 1) : "");
    else if (type === 0) text = "[missed call]";
    else if (type === 1) text = "[incoming call]";
    else if (type === 7) text = "[outgoing call]";
    else if (type === 4) text = "[recorded call]";
    var mine = !!OUT[type], ct = m[4] ? contactOf(m[4][0]) : { name: "", phone: "" };
    return { id: sOf(m, 1), chat_id: chat, sender: { id: mine ? "me" : ct.phone || chat, name: mine ? "Me" : ct.name || ct.phone || "Unknown", me: mine }, kind: kind, body: text.trim(), ts: one(m, 2) || 0 };
  }
  function toChat(t) {
    var id = sOf(t, 1), contacts = (t[5] || []).map(contactOf), msgs = (t[3] || []).map(readMsg).map(function (m) { return toMessage(m, id); }).sort(function (a, b) { return a.ts - b.ts; });
    var phones = (t[9] || []).map(str);
    var others = contacts.filter(function (c) { return c.phone !== S.number; });
    var title = others.map(function (c) { return c.name || c.phone; }).filter(Boolean).join(", ") || phones.join(", ") || "Google Voice";
    var last = msgs[msgs.length - 1];
    var v = { id: id, title: title, kind: others.length > 1 ? "group" : "dm", unread: one(t, 2) === 0 || !t[2] ? 1 : 0, activity_at: last ? last.ts : 0, last: last, _phones: phones.length ? phones : others.map(function (c) { return c.phone; }) };
    if (v.unread && last && last.sender.me) v.unread = 0;
    chats[id] = v;
    return v;
  }
  function view(c) { return { id: c.id, title: c.title, kind: c.kind, unread: c.unread, activity_at: c.activity_at, last: c.last }; }
  function listThreads(token, version) {
    return post("/api2thread/list", [1, version ? 10 : 20, 15, token || "", version || "", [null, 1, 1]]).then(function (u8) {
      var r = readMsg(u8);
      return { threads: (r[1] || []).map(readMsg), next: sOf(r, 2), version: sOf(r, 3) };
    });
  }
  function absorb(threads) {
    return threads.map(function (t) {
      var id = sOf(t, 1), had = chats[id], v = toChat(t);
      if (v.last && v.last.id && !seen[v.last.id]) { seen[v.last.id] = 1; if (had) Decillion.emit("message", { chat: v.id, message: v.last }); }
      return v;
    });
  }
  function poll() {
    if (polling || !S) return;
    polling = true;
    listThreads("", versionToken).then(function (r) {
      if (r.version) versionToken = r.version;
      absorb(r.threads).forEach(function (c) { Decillion.emit("chat", { chat: view(c) }); });
      Decillion.emit("status", { state: "connected" });
    }).catch(function (e) { if (!e.auth) Decillion.emit("status", { state: "reconnecting", reason: e.message }); }).then(function () { polling = false; });
  }
  function account() {
    return post("/account/get", [null, 1]).then(function (u8) { var a = one(readMsg(u8), 1); return a ? readMsg(a) : {}; });
  }

  Decillion.register({
    loginStart: function () { return LOGIN_STEP; },
    loginStep: function (p) {
      var d = p.data || {}, cookies = {};
      Object.keys(d).forEach(function (k) { if (d[k]) cookies[k] = String(d[k]); });
      if (!cookies.SAPISID || !cookies.SID) return { bad_input: "The sign-in did not include Google's session cookies. Sign in again." };
      S = { cookies: cookies, number: "", sync: "" };
      bad = false;
      return account().then(function (a) {
        S.number = sOf(a, 1);
        if (!S.number) return { bad_input: "This Google account has no Google Voice number. Set one up at voice.google.com, or sign in with the account that has it." };
        Decillion.emit("session", { session: S });
        return { process_id: "", step_id: "done", type: "complete", login_id: S.number };
      }).catch(function (e) { if (e.auth) return { bad_input: "Google did not accept that sign-in." }; throw e; });
    },
    loginCancel: function () { S = null; },
    connect: function (p) {
      if (p.session) S = p.session;
      if (!S) throw new Error("Not signed in.");
      bad = false;
      return account().then(function () { Decillion.emit("status", { state: "connected" }); timer = setInterval(poll, 20000); });
    },
    disconnect: function () { clearInterval(timer); timer = null; S = null; chats = {}; seen = {}; versionToken = ""; },
    chats: function () {
      return listThreads("", "").then(function (r) { if (r.version) versionToken = r.version; return absorb(r.threads).map(view); });
    },
    history: function (p) {
      var limit = Math.min(p.limit || 40, 100);
      return post("/api2thread/get", [p.chat, limit, p.before || "", [null, 1, 1]]).then(function (u8) {
        var t = one(readMsg(u8), 1); if (!t) return { messages: [] };
        var th = readMsg(t), ms = (th[3] || []).map(readMsg).map(function (m) { return toMessage(m, p.chat); }).sort(function (a, b) { return a.ts - b.ts; });
        return { messages: ms, next: sOf(th, 4) || undefined };
      });
    },
    send: function (p) {
      if (p.media) throw new Error("Sending pictures to Google Voice is not supported on this device yet.");
      if (p.edit_of) throw new Error("Text messages cannot be edited.");
      var txn = Math.floor(Math.random() * 100000000000000);
      var body = []; body[4] = p.text; body[5] = p.chat; body[8] = [txn]; body[10] = ["!"];
      return post("/api2thread/sendsms", body).then(function (u8) { var r = readMsg(u8); var id = sOf(r, 3) || String(txn); seen[id] = 1; return { event_id: id }; });
    },
    "delete": function () { throw new Error("Text messages cannot be deleted from here."); },
    react: function () { throw new Error("Google Voice has no reactions."); },
    read: function (p) {
      var c = chats[p.chat]; if (c) c.unread = 0;
      return post("/thread/updateattributes", [[p.chat, null, null, true], [null, null, null, true], 1]).then(function () { return null; }, function (e) { if (e.auth) throw e; return null; });
    }
  });
})();
