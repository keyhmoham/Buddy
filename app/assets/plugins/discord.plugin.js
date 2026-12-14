/* Discord direct messages and group chats, on the device, over Discord's REST API with the person's own user token (the same token the
 * web app uses; mautrix-discord's login step takes the same value). NOT verified against a live account.
 * Limits: DMs and group DMs only (no servers/guilds: their channel lists need permission calculation from roles); no live gateway (the
 * gateway's IDENTIFY for a user token needs the browser's super-properties and is easily flagged), so new messages arrive by polling
 * while the app is open; no file sending. Discord's terms forbid automating user accounts and may ban the account.
 * The token is found by the host in the page's own `Authorization` header (a request_header source) and kept on this device only. */
(function () {
  "use strict";
  var API = "https://discord.com/api/v9";
  var UA = "Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/141.0.0.0 Safari/537.36";
  var TOKEN_RE = "^[A-Za-z0-9_.-]{20,}$";
  var LOGIN_STEP = {
    process_id: "", step_id: "cookies", type: "cookies",
    instructions: "Sign in to Discord in the window that opens. The app notes the session from the page's own requests; nothing is typed here.",
    cookies: {
      url: "https://discord.com/login",
      fields: [{ id: "token", required: true, pattern: TOKEN_RE, sources: [{ type: "request_header", name: "Authorization", request_url_regex: "^https://discord\\.com/api/" }] }]
    }
  };
  var S = null;                      // { token, me, name }
  var chats = {}, seen = {}, timer = null, polling = false, bad = false;

  function superProps() {
    var o = { os: "Linux", browser: "Chrome", device: "", system_locale: "en-US", browser_user_agent: UA, browser_version: "141.0.0.0", os_version: "", referrer: "", referring_domain: "", release_channel: "stable", client_build_number: 0, client_event_source: null };
    return btoa(JSON.stringify(o));
  }
  function call(method, path, body) {
    var h = { authorization: S.token, "user-agent": UA, accept: "*/*", "accept-language": "en-US,en;q=0.9", "x-discord-locale": "en-US", "x-super-properties": superProps(), origin: "https://discord.com", referer: "https://discord.com/channels/@me" };
    var init = { method: method, headers: h };
    if (body !== undefined) { init.body = JSON.stringify(body); h["content-type"] = "application/json"; }
    return fetch(API + path, init).then(function (res) {
      return res.text().then(function (t) {
        if (res.status >= 300) {
          var e = new Error("Discord answered " + res.status); e.status = res.status;
          if (res.status === 401) { e.auth = true; if (!bad) { bad = true; Decillion.emit("status", { state: "failed", reason: "Discord signed this device out. Connect Discord again." }); } }
          if (res.status === 429) e.message = "Discord is limiting requests; try again in a moment.";
          throw e;
        }
        return t ? JSON.parse(t) : null;
      });
    });
  }
  function name(u) { return u ? (u.global_name || u.username || u.id) : ""; }
  function toMessage(m, chat) {
    var kind = "text", body = m.content || "", att = m.attachments || [];
    if (att.length) {
      var a = att[0], img = /^image\//.test(a.content_type || "");
      kind = img ? "image" : "file";
      body = body || "[" + (img ? "photo" : "attachment") + (a.filename ? ": " + a.filename : "") + "]";
    } else if (!body && m.sticker_items && m.sticker_items.length) body = "[sticker " + m.sticker_items[0].name + "]";
    else if (!body && m.type !== 0 && m.type !== 19) body = "[system message]";
    var out = { id: m.id, chat_id: chat, sender: { id: m.author.id, name: m.author.id === S.me ? "Me" : name(m.author), me: m.author.id === S.me }, kind: kind, body: body, ts: Date.parse(m.timestamp) || 0 };
    if (m.edited_timestamp) out.edited = true;
    if (m.message_reference && m.message_reference.message_id) out.reply_to = m.message_reference.message_id;
    if (m.reactions && m.reactions.length) out.reactions = m.reactions.map(function (r) { return { key: r.emoji.id ? r.emoji.name + ":" + r.emoji.id : r.emoji.name, count: r.count, mine: !!r.me }; });
    return out;
  }
  function title(c) {
    if (c.name) return c.name;
    return (c.recipients || []).map(name).filter(Boolean).join(", ") || "Discord chat";
  }
  function toChat(c) {
    var prev = chats[c.id] || {};
    var v = { id: c.id, title: title(c), kind: c.type === 3 ? "group" : "dm", unread: prev.unread || 0, activity_at: prev.activity_at || 0, last: prev.last, last_id: c.last_message_id || prev.last_id };
    if (c.last_message_id) v.activity_at = snowflakeMs(c.last_message_id);
    v.readId = prev.readId;
    chats[c.id] = v;
    return v;
  }
  function snowflakeMs(id) { try { return Number((BigInt(id) >> 22n) + 1420070400000n); } catch (e) { return 0; } }
  function view(c) { return { id: c.id, title: c.title, kind: c.kind, unread: c.unread, activity_at: c.activity_at, last: c.last }; }
  function isChat(c) { return c.type === 1 || c.type === 3; }
  function list() {
    return call("GET", "/users/@me/channels").then(function (cs) { return cs.filter(isChat).map(toChat).sort(function (a, b) { return b.activity_at - a.activity_at; }); });
  }
  // The newest message of a chat, so the list shows it and unread can be judged (a chat is unread when its newest message is not mine and newer than what was read here).
  function fillLast(c) {
    if (!c.last_id) return Promise.resolve(c);
    if (c.last && c.last.id === c.last_id) return Promise.resolve(c);
    return call("GET", "/channels/" + c.id + "/messages?limit=1").then(function (ms) {
      if (ms && ms[0]) { c.last = toMessage(ms[0], c.id); c.unread = !c.last.sender.me && c.readId !== c.last.id ? 1 : 0; }
      return c;
    }, function (e) { if (e.auth) throw e; return c; });
  }
  function absorb(cs, announce) {
    var out = [];
    var chain = Promise.resolve();
    cs.forEach(function (c) {
      chain = chain.then(function () {
        var had = chats[c.id] && chats[c.id].last && chats[c.id].last.id;
        return fillLast(c).then(function (v) {
          if (v.last && !seen[v.last.id]) { seen[v.last.id] = 1; if (announce && had !== v.last.id) Decillion.emit("message", { chat: v.id, message: v.last }); }
          out.push(v);
        });
      });
    });
    return chain.then(function () { return out; });
  }
  function poll() {
    if (polling || !S) return;
    polling = true;
    list().then(function (cs) {
      var changed = cs.filter(function (c) { var p = chats[c.id]; return !p || !p.last || p.last.id !== c.last_id; });
      return absorb(changed, true);
    }).then(function (cs) {
      cs.forEach(function (c) { Decillion.emit("chat", { chat: view(c) }); });
      Decillion.emit("status", { state: "connected" });
    }).catch(function (e) { if (!e.auth) Decillion.emit("status", { state: "reconnecting", reason: e.message }); }).then(function () { polling = false; });
  }

  Decillion.register({
    loginStart: function () { return LOGIN_STEP; },
    loginStep: function (p) {
      var d = p.data || {}, token = String(d.token || "").trim().replace(/^"|"$/g, "");
      if (!new RegExp(TOKEN_RE).test(token)) return { bad_input: "The sign-in did not include Discord's session token. Sign in again." };
      S = { token: token, me: "", name: "" };
      bad = false;
      return call("GET", "/users/@me").then(function (u) {
        S.me = u.id; S.name = name(u);
        Decillion.emit("session", { session: S });
        return { process_id: "", step_id: "done", type: "complete", login_id: S.name || "Discord " + S.me };
      }).catch(function (e) { if (e.auth) { S = null; return { bad_input: "Discord did not accept that token." }; } throw e; });
    },
    loginCancel: function () { S = null; },
    connect: function (p) {
      if (p.session) S = p.session;
      if (!S) throw new Error("Not signed in.");
      bad = false;
      return call("GET", "/users/@me").then(function (u) {
        S.me = u.id;
        Decillion.emit("status", { state: "connected" });
        timer = setInterval(poll, 15000);
      });
    },
    disconnect: function () { clearInterval(timer); timer = null; S = null; chats = {}; seen = {}; },
    chats: function () { return list().then(function (cs) { return absorb(cs.slice(0, 40), false); }).then(function (cs) { return cs.map(view); }); },
    history: function (p) {
      var limit = Math.min(p.limit || 40, 100);
      return call("GET", "/channels/" + p.chat + "/messages?limit=" + limit + (p.before ? "&before=" + encodeURIComponent(p.before) : "")).then(function (ms) {
        var out = (ms || []).map(function (m) { return toMessage(m, p.chat); }).sort(function (a, b) { return a.ts - b.ts; });
        return { messages: out, next: ms && ms.length >= limit ? ms[ms.length - 1].id : undefined };
      });
    },
    send: function (p) {
      if (p.media) throw new Error("Sending files to Discord is not supported on this device yet.");
      if (p.edit_of) return call("PATCH", "/channels/" + p.chat + "/messages/" + p.edit_of, { content: p.text }).then(function (m) { return { event_id: m.id }; });
      var body = { content: p.text, nonce: String(Date.now()) + String(Math.floor(Math.random() * 1000)), tts: false, flags: 0 };
      if (p.reply_to) body.message_reference = { message_id: p.reply_to, channel_id: p.chat, fail_if_not_exists: false };
      return call("POST", "/channels/" + p.chat + "/messages", body).then(function (m) { seen[m.id] = 1; return { event_id: m.id }; });
    },
    "delete": function (p) { return call("DELETE", "/channels/" + p.chat + "/messages/" + p.event).then(function () { return null; }); },
    react: function (p) {
      var emoji = encodeURIComponent(p.key);
      return call(p.on ? "PUT" : "DELETE", "/channels/" + p.chat + "/messages/" + p.event + "/reactions/" + emoji + "/@me").then(function () { return null; });
    },
    read: function (p) {
      var c = chats[p.chat]; if (c) { c.unread = 0; if (c.last) c.readId = c.last.id; }
      if (!c || !c.last_id) return null;
      return call("POST", "/channels/" + p.chat + "/messages/" + c.last_id + "/ack", { token: null }).then(function () { return null; }, function (e) { if (e.auth) throw e; return null; });
    }
  });
})();
