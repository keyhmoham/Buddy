/* Bluesky (AT Protocol) direct messages. Protocol: https://docs.bsky.app (chat.bsky.convo.*). Licence: Apache-2.0 OR MIT (the protocol is open; no code is bundled). */
(function () {
  "use strict";
  var PUBLIC = "https://public.api.bsky.app";
  var CHAT_PROXY = "did:web:api.bsky.chat#bsky_chat";
  var S = null;        // { did, handle, pds, accessJwt, refreshJwt }
  var timer = null, cursor = null, chats = {}, polling = false;
  var login = null;

  function q(o) { return Object.keys(o).filter(function (k) { return o[k] != null; }).map(function (k) { return encodeURIComponent(k) + "=" + encodeURIComponent(o[k]); }).join("&"); }
  function json(res) { return res.text().then(function (t) { var v = null; try { v = t ? JSON.parse(t) : null; } catch (e) {} if (!res.ok) { var err = new Error((v && (v.message || v.error)) || "HTTP " + res.status); err.status = res.status; err.code = v && v.error; throw err; } return v; }); }
  function raw(base, nsid, opts, jwt, chat) {
    var headers = { accept: "application/json" };
    if (jwt) headers.authorization = "Bearer " + jwt;
    if (chat) headers["atproto-proxy"] = CHAT_PROXY;
    var url = base + "/xrpc/" + nsid + (opts.query ? "?" + q(opts.query) : "");
    var init = { method: opts.body ? "POST" : "GET", headers: headers };
    if (opts.body) { headers["content-type"] = "application/json"; init.body = JSON.stringify(opts.body); }
    return fetch(url, init).then(json);
  }
  function xrpc(nsid, opts, chat) {
    opts = opts || {};
    return raw(S.pds, nsid, opts, S.accessJwt, chat).catch(function (err) {
      if (err.status !== 400 && err.status !== 401 || (err.code !== "ExpiredToken" && err.status !== 401)) throw err;
      // The access token lasts minutes: renew it with the refresh token (a POST with no body) and try once more.
      return fetch(S.pds + "/xrpc/com.atproto.server.refreshSession", { method: "POST", headers: { authorization: "Bearer " + S.refreshJwt } }).then(json).then(function (s) {
        S.accessJwt = s.accessJwt; S.refreshJwt = s.refreshJwt;
        Decillion.emit("session", { session: S });
        return raw(S.pds, nsid, opts, S.accessJwt, chat);
      });
    });
  }

  // handle -> DID -> the account's own server (a PDS), so accounts on any server work, not only bsky.social
  function resolvePds(handle) {
    return raw(PUBLIC, "com.atproto.identity.resolveHandle", { query: { handle: handle } }).then(function (r) {
      var did = r.did;
      var url = did.indexOf("did:plc:") === 0 ? "https://plc.directory/" + did : did.indexOf("did:web:") === 0 ? "https://" + did.slice(8) + "/.well-known/did.json" : null;
      if (!url) throw new Error("This account's identifier is not supported.");
      return fetch(url).then(json).then(function (doc) {
        var svc = (doc.service || []).filter(function (s) { return /#atproto_pds$/.test(s.id); })[0];
        if (!svc) throw new Error("Could not find this account's server.");
        return { did: did, pds: svc.serviceEndpoint.replace(/\/$/, "") };
      });
    });
  }

  function me(did) { return S && did === S.did; }
  function member(c, did) { return (c.members || []).filter(function (m) { return m.did === did; })[0]; }
  function sender(c, did) {
    var m = member(c, did) || {};
    return { id: did, name: m.displayName || m.handle || did, avatar: m.avatar, me: me(did) };
  }
  function toMessage(c, m) {
    if (!m || m.$type && /deletedMessageView/.test(m.$type)) return null;
    var reactions = {};
    (m.reactions || []).forEach(function (r) {
      var e = reactions[r.value] || (reactions[r.value] = { key: r.value, count: 0, mine: false });
      e.count++; if (me(r.sender && r.sender.did)) e.mine = true;
    });
    return { id: m.id, chat_id: c.id, sender: sender(c, m.sender && m.sender.did), kind: "text", body: m.text || "", ts: Date.parse(m.sentAt) || 0, reactions: Object.keys(reactions).map(function (k) { return reactions[k]; }) };
  }
  function toChat(c) {
    chats[c.id] = c;
    var other = (c.members || []).filter(function (m) { return !me(m.did); });
    var last = toMessage(c, c.lastMessage);
    return {
      id: c.id, title: other.map(function (m) { return m.displayName || m.handle; }).join(", ") || "Chat", avatar: other[0] && other[0].avatar,
      kind: (c.members || []).length > 2 ? "group" : "dm", members: (c.members || []).length, unread: c.unreadCount || 0, last: last || undefined,
      activity_at: last ? last.ts : 0, request: c.status === "request"
    };
  }

  function loadAll(next, acc) {
    return xrpc("chat.bsky.convo.listConvos", { query: { limit: 100, cursor: next } }, true).then(function (r) {
      acc = acc.concat(r.convos || []);
      return r.cursor && acc.length < 500 ? loadAll(r.cursor, acc) : acc;
    });
  }

  // New messages arrive through the event log; the app is a client that polls it while it is open.
  function poll() {
    if (polling || !S) return; polling = true;
    xrpc("chat.bsky.convo.getLog", { query: { cursor: cursor || undefined } }, true).then(function (r) {
      if (r.cursor) cursor = r.cursor;
      (r.logs || []).forEach(function (l) {
        var t = l.$type || "", c = chats[l.convoId];
        if (/logCreateMessage|logDeleteMessage|logAddReaction|logRemoveReaction/.test(t)) {
          if (!c) return refreshChats();
          var m = toMessage(c, l.message);
          if (!m) return;
          if (/logCreateMessage/.test(t)) { c.lastMessage = l.message; if (!me(l.message.sender && l.message.sender.did)) c.unreadCount = (c.unreadCount || 0) + 1; Decillion.emit("chat", { chat: toChat(c) }); }
          Decillion.emit("message", { chat: l.convoId, message: m });
        } else if (/logBeginConvo|logAcceptConvo|logLeaveConvo/.test(t)) refreshChats();
      });
      Decillion.emit("status", { state: "connected" });
    }).catch(function (e) { Decillion.emit("status", { state: "reconnecting", reason: e.message }); }).then(function () { polling = false; });
  }
  function refreshChats() { loadAll(null, []).then(function (cs) { cs.forEach(function (c) { Decillion.emit("chat", { chat: toChat(c) }); }); }).catch(function () {}); }

  Decillion.register({
    loginStart: function (p) {
      return { process_id: "", step_id: "creds", type: "user_input",
        instructions: "Sign in with your Bluesky handle and an app password. Create one at bsky.app → Settings → Privacy and security → App passwords, and switch on “Allow access to your direct messages”. Your main password is never needed and is not stored.",
        fields: [
          { id: "handle", type: "username", name: "Handle", placeholder: "you.bsky.social" },
          { id: "password", type: "password", name: "App password", placeholder: "xxxx-xxxx-xxxx-xxxx", pattern: "^[A-Za-z0-9]{4}(-[A-Za-z0-9]{4}){3}$" }
        ] };
    },
    loginStep: function (p) {
      var d = p.data || {};
      var handle = String(d.handle || "").trim().replace(/^@/, "").toLowerCase();
      return resolvePds(handle).then(function (r) {
        return Decillion.allow(r.pds).then(function () {
          return raw(r.pds, "com.atproto.server.createSession", { body: { identifier: handle, password: d.password } });
        }).then(function (s) {
          S = { did: s.did, handle: s.handle, pds: r.pds, accessJwt: s.accessJwt, refreshJwt: s.refreshJwt };
          Decillion.emit("session", { session: S });
          return { process_id: "", step_id: "done", type: "complete", login_id: "@" + s.handle };
        });
      }).catch(function (e) {
        if (e.status === 401 || e.code === "AuthenticationRequired") return { bad_input: "That handle or app password was not accepted." };
        throw e;
      });
    },
    loginCancel: function () { S = null; },
    connect: function (p) {
      if (p.session) S = p.session;
      if (!S) throw new Error("Not signed in.");
      return Decillion.allow(S.pds).then(function () { return xrpc("com.atproto.server.getSession"); }).then(function () {
        Decillion.emit("status", { state: "connected" });
        timer = setInterval(poll, 6000);
      });
    },
    disconnect: function () { clearInterval(timer); var s = S; S = null; if (s) return fetch(s.pds + "/xrpc/com.atproto.server.deleteSession", { method: "POST", headers: { authorization: "Bearer " + s.refreshJwt } }).catch(function () {}); },
    chats: function () {
      return loadAll(null, []).then(function (cs) {
        var out = cs.map(toChat);
        return xrpc("chat.bsky.convo.getLog", {}, true).then(function (r) { cursor = r.cursor || null; return out; }, function () { return out; });
      });
    },
    history: function (p) {
      var c = chats[p.chat];
      return xrpc("chat.bsky.convo.getMessages", { query: { convoId: p.chat, limit: Math.min(p.limit || 40, 100), cursor: p.before || undefined } }, true).then(function (r) {
        return { messages: (r.messages || []).map(function (m) { return toMessage(c, m); }).filter(Boolean).reverse(), next: r.cursor };
      });
    },
    send: function (p) {
      if (p.edit_of) throw new Error("Bluesky messages cannot be edited.");
      return xrpc("chat.bsky.convo.sendMessage", { body: { convoId: p.chat, message: { text: p.text } } }, true).then(function (m) { return { event_id: m.id }; });
    },
    "delete": function (p) { return xrpc("chat.bsky.convo.deleteMessageForSelf", { body: { convoId: p.chat, messageId: p.event } }, true).then(function () { return null; }); },
    react: function (p) { return xrpc(p.on ? "chat.bsky.convo.addReaction" : "chat.bsky.convo.removeReaction", { body: { convoId: p.chat, messageId: p.event, value: p.key } }, true).then(function () { return null; }); },
    read: function (p) { return xrpc("chat.bsky.convo.updateRead", { body: { convoId: p.chat } }, true).then(function () { return null; }); }
  });
})();
