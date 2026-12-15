/* Slack, on the device: direct messages, group DMs and the channels the person is in, over Slack's Web API with the web client's own
 * session (an `xoxc-` token plus the `d` cookie, which is how mautrix-slack's "auth token & cookie" login works; its scheme was read
 * from mautrix-slack v0.2603.0 (AGPL-3.0), no code is copied). NOT verified against a live workspace.
 * Guesses, most likely first to be wrong: (1) that the Web API accepts the xoxc token and `d` cookie as plain `Cookie` and form fields
 * on the workspace's own address; (2) `client.counts` (an undocumented method the web client uses) for unread state, with a slower
 * documented fallback; (3) the shape of its answers.
 * Limits: one workspace per sign-in; no live socket (Slack's websocket handshake needs the cookie, which a device socket cannot send),
 * so new messages arrive by polling while the app is open; no thread view (replies are sent as thread replies, and the newest thread reply is
 * read as the chat's latest message so apps that answer in a thread still show); no file sending.
 * Runs only where the host can send a Cookie header (the phone apps), never in the web build. */
(function () {
  "use strict";
  var LOGIN_STEP = {
    process_id: "", step_id: "cookies", type: "cookies",
    instructions: "Sign in to your Slack workspace in the window that opens. The app reads the session from the page; nothing is typed here.",
    cookies: {
      url: "https://slack.com/signin",
      fields: [
        { id: "auth_token", required: true, pattern: "^xoxc-.+$", sources: [{ type: "special", name: "fi.mau.slack.auth_token" }] },
        { id: "cookie_token", required: true, pattern: "^xoxd-[a-zA-Z0-9/+=%]+$", sources: [{ type: "cookie", name: "d", cookie_domain: "slack.com" }] },
        { id: "team_url", sources: [{ type: "special", name: "team_url" }] }
      ],
      extract_js: "new Promise(function(resolve){var t=setInterval(function(){try{if(/\\.slack\\.com$/.test(location.host)){var l=document.querySelector('.p-ssb_redirect__body .c-link');if(l&&!window.__ssb){window.__ssb=1;location.href=l.getAttribute('href');}}var c=localStorage.localConfig_v2;if(!c||c.indexOf('xoxc-')<0)return;var team=Object.values(JSON.parse(c).teams)[0];clearInterval(t);resolve({auth_token:team.token,team_url:team.url||''});}catch(e){}},1000);})"
    }
  };
  var EMOJI = { "👍": "+1", "👎": "-1", "❤️": "heart", "❤": "heart", "😂": "joy", "😮": "open_mouth", "😢": "cry", "🎉": "tada", "🙏": "pray", "😀": "grinning", "🔥": "fire", "👀": "eyes", "✅": "white_check_mark" };
  var BACK = {}; Object.keys(EMOJI).forEach(function (k) { if (!BACK[EMOJI[k]]) BACK[EMOJI[k]] = k; });
  var S = null;                      // { token, cookie, base, me, team, name }
  var chats = {}, users = {}, seen = {}, timer = null, polling = false, bad = false, HOT_MS = 120000;

  function form(o) { return Object.keys(o).filter(function (k) { return o[k] !== undefined && o[k] !== null; }).map(function (k) { return encodeURIComponent(k) + "=" + encodeURIComponent(o[k]); }).join("&"); }
  function call(method, params) {
    var p = {}; Object.keys(params || {}).forEach(function (k) { p[k] = params[k]; }); p.token = S.token;
    return fetch(S.base + "/api/" + method, { method: "POST", headers: { "content-type": "application/x-www-form-urlencoded", cookie: "d=" + encodeURIComponent(S.cookie), "user-agent": "Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/141.0.0.0 Safari/537.36", origin: "https://app.slack.com" }, body: form(p) }).then(function (res) {
      return res.text().then(function (t) {
        if (res.status === 429) { var rl = new Error("Slack is limiting requests; try again in a moment."); rl.status = 429; throw rl; }
        if (res.status >= 300) throw new Error("Slack answered " + res.status);
        var j; try { j = JSON.parse(t); } catch (e) { throw new Error("Slack answered something that is not JSON."); }
        if (!j.ok) {
          var e2 = new Error("Slack: " + (j.error || "error")); e2.slack = j.error;
          if (/^(invalid_auth|not_authed|token_revoked|token_expired|account_inactive|invalid_cookie)$/.test(j.error)) { e2.auth = true; if (!bad) { bad = true; Decillion.emit("status", { state: "failed", reason: "Slack signed this device out. Connect Slack again." }); } }
          throw e2;
        }
        return j;
      });
    });
  }
  function userName(id) { var u = users[id]; return id === S.me ? "Me" : u ? u : id; }
  function loadUsers(ids) {
    var todo = ids.filter(function (id) { return id && !users[id]; }).filter(function (v, i, a) { return a.indexOf(v) === i; }).slice(0, 30), chain = Promise.resolve();
    todo.forEach(function (id) {
      chain = chain.then(function () {
        return call("users.info", { user: id }).then(function (r) { var u = r.user || {}; users[id] = (u.profile && (u.profile.display_name || u.profile.real_name)) || u.real_name || u.name || id; }, function (e) { if (e.auth) throw e; users[id] = id; });
      });
    });
    return chain;
  }
  function text(t) {
    return String(t || "").replace(/<@([UW][A-Z0-9]+)(?:\|[^>]*)?>/g, function (_, id) { return "@" + (users[id] || id); }).replace(/<#[A-Z0-9]+\|([^>]+)>/g, "#$1").replace(/<(https?:[^|>]+)\|([^>]+)>/g, "$2 ($1)").replace(/<(https?:[^>]+)>/g, "$1").replace(/<!(here|channel|everyone)[^>]*>/g, "@$1").replace(/&lt;/g, "<").replace(/&gt;/g, ">").replace(/&amp;/g, "&");
  }
  function ms(ts) { return Math.round(parseFloat(ts) * 1000) || 0; }
  // Bots (Dots, Grok relays, most apps) often send Block Kit or attachments with little or no `text`: read the visible text from those.
  function blockText(b) {
    if (!b || typeof b !== "object") return "";
    if (typeof b.text === "string") return b.text;
    if (b.text && typeof b.text.text === "string") return b.text.text;
    var parts = [];
    ["fields", "elements"].forEach(function (k) { (b[k] || []).forEach(function (x) { var t = blockText(x); if (t) parts.push(t); }); });
    return parts.join(b.type === "rich_text_section" || b.type === "rich_text_preformatted" ? "" : "\n");
  }
  function richBody(m) {
    var out = [];
    (m.blocks || []).forEach(function (b) { var t = blockText(b); if (t) out.push(t); });
    var fromBlocks = out.join("\n");
    if (fromBlocks && (!m.text || fromBlocks.length > String(m.text).length)) return fromBlocks;
    if (m.text) return m.text;
    return (m.attachments || []).map(function (a) { return [a.pretext, a.title, a.text || a.fallback].filter(Boolean).join("\n"); }).filter(Boolean).join("\n");
  }
  function toMessage(m, chat) {
    var kind = "text", body = text(richBody(m)), files = m.files || [];
    if (files.length) { var f = files[0], img = /^image\//.test(f.mimetype || ""); kind = img ? "image" : "file"; body = body || "[" + (img ? "photo" : "file") + (f.name ? ": " + f.name : "") + "]"; }
    var uid = m.user || m.bot_id || "";
    var out = { id: m.ts, chat_id: chat, sender: { id: uid, name: uid === S.me ? "Me" : userName(m.user) || m.username || "Slack", me: uid === S.me }, kind: kind, body: body, ts: ms(m.ts) };
    if (m.edited) out.edited = true;
    if (m.thread_ts && m.thread_ts !== m.ts) out.reply_to = m.thread_ts;
    if (m.reactions && m.reactions.length) out.reactions = m.reactions.map(function (r) { return { key: BACK[r.name] || ":" + r.name + ":", count: r.count, mine: (r.users || []).indexOf(S.me) >= 0 }; });
    return out;
  }
  function kindOf(c) { return c.is_im ? "dm" : c.is_mpim ? "group" : "channel"; }
  function toChat(c) {
    var prev = chats[c.id] || {};
    var t = c.is_im ? userName(c.user) : c.is_mpim ? (c.name || "").replace(/^mpdm-/, "").replace(/--/g, ", ").replace(/-\d+$/, "") : "#" + (c.name || c.id);
    var v = { id: c.id, title: t, kind: kindOf(c), unread: prev.unread || 0, activity_at: prev.activity_at || 0, last: prev.last, user: c.user, members: c.num_members, latest: prev.latest, read: prev.read };
    chats[c.id] = v; return v;
  }
  function view(c) { return { id: c.id, title: c.title, kind: c.kind, unread: c.unread, activity_at: c.activity_at, last: c.last, members: c.members }; }
  function list() {
    var all = [];
    function page(cursor) {
      return call("users.conversations", { types: "im,mpim,public_channel,private_channel", exclude_archived: "true", limit: "200", cursor: cursor || undefined }).then(function (r) {
        all = all.concat(r.channels || []);
        var next = r.response_metadata && r.response_metadata.next_cursor;
        return next && all.length < 600 ? page(next) : all;
      });
    }
    return page("").then(function (cs) {
      return loadUsers(cs.filter(function (c) { return c.is_im; }).map(function (c) { return c.user; })).then(function () { return cs.map(toChat); });
    });
  }
  // unread state: the web client's own counts (a guess that it answers to this token); else the newest message of the first chats.
  function counts() {
    return call("client.counts", { thread_counts_by_channel: "true", org_wide_aware: "true", include_threads: "true" }).then(function (r) {
      var rows = [].concat(r.channels || [], r.mpims || [], r.ims || []);
      rows.forEach(function (x) { var c = chats[x.id]; if (!c) return; c.latest = x.latest; c.unread = x.has_unreads || x.mention_count ? Math.max(1, x.mention_count || 0) : 0; c.activity_at = x.latest ? ms(x.latest) : c.activity_at; });
      return true;
    }, function (e) { if (e.auth) throw e; return false; });
  }
  // Replies in a thread are not in conversations.history. Apps that answer in a thread (relays for Grok Bot, many Dots set-ups) would
  // otherwise never show: when the newest top-level message has a newer reply, the reply is the chat's newest message.
  function newestReply(c, m) {
    if (!(m.reply_count > 0) || !m.latest_reply || m.latest_reply <= m.ts) return Promise.resolve(m);
    return call("conversations.replies", { channel: c.id, ts: m.thread_ts || m.ts, oldest: m.latest_reply, inclusive: "true", limit: "5" }).then(function (r) {
      var rs = (r.messages || []).filter(function (x) { return x.ts !== (m.thread_ts || m.ts); });
      return rs.length ? rs[rs.length - 1] : m;
    }, function (e) { if (e.auth) throw e; return m; });
  }
  function stamp(m) { return m && m.edited && m.edited.ts ? String(m.edited.ts) : ""; }
  function newest(c) {
    return call("conversations.history", { channel: c.id, limit: "1" }).then(function (r) {
      var top = (r.messages || [])[0];
      if (!top) return;
      return newestReply(c, top).then(function (m) {
        return loadUsers([m.user]).then(function () { c.top = top.ts; c.latest = m.ts; c.rev = stamp(m); c.last = toMessage(m, c.id); c.activity_at = c.last.ts; });
      });
    }, function (e) { if (e.auth) throw e; });
  }
  // A bot that streams its answer edits one message in place, and an edit changes neither `latest` nor the counts: keep re-reading a
  // chat for a couple of minutes after the other side last spoke.
  function hot(c) { return c.kind !== "channel" && c.last && !c.last.sender.me && Date.now() - c.last.ts < HOT_MS; }
  function refresh(cs, announce) {
    return counts().then(function (ok) {
      var need = cs.filter(function (c) { return hot(c) || (c.latest && (!c.last || (c.last.id !== c.latest && c.top !== c.latest))); });
      if (!ok) need = cs.filter(function (c) { return c.kind !== "channel"; }).slice(0, 25);
      var chain = Promise.resolve();
      need.slice(0, 40).forEach(function (c) { chain = chain.then(function () { var had = c.last ? c.last.id + ":" + (c.rev || "") : ""; return newest(c).then(function () {
        if (!ok && c.last) c.unread = !c.last.sender.me && c.read !== c.last.id ? 1 : 0;
        var key = c.last ? c.last.id + ":" + (c.rev || "") : "";
        if (c.last && !seen[key]) { seen[key] = 1; if (announce && had !== key) Decillion.emit("message", { chat: c.id, message: c.last }); }
      }); }); });
      return chain.then(function () { return cs; });
    });
  }
  // Thread replies for the newest few threads on this page, in chats with people or apps (not busy channels), so an app that answers in
  // a thread shows its answer in the history too. Capped, to stay inside Slack's rate limits.
  function threadReplies(chat, msgs) {
    var c = chats[chat];
    if (!c || c.kind === "channel") return Promise.resolve(msgs);
    var parents = msgs.filter(function (m) { return m.reply_count > 0 && (!m.thread_ts || m.thread_ts === m.ts); }).slice(0, 5);
    var all = msgs.slice(), have = {};
    all.forEach(function (m) { have[m.ts] = 1; });
    var chain = Promise.resolve();
    parents.forEach(function (m) { chain = chain.then(function () {
      return call("conversations.replies", { channel: chat, ts: m.ts, limit: "100" }).then(function (r) {
        (r.messages || []).forEach(function (x) { if (!have[x.ts]) { have[x.ts] = 1; all.push(x); } });
      }, function (e) { if (e.auth) throw e; });
    }); });
    return chain.then(function () { return all; });
  }
  function poll() {
    if (polling || !S) return;
    polling = true;
    list().then(function (cs) { return refresh(cs, true); }).then(function (cs) {
      cs.forEach(function (c) { Decillion.emit("chat", { chat: view(c) }); });
      Decillion.emit("status", { state: "connected" });
    }).catch(function (e) { if (!e.auth) Decillion.emit("status", { state: "reconnecting", reason: e.message }); }).then(function () { polling = false; });
  }

  Decillion.register({
    loginStart: function () { return LOGIN_STEP; },
    loginStep: function (p) {
      var d = p.data || {}, token = String(d.auth_token || "").trim(), cookie = String(d.cookie_token || "").trim();
      try { cookie = decodeURIComponent(cookie); } catch (e) { /* already plain */ }
      if (!/^xoxc-/.test(token) || !/^xoxd-/.test(cookie)) return { bad_input: "The sign-in did not include Slack's session token and cookie. Sign in again, and open a workspace in the page." };
      var base = /^https:\/\/[a-z0-9-]+\.slack\.com\/?$/i.test(String(d.team_url || "")) ? String(d.team_url).replace(/\/$/, "") : "https://slack.com";
      S = { token: token, cookie: cookie, base: base, me: "", team: "", name: "" };
      bad = false;
      return call("auth.test", {}).then(function (r) {
        S.me = r.user_id; S.team = r.team || ""; S.name = r.user || "";
        if (r.url && /^https:\/\/[a-z0-9-]+\.slack\.com\/?$/i.test(r.url)) S.base = r.url.replace(/\/$/, "");
        Decillion.emit("session", { session: S });
        return { process_id: "", step_id: "done", type: "complete", login_id: (S.team ? S.team + " – " : "") + S.name };
      }).catch(function (e) { if (e.auth) { S = null; return { bad_input: "Slack did not accept that sign-in." }; } throw e; });
    },
    loginCancel: function () { S = null; },
    connect: function (p) {
      if (p.session) S = p.session;
      if (!S) throw new Error("Not signed in.");
      bad = false;
      return call("auth.test", {}).then(function () { Decillion.emit("status", { state: "connected" }); timer = setInterval(poll, 20000); });
    },
    disconnect: function () { clearInterval(timer); timer = null; S = null; chats = {}; users = {}; seen = {}; },
    chats: function () { return list().then(function (cs) { return refresh(cs, false); }).then(function (cs) { return cs.map(view); }); },
    history: function (p) {
      var limit = Math.min(p.limit || 40, 100);
      return call("conversations.history", { channel: p.chat, limit: String(limit), latest: p.before || undefined }).then(function (r) {
        var msgs = r.messages || [], next = r.has_more && msgs.length ? msgs[msgs.length - 1].ts : undefined;
        return threadReplies(p.chat, msgs).then(function (all) {
          return loadUsers(all.map(function (m) { return m.user; })).then(function () {
            var out = all.map(function (m) { return toMessage(m, p.chat); }).sort(function (a, b) { return a.ts - b.ts; });
            return { messages: out, next: next };
          });
        });
      });
    },
    send: function (p) {
      if (p.media) throw new Error("Sending files to Slack is not supported on this device yet.");
      if (p.edit_of) return call("chat.update", { channel: p.chat, ts: p.edit_of, text: p.text }).then(function (r) { return { event_id: r.ts }; });
      return call("chat.postMessage", { channel: p.chat, text: p.text, thread_ts: p.reply_to || undefined, as_user: "true" }).then(function (r) { seen[r.ts + ":"] = 1; return { event_id: r.ts }; });
    },
    "delete": function (p) { return call("chat.delete", { channel: p.chat, ts: p.event }).then(function () { return null; }); },
    react: function (p) {
      var name = EMOJI[p.key] || (/^:?[a-z0-9_+-]+:?$/.test(p.key) ? p.key.replace(/:/g, "") : "");
      if (!name) throw new Error("Slack reactions need an emoji Slack knows by name; this one is not in the short list this app has.");
      return call(p.on ? "reactions.add" : "reactions.remove", { channel: p.chat, timestamp: p.event, name: name }).then(function () { return null; });
    },
    read: function (p) {
      var c = chats[p.chat]; if (c) { c.unread = 0; if (c.last) c.read = c.last.id; }
      var ts = c && (c.latest || (c.last && c.last.id));
      if (!ts) return null;
      return call("conversations.mark", { channel: p.chat, ts: ts }).then(function () { return null; }, function (e) { if (e.auth) throw e; return null; });
    }
  });
})();
