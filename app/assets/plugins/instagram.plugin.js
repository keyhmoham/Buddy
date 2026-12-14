/* Instagram direct messages, on the device, over Meta's web "Lightspeed" interface. SHARED SOURCE: scripts/meta-plugin/meta.template.js; the
 * committed plugins/instagram.plugin.js and plugins/messenger.plugin.js are generated from it by scripts/build-local-plugins.cjs.
 *
 * Protocol facts (the page's config blobs, the GraphQL "LSPlatformGraphQLLightspeedRequest" query, the Lightspeed step language and the
 * stored-procedure argument positions, the task labels and payloads) were learned from reading mautrix-meta v0.2611.0 (AGPL-3.0); no code
 * is copied, this is an independent client.
 *
 * NOT VERIFIED against a live account. It was written without one, and Meta changes this interface without notice. Known limits, in order
 * of how likely they are to matter:
 *  - Reading: the first sync and the polling use the same GraphQL call the web page itself makes (request type 1). That part follows the
 *    bridge's own HTTP path closely. The __dyn / __csr bit-maps the browser adds to each request are not computed (the bridge treats them as
 *    optional).
 *  - Sending, marking read, reacting, deleting, editing and loading older messages are "tasks". The bridge sends tasks only over its
 *    DGW WebSocket, never over HTTP. This plugin posts them as request type 3 through GraphQL. THAT IS A GUESS, and the most likely thing to
 *    fail. There is no live push either: new messages arrive by polling, while the app is open.
 *  - End-to-end encrypted chats (most personal Messenger chats, any Instagram chat the other side started in an encrypted mode) are not
 *    readable: they need a WhatsApp-style key layer this plugin does not have. They are listed, marked, and refuse to send.
 * Meta's terms forbid unofficial clients and an account can be restricted for using one. Runs only where the host can send Cookie, Origin and
 * Referer headers (the phone apps), never in the web build. */
