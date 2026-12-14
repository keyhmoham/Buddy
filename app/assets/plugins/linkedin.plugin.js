/* LinkedIn messaging, on the device. Protocol notes (endpoints, GraphQL query ids, payload shapes) were learned from reading
 * mautrix-linkedin v0.2611.0 (AGPL-3.0) and the repository's own login fixture; no code is copied, this is an independent client.
 * NOT verified against a live LinkedIn account. LinkedIn's terms forbid unofficial clients and it rotates query ids, so any request
 * here can start failing without notice. Runs only where the host can send the Cookie, Referer and User-Agent headers (the phone apps). */
(function () {
  "use strict";
  var BASE = "https://www.linkedin.com";
  var GQL = BASE + "/voyager/api/voyagerMessagingGraphQL/graphql";
  var MSGS = BASE + "/voyager/api/voyagerMessagingDashMessengerMessages";
  var CONVS = BASE + "/voyager/api/voyagerMessagingDashMessengerConversations";
  // Persisted GraphQL query ids of linkedin.com/messaging as of mautrix-linkedin v0.2611.0. They change when LinkedIn ships.
  var Q = {
    conversations: "messengerConversations.0d5e6781bbee71c3e51c8843c6519f48",
    bySyncToken: "messengerConversations.74c17e85611b60b7ba2700481151a316",
    byCursor: "messengerConversations.9501074288a12f3ae9e3c7ea243bccbf",
    messagesBefore: "messengerMessages.d8ea76885a52fd5dc5c317078ab7c977"
  };
  var LOGIN_STEP = {
    "process_id": "",
    "step_id": "cookies",
    "type": "cookies",
    "instructions": "Sign in to LinkedIn in the window that opens. Nothing is typed into this app: it reads the session from the page once you reach your feed.",
    "cookies": {
      "extract_js": "Promise.resolve({\"fi.mau.linkedin.login.header.user-agent\": navigator.userAgent})",
      "fields": [
        {
          "id": "fi.mau.linkedin.login.cookie_header",
          "pattern": "\\bJSESSIONID=[^;]+",
          "required": true,
          "sources": [
            {
              "name": "Cookie",
              "request_url_regex": "https://www.linkedin.com",
              "type": "request_header"
            }
          ]
        },
        {
          "id": "fi.mau.linkedin.login.x_li_track",
          "pattern": "clientVersion",
          "required": true,
          "sources": [
            {
              "name": "X-LI-Track",
              "request_url_regex": "https://www.linkedin.com",
              "type": "request_header"
            }
          ]
        },
        {
          "id": "fi.mau.linkedin.login.x_li_page_instance",
          "pattern": "urn:li:page",
          "required": true,
          "sources": [
            {
              "name": "X-LI-Page-Instance",
              "request_url_regex": "https://www.linkedin.com",
              "type": "request_header"
            }
          ]
        },
        {
          "id": "fi.mau.linkedin.login.header.user-agent",
          "required": false,
          "sources": [
            {
              "name": "User-Agent",
              "request_url_regex": "^https://www\\.linkedin\\.com/",
              "type": "request_header"
            },
            {
              "name": "fi.mau.linkedin.login.header.user-agent",
              "type": "special"
            }
          ]
        },
        {
          "id": "fi.mau.linkedin.login.header.sec-ch-ua",
          "required": false,
          "sources": [
            {
              "name": "Sec-Ch-Ua",
              "request_url_regex": "^https://www\\.linkedin\\.com/",
              "type": "request_header"
            }
          ]
        },
        {
          "id": "fi.mau.linkedin.login.header.sec-ch-ua-platform",
          "required": false,
          "sources": [
            {
              "name": "Sec-Ch-Ua-Platform",
              "request_url_regex": "^https://www\\.linkedin\\.com/",
              "type": "request_header"
            }
          ]
        },
        {
          "id": "fi.mau.linkedin.login.header.sec-ch-ua-mobile",
          "required": false,
          "sources": [
            {
              "name": "Sec-Ch-Ua-Mobile",
              "request_url_regex": "^https://www\\.linkedin\\.com/",
              "type": "request_header"
            }
          ]
        },
        {
          "id": "fi.mau.linkedin.login.header.sec-ch-prefers-color-scheme",
          "required": false,
          "sources": [
            {
              "name": "Sec-Ch-Prefers-Color-Scheme",
              "request_url_regex": "^https://www\\.linkedin\\.com/",
              "type": "request_header"
            }
          ]
        }
      ],
      "url": "https://linkedin.com/login",
      "wait_for_url_pattern": "^https://www\\.linkedin\\.com/feed.*$"
    }
  };
  var F = "fi.mau.linkedin.login.";
  var S = null;                    // { cookie, track, page, ua, hdr: {sec-ch-*}, profile: "<id>", name, sync }
  var chats = {}, seen = {}, msgs = {}, timer = null, polling = false, bad = false;

  function enc(s) { return encodeURIComponent(s); }
  function csrf() { var m = /JSESSIONID="?([^";]+)"?/.exec(S.cookie); return m ? m[1] : ""; }
  function headers(extra) {
    var h = { "accept-language": "en-US,en;q=0.9", "cookie": S.cookie, "csrf-token": csrf(), "x-li-track": S.track, "x-li-page-instance": S.page,
      "x-restli-protocol-version": "2.0.0", "referer": BASE + "/messaging/", "user-agent": S.ua };
    Object.keys(S.hdr || {}).forEach(function (k) { h[k] = S.hdr[k]; });
    Object.keys(extra || {}).forEach(function (k) { h[k] = extra[k]; });
    return h;
  }
  function fail(res, t) {
    var e = new Error("LinkedIn answered " + res.status); e.status = res.status; e.body = t;
    if (res.status === 401 || res.status === 403) { e.auth = true; if (!bad) { bad = true; Decillion.emit("status", { state: "error", reason: "LinkedIn signed this device out. Connect LinkedIn again." }); } }
    return e;
  }
  function call(method, url, extra, body) {
    var init = { method: method, headers: headers(extra) };
    if (body !== undefined) init.body = typeof body === "string" ? body : JSON.stringify(body);
    return fetch(url, init).then(function (res) { return res.text().then(function (t) { if (res.status >= 300) throw fail(res, t); return t ? JSON.parse(t) : null; }); });
  }
  function gql(id, vars) {
    var parts = Object.keys(vars).filter(function (k) { return vars[k] !== "" && vars[k] != null; }).map(function (k) { return k + ":" + vars[k]; });
    return call("GET", GQL + "?queryId=" + id + "&variables=(" + parts.join(",") + ")", { accept: "application/graphql" });
  }
  var PLAIN = { "content-type": "text/plain;charset=UTF-8", accept: "application/json" };
  function mailbox() { return "urn:li:fsd_profile:" + S.profile; }
  function mailboxQ() { return enc(mailbox()); }

  // ---- shaping ----
  function text(a) { return a && typeof a === "object" ? a.text || "" : a || ""; }
  function pname(p) {
    var t = p && p.participantType || {};
    if (t.member) return (text(t.member.firstName) + " " + text(t.member.lastName)).trim();
    if (t.organization) return text(t.organization.name);
    if (t.custom) return text(t.custom.name);
    if (t.agent) return text(t.agent.name);
    return "";
  }
  function isMe(p) { return !!(p && p.entityUrn && S && S.profile && p.entityUrn.split(":").pop() === S.profile); }
  function who(p) { var me = isMe(p); return { id: (p && p.entityUrn) || "", name: me ? "Me" : pname(p) || "LinkedIn member", me: me }; }
  function toMessage(m, chat) {
    var body = text(m.body), kind = "text", rc = m.renderContent || [], i, c;
    for (i = 0; i < rc.length; i++) {
      c = rc[i];
      if (c.file) { kind = "file"; body = body || "[file " + (c.file.name || "") + "]"; }
      else if (c.vectorImage || c.externalMedia) { kind = "image"; body = body || "[photo]"; }
      else if (c.audio) { kind = "audio"; body = body || "[voice message]"; }
      else if (c.video) { kind = "file"; body = body || "[video]"; }
    }
    var out = { id: m.entityUrn, chat_id: chat, sender: who(m.sender), kind: kind, body: body, ts: m.deliveredAt || 0,
      edited: m.messageBodyRenderFormat === "EDITED", redacted: m.messageBodyRenderFormat === "RECALLED" };
    var rep = rc.filter(function (x) { return x.repliedMessageContent; })[0];
    if (rep && rep.repliedMessageContent.originalMessage) out.reply_to = rep.repliedMessageContent.originalMessage.entityUrn;
    if (m.reactionSummaries && m.reactionSummaries.length) out.reactions = m.reactionSummaries.map(function (r) { return { key: r.emoji, count: r.count, mine: !!r.viewerReacted }; });
    msgs[out.id] = { sender: m.sender && m.sender.entityUrn, ts: out.ts, body: out.body };
    return out;
  }
  function toChat(c) {
    var others = (c.conversationParticipants || []).filter(function (p) { return !isMe(p); });
    var title = c.title || others.map(pname).filter(Boolean).join(", ") || "LinkedIn conversation";
    var last = (c.messages && c.messages.elements || [])[0];
    var lastMsg = last ? toMessage(last, c.entityUrn) : undefined;
    var v = { id: c.entityUrn, title: title, kind: c.groupChat ? "group" : "dm", unread: c.read === false ? 1 : 0, activity_at: c.lastActivityAt || (lastMsg && lastMsg.ts) || 0, last: lastMsg };
    if (c.state === "PENDING") v.request = true;
    chats[c.entityUrn] = v;
    return v;
  }
  function absorb(elements) {
    return (elements || []).filter(function (c) { return c && c.entityUrn; }).map(function (c) {
      var had = chats[c.entityUrn], v = toChat(c);
      if (v.last && v.last.id && !seen[v.last.id]) {
        seen[v.last.id] = 1;
        if (had) Decillion.emit("message", { chat: v.id, message: v.last });
      }
      return v;
    });
  }

  // ---- reading ----
  function sync() {
    var vars = { mailboxUrn: mailboxQ(), syncToken: S.sync || "" };
    return gql(S.sync ? Q.bySyncToken : Q.conversations, vars).then(function (r) {
      var d = r && r.data && r.data.messengerConversationsBySyncToken;
      if (!d) throw new Error("LinkedIn's answer had no conversations (its query id may have changed).");
      if (d.metadata && d.metadata.newSyncToken) { S.sync = d.metadata.newSyncToken; Decillion.emit("session", { session: S }); }
      (d.metadata && d.metadata.deletedUrns || []).forEach(function (x) { var u = x.conversation && x.conversation.entityUrn; if (u && !x.message) { delete chats[u]; Decillion.emit("chat_remove", { chat: u }); } });
      return absorb(d.elements);
    });
  }
  function poll() {
    if (polling || !S) return;
    polling = true;
    sync().then(function (cs) { cs.forEach(function (c) { Decillion.emit("chat", { chat: c }); }); Decillion.emit("status", { state: "connected" }); })
      .catch(function (e) { if (!e.auth) Decillion.emit("status", { state: "reconnecting", reason: e.message }); })
      .then(function () { polling = false; });
  }

  Decillion.register({
    loginStart: function () { return LOGIN_STEP; },
    loginStep: function (p) {
      var d = p.data || {};
      var cookie = String(d[F + "cookie_header"] || "").trim();
      if (!/JSESSIONID=/.test(cookie) || !/li_at=/.test(cookie)) return { bad_input: "The sign-in did not include LinkedIn's session cookies. Sign in again." };
      var hdr = {};
      ["sec-ch-ua", "sec-ch-ua-platform", "sec-ch-ua-mobile", "sec-ch-prefers-color-scheme"].forEach(function (k) { if (d[F + "header." + k]) hdr[k] = String(d[F + "header." + k]); });
      S = { cookie: cookie, track: String(d[F + "x_li_track"] || ""), page: String(d[F + "x_li_page_instance"] || ""), ua: String(d[F + "header.user-agent"] || ""), hdr: hdr, profile: "", name: "", sync: "" };
      bad = false;
      return call("GET", BASE + "/voyager/api/me").then(function (me) {
        var mp = me && (me.miniProfile || (me.data && me.data.miniProfile)) || {};
        var urn = String(mp.dashEntityUrn || mp.entityUrn || "");
        S.profile = urn.split(":").pop();
        if (!S.profile) throw new Error("LinkedIn did not say who this is.");
        S.name = ((mp.firstName || "") + " " + (mp.lastName || "")).trim();
        Decillion.emit("session", { session: S });
        return { process_id: "", step_id: "done", type: "complete", login_id: S.name || "LinkedIn" };
      }).catch(function (e) {
        if (e.auth) return { bad_input: "LinkedIn did not accept that sign-in." };
        throw e;
      });
    },
    loginCancel: function () { S = null; },
    connect: function (p) {
      if (p.session) S = p.session;
      if (!S) throw new Error("Not signed in.");
      bad = false;
      return call("GET", BASE + "/voyager/api/me").then(function () { Decillion.emit("status", { state: "connected" }); timer = setInterval(poll, 15000); });
    },
    disconnect: function () { clearInterval(timer); timer = null; S = null; chats = {}; seen = {}; msgs = {}; },
    chats: function () { S.sync = ""; return sync().then(function (cs) { return cs; }); },
    history: function (p) {
      var before = p.before ? Number(p.before) : Date.now() + 60000, limit = Math.min(p.limit || 40, 100);
      return gql(Q.messagesBefore, { deliveredAt: String(before), conversationUrn: enc(p.chat), countBefore: String(limit), countAfter: "0" }).then(function (r) {
        var d = r && r.data && r.data.messengerMessagesByAnchorTimestamp;
        if (!d) throw new Error("LinkedIn's answer had no messages (its query id may have changed).");
        var ms = (d.elements || []).map(function (m) { return toMessage(m, p.chat); }).filter(function (m) { return !p.before || m.ts < before; }).sort(function (a, b) { return a.ts - b.ts; });
        return { messages: ms, next: ms.length >= limit ? String(ms[0].ts) : undefined };
      });
    },
    send: function (p) {
      if (p.media) throw new Error("Sending files to LinkedIn is not supported on this device yet.");
      if (p.edit_of) return call("POST", MSGS + "/" + enc(p.edit_of), { accept: "application/json" }, { patch: { $set: { body: { text: p.text } } } }).then(function () { return { event_id: p.edit_of }; });
      var render = [];
      if (p.reply_to && msgs[p.reply_to]) {
        var o = msgs[p.reply_to];
        render.push({ repliedMessageContent: { originalSenderUrn: o.sender, originalSendAt: o.ts, originalMessageUrn: p.reply_to, messageBody: { text: o.body, attributes: [] } } });
      }
      var token = p.txn || Math.random().toString(36).slice(2) + Date.now().toString(36);
      var track = ""; for (var i = 0; i < 16; i++) track += "abcdefghijklmnopqrstuvwxyz0123456789".charAt(Math.floor(Math.random() * 36));
      var payload = { message: { body: { text: p.text, attributes: [] }, renderContentUnions: render, conversationUrn: p.chat, originToken: token }, mailboxUrn: mailbox(), trackingId: track, dedupeByClientGeneratedToken: false };
      return call("POST", MSGS + "?action=createMessage", PLAIN, payload).then(function (r) { var m = r && r.value; var id = m && m.entityUrn || token; seen[id] = 1; return { event_id: id }; });
    },
    "delete": function (p) { return call("POST", MSGS + "?action=recall", { accept: "application/json" }, { messageUrn: p.event }).then(function () { return null; }); },
    react: function (p) { return call("POST", MSGS + "?action=" + (p.on ? "reactWithEmoji" : "unreactWithEmoji"), PLAIN, { messageUrn: p.event, emoji: p.key }).then(function () { return null; }); },
    read: function (p) {
      var c = chats[p.chat]; if (c) c.unread = 0;
      var entities = {}; entities[p.chat] = { patch: { $set: { read: true } } };
      var extra = { "content-type": "text/plain;charset=UTF-8", accept: "application/json", origin: BASE };
      return call("POST", CONVS + "?ids=List(" + enc(p.chat) + ")", extra, { entities: entities }).then(function () { return null; }, function (e) { if (e.auth) throw e; return null; });
    }
  });
})();
