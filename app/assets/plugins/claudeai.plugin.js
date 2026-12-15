/* Claude on claude.ai, on the device: your conversations as chats, and a "New conversation" chat that starts one. It speaks to
 * claude.ai the way its own web page does, with the web session (the `sessionKey` cookie), signed in through the node's browser.
 * NOT verified against a live account. Everything below about claude.ai's requests is a GUESS from public write-ups, most likely
 * wrong first: (1) the paths `/api/organizations`, `/chat_conversations`, `/completion`; (2) the shape of the SSE answer; (3) that
 * a non-browser client is let through (claude.ai sits behind bot protection and may answer 403: then this cannot work from a device).
 * Claude Duet's own agent features (briefings, tasks) have no known web requests: only ordinary chats are reachable, if that.
 * Limits: polling only, no files, no editing. Runs only where the host can send a Cookie header (the phone apps), never the web build. */
(function () {
  "use strict";
  var BASE = "https://claude.ai";
  var NEW = "new";
  var LOGIN_STEP = {
    process_id: "", step_id: "cookies", type: "cookies",
    instructions: "Sign in to claude.ai in the window that opens. The app keeps the web session; nothing is typed here.",
    cookies: {
      url: "https://claude.ai/login",
      fields: [{ id: "session_key", required: true, pattern: "^sk-ant-.+$", sources: [{ type: "cookie", name: "sessionKey", cookie_domain: "claude.ai" }] }]
    }
  };
  var S = null;                       // { key, org }
  var chats = {}, seen = {}, timer = null, polling = false, bad = false, order = [];

  function call(method, path, body, accept) {
    var headers = { cookie: "sessionKey=" + S.key, accept: accept || "application/json", "user-agent": "Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0 Safari/537.36", origin: BASE, referer: BASE + "/" };
    if (body) headers["content-type"] = "application/json";
    return fetch(BASE + path, { method: method, headers: headers, body: body ? JSON.stringify(body) : undefined }).then(function (res) {
      return res.text().then(function (t) {
        if (res.status === 401 || (res.status === 403 && !/<html/i.test(t))) { var a = new Error("claude.ai signed this device out."); a.auth = true; if (!bad) { bad = true; Decillion.emit("status", { state: "failed", reason: "claude.ai signed this device out. Connect Claude again." }); } throw a; }
        if (res.status === 403 || res.status === 503 || /^\s*<!doctype html|<title>just a moment/i.test(t)) throw new Error("claude.ai refused this request (its bot protection may need a real browser).");
        if (res.status === 429) throw new Error("claude.ai is limiting requests; try again in a moment.");
        if (res.status >= 300) throw new Error("claude.ai answered " + res.status);
        return t;
      });
    });
  }
  function json(method, path, body) { return call(method, path, body).then(function (t) { try { return JSON.parse(t); } catch (e) { throw new Error("claude.ai answered something that is not JSON."); } }); }
  function ms(s) { var t = Date.parse(s || ""); return isNaN(t) ? 0 : t; }
  function uuid() { var b = crypto.getRandomValues(new Uint8Array(16)); b[6] = (b[6] & 15) | 64; b[8] = (b[8] & 63) | 128; var h = Array.prototype.map.call(b, function (x) { return (x + 256).toString(16).slice(1); }).join(""); return h.slice(0, 8) + "-" + h.slice(8, 12) + "-" + h.slice(12, 16) + "-" + h.slice(16, 20) + "-" + h.slice(20); }
  function org() { return "/api/organizations/" + S.org; }

  function textOf(m) {
    if (m.content && m.content.length) { var t = m.content.filter(function (c) { return c.type === "text" && c.text; }).map(function (c) { return c.text; }).join("\n"); if (t) return t; }
    return m.text || "";
  }
  function toMessage(m, chat) {
    var me = m.sender === "human";
    return { id: m.uuid, chat_id: chat, sender: { id: me ? "me" : "claude", name: me ? "Me" : "Claude", me: me }, kind: "text", body: textOf(m), ts: ms(m.created_at) };
  }
  function toChat(c) {
    var prev = chats[c.uuid] || {};
    var v = { id: c.uuid, title: c.name || "New chat", kind: "dm", unread: prev.unread || 0, activity_at: ms(c.updated_at || c.created_at) || prev.activity_at || 0, last: prev.last, stamp: c.updated_at || "" };
    chats[c.uuid] = v; return v;
  }
  function view(c) { return { id: c.id, title: c.title, kind: c.kind, unread: c.unread, activity_at: c.activity_at, last: c.last }; }
  function launcher() {
    var v = chats[NEW] || { id: NEW, title: "New conversation", kind: "dm", unread: 0, activity_at: 0 };
    chats[NEW] = v; return v;
  }
  function list() {
    return json("GET", org() + "/chat_conversations").then(function (rows) {
      var cs = (Array.isArray(rows) ? rows : []).slice(0, 60).map(toChat);
      return [launcher()].concat(cs);
    });
  }
  function newest(c) {
    return json("GET", org() + "/chat_conversations/" + c.id + "?tree=True&rendering_mode=messages").then(function (r) {
      var ms_ = r.chat_messages || [], m = ms_[ms_.length - 1];
      if (m) { c.last = toMessage(m, c.id); c.activity_at = c.last.ts || c.activity_at; }
    });
  }
  // The chats whose `updated_at` moved since last looked at: only those are read again.
  function refresh(cs, announce) {
    var need = cs.filter(function (c) { return c.id !== NEW && (!c.last || c.stamp !== c.seenStamp); }).slice(0, 15), chain = Promise.resolve();
    need.forEach(function (c) { chain = chain.then(function () {
      var had = c.last && c.last.id;
      return newest(c).then(function () {
        c.seenStamp = c.stamp;
        if (c.last && !seen[c.last.id]) { seen[c.last.id] = 1; if (announce && had !== c.last.id) { if (!c.last.sender.me) c.unread = 1; Decillion.emit("message", { chat: c.id, message: c.last }); } }
      }, function (e) { if (e.auth) throw e; });
    }); });
    return chain.then(function () { return cs; });
  }
  function poll() {
    if (polling || !S) return;
    polling = true;
    list().then(function (cs) { return refresh(cs, true); }).then(function (cs) {
      cs.forEach(function (c) { Decillion.emit("chat", { chat: view(c) }); });
      Decillion.emit("status", { state: "connected" });
    }).catch(function (e) { if (!e.auth) Decillion.emit("status", { state: "reconnecting", reason: e.message }); }).then(function () { polling = false; });
  }

  // The reply comes as server-sent events: `completion` events carry text pieces, or `content_block_delta` events with a text delta.
  function readStream(t) {
    var out = "", id = "";
    String(t).split(/\r?\n/).forEach(function (line) {
      if (line.indexOf("data:") !== 0) return;
      var j; try { j = JSON.parse(line.slice(5).trim()); } catch (e) { return; }
      if (j.type === "completion" && typeof j.completion === "string") out += j.completion;
      else if (j.type === "content_block_delta" && j.delta && typeof j.delta.text === "string") out += j.delta.text;
      else if (j.type === "message_start" && j.message && j.message.uuid) id = j.message.uuid;
      else if (j.type === "error") throw new Error("Claude: " + ((j.error && j.error.message) || "error"));
    });
    return { text: out, id: id };
  }
  function ask(convo, prompt, parent) {
    var body = { prompt: prompt, timezone: "UTC", attachments: [], files: [], rendering_mode: "messages" };
    if (parent) body.parent_message_uuid = parent;
    return call("POST", org() + "/chat_conversations/" + convo + "/completion", body, "text/event-stream").then(readStream);
  }

  Decillion.register({
    loginStart: function () { return LOGIN_STEP; },
    loginStep: function (p) {
      var key = String((p.data || {}).session_key || "").trim();
      try { key = decodeURIComponent(key); } catch (e) { /* already plain */ }
      if (!/^sk-ant-/.test(key)) return { bad_input: "The sign-in did not include claude.ai's session. Sign in again." };
      S = { key: key, org: "" }; bad = false;
      return json("GET", "/api/organizations").then(function (rows) {
        var o = (Array.isArray(rows) ? rows : [])[0];
        if (!o || !o.uuid) throw new Error("claude.ai showed no organization for this account.");
        S.org = o.uuid;
        Decillion.emit("session", { session: S });
        return { process_id: "", step_id: "done", type: "complete", login_id: o.name || o.uuid.slice(0, 8) };
      }).catch(function (e) { if (e.auth) { S = null; return { bad_input: "claude.ai did not accept that sign-in." }; } throw e; });
    },
    loginCancel: function () { S = null; },
    connect: function (p) {
      if (p.session) S = p.session;
      if (!S) throw new Error("Not signed in.");
      bad = false;
      return json("GET", "/api/organizations").then(function () { Decillion.emit("status", { state: "connected" }); timer = setInterval(poll, 30000); });
    },
    disconnect: function () { clearInterval(timer); timer = null; S = null; chats = {}; seen = {}; },
    chats: function () { return list().then(function (cs) { return refresh(cs, false); }).then(function (cs) { return cs.map(view); }); },
    history: function (p) {
      if (p.chat === NEW) return { messages: [] };
      return json("GET", org() + "/chat_conversations/" + p.chat + "?tree=True&rendering_mode=messages").then(function (r) {
        var all = (r.chat_messages || []).map(function (m) { return toMessage(m, p.chat); }).sort(function (a, b) { return a.ts - b.ts; });
        var before = p.before ? Number(p.before) : 0;
        return { messages: before ? all.filter(function (m) { return m.ts < before; }) : all.slice(-(p.limit || 40)) };
      });
    },
    send: function (p) {
      if (p.media) throw new Error("Sending files to Claude is not supported on this device yet.");
      var started = p.chat === NEW ? json("POST", org() + "/chat_conversations", { uuid: uuid(), name: "" }).then(function (r) { return { id: r.uuid, parent: "" }; })
        : json("GET", org() + "/chat_conversations/" + p.chat + "?tree=True&rendering_mode=messages").then(function (r) { var m = (r.chat_messages || []); return { id: p.chat, parent: m.length ? m[m.length - 1].uuid : "" }; });
      return started.then(function (c) {
        var mine = "local-" + uuid();
        return ask(c.id, p.text, c.parent).then(function (a) {
          var now = Date.now();
          var reply = { id: a.id || "claude-" + uuid(), chat_id: c.id, sender: { id: "claude", name: "Claude", me: false }, kind: "text", body: a.text || "(no answer)", ts: now + 1 };
          seen[reply.id] = 1;
          if (c.id !== p.chat) Decillion.emit("chat", { chat: { id: c.id, title: p.text.slice(0, 40), kind: "dm", unread: 0, activity_at: now, last: reply } });
          Decillion.emit("message", { chat: c.id, message: reply });
          return { event_id: mine };
        });
      });
    }
  });
})();