(function () {
  "use strict";
  var CFG = {
    "id": "instagram",
    "name": "Instagram",
    "ig": true,
    "messenger": false,
    "domain": "instagram.com",
    "site": "https://www.instagram.com",
    "page": "https://www.instagram.com/direct/inbox/",
    "graphql": "https://www.instagram.com/api/graphql",
    "docId": "6195354443842040",
    "friendly": "LSPlatformGraphQLLightspeedRequestForIGDQuery",
    "respKey": "lightspeed_web_request_for_igd",
    "loginUrl": "https://www.instagram.com/accounts/login/",
    "waitPattern": "^https://www\\.instagram\\.com/(?:direct/(?:inbox/|t/[0-9]+/)?|accounts/onetap/)?(?:\\?.*)?$",
    "cookies": [
      {
        "id": "sessionid",
        "required": true
      },
      {
        "id": "csrftoken",
        "required": true
      },
      {
        "id": "ds_user_id",
        "required": true
      },
      {
        "id": "rur"
      },
      {
        "id": "shbid"
      },
      {
        "id": "shbts"
      },
      {
        "id": "mid"
      },
      {
        "id": "ig_did"
      }
    ]
  };
  var UA = "Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/141.0.0.0 Safari/537.36";
  var CH = '"Chromium";v="141", "Google Chrome";v="141", "Not-A.Brand";v="99"';
  var ENCRYPTED = { 7: 1, 8: 1, 13: 1, 15: 1, 16: 1 };            // TINCAN_*, ENCRYPTED_OVER_WA_*
  var ONE_TO_ONE = { 1: 1, 7: 1, 10: 1, 13: 1, 15: 1, 24: 1 };
  var NOTE_ENCRYPTED = "End-to-end encrypted chat. It cannot be read or answered from this app yet.";
  var MAX_PER_CHAT = 200;

  var S = null;               // { cookies: {name: value}, ua, me }
  var P = null;               // what the page told us (tokens, ids, sync params)
  var dbs = {};               // database id -> { cursor, sendParams, channel }
  var threads = {}, contacts = {}, members = {}, msgs = {}, attachments = {}, order = {};
  var seen = {}, timer = null, polling = false, bad = false, reqId = 0, taskId = 0, req = 0;

  var LOGIN_STEP = (function () {
    var fields = CFG.cookies.map(function (c) {
      return { id: c.id, required: !!c.required, sources: [{ type: "cookie", name: c.id, cookie_domain: CFG.domain }] };
    });
    fields.push({ id: "user-agent", sources: [{ type: "request_header", name: "User-Agent", request_url_regex: CFG.site }] });
    return {
      process_id: "", step_id: "cookies", type: "cookies",
      instructions: "Sign in to " + CFG.name + " in the window that opens. The app reads the session from the page; nothing is typed here.",
      cookies: { url: CFG.loginUrl, fields: fields, wait_for_url_pattern: CFG.waitPattern, extract_js: "Promise.resolve({\"user-agent\": navigator.userAgent})" }
    };
  })();

  // ── ids are 64-bit: keep them as strings, and write them into payloads without ever passing through a JS number ──
  function str(v) { return v === null || v === undefined ? "" : typeof v === "bigint" ? v.toString() : String(v); }
  function num(v) { return v === null || v === undefined ? 0 : Number(v); }
  function raw(id) { return "\u0001" + String(id) + "\u0002"; }   // a placeholder json() writes as a bare number
  function json(o) { return JSON.stringify(o).replace(/"\\u0001(-?\d+)\\u0002"/g, "$1"); }
  var epochCounter = 0, epochLast = 0;
  function epochId() {
    var t = Date.now();
    if (t === epochLast) epochCounter++; else { epochLast = t; epochCounter = 0; }
    return ((BigInt(t) << 22n) | (BigInt(epochCounter) << 12n) | 42n).toString();
  }
  function otid() { return epochId(); }

  // ── cookies and headers ──
  function cookieHeader() { return Object.keys(S.cookies).map(function (k) { return k + "=" + S.cookies[k]; }).join("; "); }
  function headers(doc, extra) {
    var h = {
      accept: doc ? "text/html,application/xhtml+xml,application/xml;q=0.9,image/avif,image/webp,image/apng,*/*;q=0.8,application/signed-exchange;v=b3;q=0.7" : "*/*",
      "accept-language": "en-US,en;q=0.9", dpr: "1", "user-agent": S.ua || UA, "sec-ch-ua": CH, "sec-ch-ua-platform": '"Linux"', "sec-ch-ua-mobile": "?0",
      "sec-ch-ua-model": '""', "sec-ch-ua-platform-version": '""', "sec-ch-prefers-color-scheme": "light", cookie: cookieHeader(), "x-asbd-id": "359341"
    };
    if (doc) { h["sec-fetch-dest"] = "document"; h["sec-fetch-mode"] = "navigate"; h["sec-fetch-site"] = "none"; h["sec-fetch-user"] = "?1"; h["upgrade-insecure-requests"] = "1"; }
    else {
      h.origin = CFG.site; h.referer = CFG.page; h["sec-fetch-dest"] = "empty"; h["sec-fetch-mode"] = "cors"; h["sec-fetch-site"] = "same-origin";
      if (P && P.lsd) h["x-fb-lsd"] = P.lsd;
      if (CFG.ig) {
        if (S.cookies.csrftoken) h["x-csrftoken"] = S.cookies.csrftoken;
        if (S.cookies.mid) h["x-mid"] = S.cookies.mid;
        if (P && P.appId) h["x-ig-app-id"] = P.appId;
        h["x-ig-www-claim"] = "0"; h["x-ig-max-touch-points"] = "0";
      }
    }
    Object.keys(extra || {}).forEach(function (k) { h[k] = extra[k]; });
    return h;
  }
  function failAuth(why) {
    if (!bad) { bad = true; Decillion.emit("status", { state: "failed", reason: why || (CFG.name + " signed this device out. Connect " + CFG.name + " again.") }); }
  }
  function get(url, doc) {
    return fetch(url, { method: "GET", headers: headers(doc) }).then(function (res) {
      return res.text().then(function (t) {
        if (res.status === 401 || res.status === 403) { var e = new Error(CFG.name + " answered " + res.status); e.auth = true; throw e; }
        if (res.status >= 300) throw new Error(CFG.name + " answered " + res.status);
        return t;
      });
    });
  }

  // ── the page: every value the web client reads from the inbox page's embedded config ──
  function jsonAt(text, i) {          // the JSON value that starts at text[i] ({ or [), or null
    var open = text[i], close = open === "{" ? "}" : "]", depth = 0, inStr = false, esc = false;
    for (var j = i; j < text.length; j++) {
      var c = text[j];
      if (inStr) { if (esc) esc = false; else if (c === "\\") esc = true; else if (c === '"') inStr = false; continue; }
      if (c === '"') inStr = true;
      else if (c === open) depth++;
      else if (c === close && --depth === 0) { try { return JSON.parse(text.slice(i, j + 1)); } catch (e) { return null; } }
    }
    return null;
  }
  function define(html, name) {       // ["Name",[],{...},123] -> {...}
    var m = new RegExp('\\["' + name + '",\\[[^\\]]*\\],\\{').exec(html);
    return m ? jsonAt(html, m.index + m[0].length - 1) : null;
  }
  function parsePage(html) {
    var user = define(html, "CurrentUserInitialData") || {}, site = define(html, "SiteData") || {}, viewer = define(html, "PolarisViewer") || {};
    var dtsg = define(html, "DTSGInitData") || define(html, "DTSGInitialData") || {};
    var sync = define(html, "LSPlatformMessengerSyncParams") || {};
    var dev = define(html, "MqttWebDeviceID") || {}, igd = define(html, "IGDMqttWebDeviceID") || {};
    var eq = /id="__eqmc"[^>]*>([^<]+)</.exec(html), eqmc = null, ajax = {};
    try { eqmc = eq ? JSON.parse(eq[1]) : null; } catch (e) { eqmc = null; }
    if (eqmc && eqmc.u) { var q = String(eqmc.u).split("?")[1] || ""; q.split("&").forEach(function (kv) { var p = kv.split("="); ajax[p[0]] = decodeURIComponent(p[1] || ""); }); }
    var ver = /__d\("LSVersion"[\s\S]{0,300}?exports="(\d+)"/.exec(html);
    var preload = /adp_LSPlatformGraphQLLightspeedRequest[\s\S]{0,4000}?\\"version\\":(\d+)/.exec(html);
    return {
      me: str(user.USER_ID || (viewer && viewer.id) || ""), name: user.NAME || "", appId: str(user.APP_ID || ""),
      lsd: (define(html, "LSD") || {}).token || "", dtsg: dtsg.token || (eqmc && eqmc.f) || "", jazoest: ajax.jazoest || "", cometReq: ajax.__comet_req || "",
      deviceId: dev.clientID || igd.clientId || "", sync: sync, version: ver ? ver[1] : preload ? preload[1] : "",
      site: { rev: str(site.__spin_r || ""), b: site.__spin_b || "", t: str(site.__spin_t || ""), hs: site.haste_session || "", hsi: site.hsi || "", pr: site.pr || 1 },
      ccg: (define(html, "WebConnectionClassServerGuess") || {}).connectionClass || "", session: Math.random().toString(36).slice(2, 8) + ":" + Math.random().toString(36).slice(2, 8) + ":" + Math.random().toString(36).slice(2, 8)
    };
  }
  function loadPage() {
    return get(CFG.page, true).then(function (html) {
      var p = parsePage(html);
      if (!p.me || p.me === "0") { var e = new Error(CFG.name + " did not recognise the session."); e.auth = true; throw e; }
      if (!p.lsd || !p.dtsg || !p.deviceId) throw new Error(CFG.name + "'s page did not have the values this app needs (its layout may have changed).");
      if (CFG.messenger && !p.version) return findVersion(html).then(function (v) { p.version = v; return p; });
      return p;
    });
  }
  function findVersion(html) {           // Messenger keeps the Lightspeed version in a script module; look through the page's scripts
    var urls = [], re = /<(?:script|link)[^>]+(?:src|href)="(https:\/\/[^"]+\.js[^"]*)"/g, m;
    while ((m = re.exec(html)) && urls.length < 14) if (urls.indexOf(m[1]) < 0) urls.push(m[1]);
    var i = 0;
    function next() {
      if (i >= urls.length) return Promise.resolve("");
      return fetch(urls[i++], { method: "GET", headers: { "user-agent": S.ua || UA, accept: "*/*" } }).then(function (r) { return r.text(); }).then(function (t) {
        var v = /__d\("LSVersion"[\s\S]{0,300}?exports="(\d+)"/.exec(t); return v ? v[1] : next();
      }, next);
    }
    return next();
  }

  // ── the Lightspeed request ──
  function form(fields) { return Object.keys(fields).filter(function (k) { return fields[k] !== undefined && fields[k] !== ""; }).map(function (k) { return encodeURIComponent(k) + "=" + encodeURIComponent(fields[k]); }).join("&"); }
  function lsRequest(type, payload) {
    var vars = json({ deviceId: P.deviceId, includeChatVisibility: false, requestId: reqId++, requestPayload: payload, requestType: type });
    var f = {
      av: undefined, __user: P.me, __a: "1", __req: (++req).toString(36), __hs: P.site.hs, dpr: String(P.site.pr), __ccg: P.ccg, __rev: P.site.rev, __s: P.session,
      __hsi: P.site.hsi, __comet_req: P.cometReq, fb_dtsg: P.dtsg, jazoest: P.jazoest, lsd: P.lsd, __spin_r: P.site.rev, __spin_b: P.site.b, __spin_t: P.site.t,
      fb_api_caller_class: "RelayModern", fb_api_req_friendly_name: CFG.friendly, variables: vars, server_timestamps: "true", doc_id: CFG.docId
    };
    if (CFG.ig) { f.__d = "www"; f.__jssesw = "1"; } else f.__aaid = "0";
    return fetch(CFG.graphql, { method: "POST", headers: headers(false, { "content-type": "application/x-www-form-urlencoded", "x-fb-friendly-name": CFG.friendly }), body: form(f) }).then(function (res) {
      return res.text().then(function (t) {
        if (res.status === 401 || res.status === 403) { var e = new Error(CFG.name + " answered " + res.status); e.auth = true; throw e; }
        if (res.status >= 300) throw new Error(CFG.name + " answered " + res.status);
        var body = t.replace(/^for \(;;\);/, "").trim(), j;
        try { j = JSON.parse(body); } catch (e2) { throw new Error(CFG.name + " answered something that is not JSON."); }
        if (j.error && !j.data) {
          var er = new Error(CFG.name + " refused the request: " + (j.errorSummary || j.errorDescription || j.error));
          if (j.error === 1357001 || j.error === 190) er.auth = true;
          throw er;
        }
        var d = j.data || {}, r = d[CFG.respKey] || (d.viewer && d.viewer.lightspeed_web_request) || null;
        if (!r || !r.payload) throw new Error(CFG.name + " answered without a Lightspeed payload.");
        var deps = {}; (r.dependencies || []).forEach(function (x) { if (x && x.name && x.value) deps[x.name] = x.value.__dr; });
        return interpret(JSON.parse(r.payload).step, deps);
      });
    });
  }

  // ── the Lightspeed step language: the few step types the bridge's decoder handles; anything else is skipped as it is there ──
  function interpret(steps, deps) {
    var refs = {}, out = {};
    function dec(s) {
      if (!Array.isArray(s)) return s;
      var t = s[0], a = s.slice(1), v;
      switch (t) {
        case 1: a.forEach(function (b) { if (Array.isArray(b)) dec(b); }); return undefined;                     // BLOCK
        case 2: return refs[a[0]] === undefined ? 0 : refs[a[0]];                                                // LOAD
        case 3: refs[a[0]] = dec(a[1]); return undefined;                                                        // STORE
        case 4:                                                                                                   // STORE_ARRAY
          if (typeof a[0] !== "number" || typeof a[1] !== "number") return undefined;
          if (a.length === 3 && Array.isArray(a[2]) && a[2].length === 4 && a[2][0] === 5 && a[2][1] === "hasPollAttachmentNewerThan") { refs[a[0]] = 0n; return undefined; }
          refs[a[0]] = BigInt(a[1]); dec(s.slice(2)); return undefined;
        case 5:                                                                                                   // CALL_STORED_PROCEDURE
          if (typeof a[0] !== "string") return undefined;
          var field = deps[a[0]]; if (!field) return undefined;
          (out[field] || (out[field] = [])).push(a.slice(1).map(dec));
          return undefined;
        case 9: return null;                                                                                      // UNDEFINED
        case 19: try { return BigInt(a[0]); } catch (e) { return 0; }                                            // I64_FROM_STRING
        case 23:                                                                                                  // IF
          v = dec(a[0]); if (typeof v !== "bigint") return undefined;
          if (v > 0n) dec(a[1]); else if (a.length >= 3 && a[2] != null) dec(a[2]);
          return undefined;
        case 26: v = dec(a[0]); return typeof v === "bigint" ? v : undefined;                                    // NOT (as the bridge: it returns the value)
        case 30: { var x = dec(a[0]), y = dec(a[1]); return typeof x === "bigint" && typeof y === "bigint" ? x === y : undefined; } // I64_EQUAL
        case 60: return BigInt(Date.now());                                                                       // CURRENT_TIME
        case 69: { var p = dec(a[0]), q = dec(a[1]); return typeof p === "bigint" && typeof q === "bigint" ? p + q : undefined; } // I64_ADD
        case 50: return [];                                                                                       // ARRAY_CREATE
        case 51: { var arr = dec(a[0]); return Array.isArray(arr) ? arr.concat([dec(a[1])]) : undefined; }       // ARRAY_APPEND
        case 52: { var ar2 = dec(a[0]); return Array.isArray(ar2) ? ar2.length : undefined; }                    // ARRAY_GET_SIZE
        case 53: return {};                                                                                       // MAP_CREATE
        case 55: { var mp = dec(a[0]); if (mp && typeof mp === "object") mp[String(dec(a[1]))] = dec(a[2]); return undefined; } // MAP_SET
        default: return undefined;
      }
    }
    dec(steps);
    return out;
  }

  // ── applying the tables (positions are the stored procedures' argument indexes; they drift when Meta changes the interface) ──
  function at(r, i) { var v = r[i]; return v === undefined ? null : v; }
  function applyTables(t, announce) {
    var touched = {};
    (t.LSDeleteThenInsertContact || []).forEach(function (r) { contacts[str(r[0])] = { name: at(r, 9) || at(r, 41) || at(r, 43) || "", user: at(r, 43) || "" }; });
    (t.LSVerifyContactRowExists || []).forEach(function (r) { var id = str(r[0]); if (!contacts[id] || !contacts[id].name) contacts[id] = { name: at(r, 3) || at(r, 21) || "", user: "" }; });
    (t.LSAddParticipantIdToGroupThread || []).forEach(function (r) { var k = str(r[0]); (members[k] || (members[k] = {}))[str(r[1])] = 1; touched[k] = 1; });
    (t.LSDeleteThenInsertThread || []).forEach(function (r) { upsertThread(str(r[7]), { ts: num(r[0]), snippet: at(r, 2) || "", name: at(r, 3) || "", type: num(r[9]), folder: at(r, 10) || "", unread: num(r[89]) }); touched[str(r[7])] = 1; });
    (t.LSUpdateOrInsertThread || []).forEach(function (r) { upsertThread(str(r[7]), { ts: num(r[0]), snippet: at(r, 2) || "", name: at(r, 3) || "", type: num(r[9]), folder: at(r, 10) || "" }); touched[str(r[7])] = 1; });
    [t.LSInsertAttachment, t.LSInsertBlobAttachment, t.LSInsertXmaAttachment].forEach(function (list, kind) {
      (list || []).forEach(function (r) {
        var th = str(kind === 0 ? r[32] : kind === 1 ? r[27] : r[25]), id = str(kind === 0 ? r[37] : kind === 1 ? r[32] : r[30]), ty = num(kind === 0 ? r[34] : kind === 1 ? r[29] : r[27]);
        var name = kind === 0 ? at(r, 1) : kind === 1 ? at(r, 0) : at(r, 1);
        if (id) (attachments[id] || (attachments[id] = [])).push({ type: ty, name: name || "" });
      });
    });
    [t.LSInsertMessage, t.LSUpsertMessage, t.LSDeleteThenInsertMessage].forEach(function (list) {
      (list || []).forEach(function (r) {
        var th = str(r[3]), id = str(r[8]); if (!th || !id) return;
        var m = { id: id, thread: th, text: at(r, 0) || "", ts: num(r[5]), sender: str(r[10]), sticker: num(r[11]) > 0, unsent: r[17] === true || r[17] === 1n || r[17] === 1, reply: at(r, 23) || "", admin: r[12] === true };
        var list2 = msgs[th] || (msgs[th] = []), i = list2.findIndex(function (x) { return x.id === id; });
        if (i >= 0) { m.reactions = list2[i].reactions; list2[i] = m; } else { list2.push(m); list2.sort(function (a, b) { return a.ts - b.ts; }); if (list2.length > MAX_PER_CHAT) list2.shift(); }
        touched[th] = 1;
        if (announce && !seen[id]) { seen[id] = 1; var th2 = threads[th]; if (th2) { var c = view(th); Decillion.emit("message", { chat: th, message: toMessage(m) }); if (c) Decillion.emit("chat", { chat: c }); } }
        else seen[id] = 1;
      });
    });
    (t.LSDeleteMessage || []).forEach(function (r) { var th = str(r[0]), l = msgs[th]; if (l) msgs[th] = l.filter(function (x) { return x.id !== str(r[1]); }); touched[th] = 1; });
    [t.LSUpsertReaction].forEach(function (list) {
      (list || []).forEach(function (r) { var l = msgs[str(r[0])], m = l && l.find(function (x) { return x.id === str(r[2]); }); if (m) { (m.reactions || (m.reactions = {}))[str(r[3])] = at(r, 4) || ""; touched[str(r[0])] = 1; } });
    });
    (t.LSDeleteReaction || []).forEach(function (r) { var l = msgs[str(r[0])], m = l && l.find(function (x) { return x.id === str(r[1]); }); if (m && m.reactions) delete m.reactions[str(r[2])]; });
    (t.LSMarkThreadRead || []).forEach(function (r) { var th = threads[str(r[1])]; if (th) th.unread = 0; });
    (t.LSExecuteFirstBlockForSyncTransactionV4 || []).forEach(function (r) {
      var db = str(r[0]); dbs[db] = { cursor: at(r, 3) || null, sendParams: r[6] === true, channel: num(r[9]) || (dbs[db] && dbs[db].channel) || 1, status: num(r[5]) };
    });
    return touched;
  }
  function upsertThread(key, v) {
    if (!key) return;
    var old = threads[key] || {};
    threads[key] = { key: key, ts: v.ts || old.ts || 0, snippet: v.snippet || old.snippet || "", name: v.name || old.name || "", type: v.type || old.type || 0, folder: v.folder || old.folder || "", unread: v.unread !== undefined ? v.unread : old.unread || 0 };
  }
  function nameOf(id) { if (S && id === S.me) return "Me"; var c = contacts[id]; return c ? c.name || c.user || id : id; }
  function toMessage(m) {
    var at2 = attachments[m.id] || [], kind = "text", body = m.text;
    if (m.unsent) return { id: m.id, chat_id: m.thread, sender: { id: m.sender, name: nameOf(m.sender), me: m.sender === S.me }, kind: "text", body: "", ts: m.ts, redacted: true };
    if (m.sticker) { kind = "image"; body = body || "[sticker]"; }
    else if (at2.length) {
      var a = at2[0], label = a.type === 2 || a.type === 3 || a.type === 8 ? "[photo]" : a.type === 4 || a.type === 9 ? "[video]" : a.type === 5 || a.type === 12 ? "[voice message]" : a.type === 6 ? "[file" + (a.name ? ": " + a.name : "") + "]" : "[attachment]";
      kind = a.type === 2 || a.type === 3 || a.type === 8 ? "image" : a.type === 6 || a.type === 4 || a.type === 9 ? "file" : "text";
      body = body ? body : label;
    }
    var out = { id: m.id, chat_id: m.thread, sender: { id: m.sender, name: nameOf(m.sender), me: m.sender === S.me }, kind: kind, body: body, ts: m.ts };
    if (m.reply) out.reply_to = m.reply;
    var rx = {};
    Object.keys(m.reactions || {}).forEach(function (actor) { var k = m.reactions[actor], e = rx[k] || (rx[k] = { key: k, count: 0, mine: false }); e.count++; if (actor === S.me) e.mine = true; });
    if (Object.keys(rx).length) out.reactions = Object.keys(rx).map(function (k) { return rx[k]; });
    return out;
  }
  function title(th) {
    if (th.name) return th.name;
    var names = Object.keys(members[th.key] || {}).filter(function (id) { return id !== S.me; }).map(nameOf).filter(Boolean);
    return names.join(", ") || CFG.name + " chat";
  }
  function view(key) {
    var th = threads[key]; if (!th) return null;
    var l = msgs[key], last = l && l.length ? toMessage(l[l.length - 1]) : undefined;
    if (!last && ENCRYPTED[th.type]) last = { id: "e2ee-" + key, chat_id: key, sender: { id: "", name: "", me: false }, kind: "notice", body: NOTE_ENCRYPTED, ts: th.ts };
    if (!last && th.snippet) last = { id: "snip-" + key, chat_id: key, sender: { id: "", name: "", me: false }, kind: "text", body: th.snippet, ts: th.ts };
    var v = { id: key, title: title(th), kind: ONE_TO_ONE[th.type] ? "dm" : "group", unread: th.unread || 0, activity_at: th.ts || (last && last.ts) || 0, last: last };
    if (/spam|other|pending|requests/i.test(th.folder)) v.request = true;
    return v;
  }
  function encrypted(key) { var th = threads[key]; return !!(th && ENCRYPTED[th.type]); }

  // ── syncing: database 1 (threads and recent messages), 2 and 95 (contacts) through the same GraphQL call the page makes ──
  function syncVars(db) {
    var d = dbs[db], v = { database: Number(db), epoch_id: 0, last_applied_cursor: d.cursor };
    if (d.sendParams) v.sync_params = d.channel === 2 ? P.sync.contact : d.channel === 3 ? P.sync.e2ee : P.sync.mailbox;
    if (CFG.messenger && P.version) v.version = Number(P.version);
    return json(v);
  }
  function syncDb(db, announce, depth) {
    return lsRequest(1, syncVars(db)).then(function (t) {
      var prev = dbs[db].cursor;
      applyTables(t, announce);
      var d = dbs[db];
      if (depth < 2 && d.cursor && d.cursor !== prev && d.cursor !== "dummy_cursor" && Number(db) === 1 && d.status === 3) return syncDb(db, announce, depth + 1);
      return t;
    });
  }
  function firstSync() {
    dbs = { 1: { cursor: null, sendParams: true, channel: 1 }, 2: { cursor: null, sendParams: true, channel: 2 }, 95: { cursor: null, sendParams: true, channel: 2 } };
    return syncDb(1, false, 0).then(function () { return syncDb(2, false, 0); }).then(function () { return syncDb(95, false, 0).catch(function () { return null; }); });
  }
  function poll() {
    if (polling || !S || !P) return;
    polling = true;
    syncDb(1, true, 0).then(function () { Decillion.emit("status", { state: "connected" }); }).catch(function (e) {
      if (e.auth) failAuth(); else Decillion.emit("status", { state: "reconnecting", reason: e.message });
    }).then(function () { polling = false; });
  }

  // ── tasks (guess: see the notes at the top) ──
  function task(label, queue, payload) {
    var p = { epoch_id: raw(epochId()), tasks: [{ failure_count: null, label: label, payload: json(payload), queue_name: queue, task_id: ++taskId }], version_id: String(P.version || "0") };
    return lsRequest(3, json(p));
  }
  function notEncrypted(chat) { if (encrypted(chat)) throw new Error("End-to-end encrypted chats are not available in this app yet."); }

  Decillion.register({
    loginStart: function () { return LOGIN_STEP; },
    loginStep: function (p) {
      var d = p.data || {}, missing = CFG.cookies.filter(function (c) { return c.required && !d[c.id]; });
      if (missing.length) return { bad_input: "The sign-in did not include " + missing.map(function (c) { return c.id; }).join(", ") + ". Sign in again." };
      S = { cookies: {}, ua: String(d["user-agent"] || ""), me: "" };
      CFG.cookies.forEach(function (c) { if (d[c.id]) S.cookies[c.id] = String(d[c.id]); });
      bad = false;
      return loadPage().then(function (page) {
        P = page; S.me = page.me;
        return firstSync().then(function () {
          Decillion.emit("session", { session: S });
          return { process_id: "", step_id: "done", type: "complete", login_id: (page.name || (CFG.name + " " + page.me)) };
        });
      }).catch(function (e) { if (e.auth) return { bad_input: CFG.name + " did not accept that sign-in." }; throw e; });
    },
    loginCancel: function () { S = null; P = null; },
    connect: function (p) {
      if (p.session) S = p.session;
      if (!S) throw new Error("Not signed in.");
      bad = false;
      var ready = P ? Promise.resolve() : loadPage().then(function (page) { P = page; S.me = page.me; return firstSync(); });
      return ready.then(function () {
        Decillion.emit("status", { state: "connected" });
        timer = setInterval(poll, 15000);
      }).catch(function (e) { if (e.auth) failAuth(); throw e; });
    },
    disconnect: function () { clearInterval(timer); timer = null; S = null; P = null; threads = {}; contacts = {}; members = {}; msgs = {}; attachments = {}; seen = {}; dbs = {}; },
    chats: function () {
      return Object.keys(threads).map(view).filter(Boolean).sort(function (a, b) { return b.activity_at - a.activity_at; });
    },
    history: function (p) {
      var key = p.chat;
      if (encrypted(key)) return { messages: [] };
      var have = (msgs[key] || []).filter(function (m) { return !p.before || m.ts < Number(p.before); });
      var out = function () {
        var l = (msgs[key] || []).filter(function (m) { return !p.before || m.ts < Number(p.before); }), cut = l.slice(-(p.limit || 40));
        return { messages: cut.map(toMessage), next: cut.length && l.length > cut.length ? String(cut[0].ts) : cut.length ? String(cut[0].ts) : undefined };
      };
      if (have.length >= (p.limit || 40) || !(msgs[key] || []).length && p.before) return Promise.resolve(out());
      var oldest = (msgs[key] || [])[0];
      return task("228", "mrq." + key, { thread_key: raw(key), direction: 0, reference_timestamp_ms: raw(oldest ? oldest.ts : Date.now()), reference_message_id: oldest ? oldest.id : "", sync_group: 1, cursor: (dbs[1] && dbs[1].cursor) || "" })
        .then(function (t) { applyTables(t, false); return out(); }, function () { return out(); });
    },
    send: function (p) {
      notEncrypted(p.chat);
      if (p.media) throw new Error("Sending files to " + CFG.name + " is not supported on this device yet.");
      if (p.edit_of) return task("742", "edit_message", { message_id: p.edit_of, text: p.text }).then(function () { return { event_id: p.edit_of }; });
      var o = otid(), body = { thread_id: raw(p.chat), otid: o, source: 65537, send_type: 1, sync_group: 1, text: p.text, initiating_source: 1, skip_url_preview_gen: 0, text_has_links: /https?:\/\//.test(p.text) ? 1 : 0, multitab_env: 0 };
      if (p.reply_to) body.reply_metadata = { reply_source_id: p.reply_to, reply_source_type: 1, reply_type: 0 };
      return task("46", String(p.chat), body).then(function (t) { applyTables(t, false); return { event_id: "otid." + o }; });
    },
    "delete": function (p) { notEncrypted(p.chat); return task("33", "unsend_message", { message_id: p.event }).then(function () { return null; }); },
    react: function (p) {
      notEncrypted(p.chat);
      return task("29", JSON.stringify(["reaction", p.event]), { thread_key: raw(p.chat), timestamp_ms: raw(Date.now()), message_id: p.event, actor_id: raw(S.me), reaction: p.on ? p.key : "", reaction_style: null, sync_group: 1, send_attribution: 65537 }).then(function () { return null; });
    },
    read: function (p) {
      var th = threads[p.chat]; if (th) th.unread = 0;
      if (!th || encrypted(p.chat) || !P) return null;
      return task("21", String(p.chat), { thread_id: raw(p.chat), last_read_watermark_ts: raw(Date.now()), sync_group: 1 }).then(function () { return null; }, function (e) { if (e.auth) throw e; return null; });
    }
  });
})();
