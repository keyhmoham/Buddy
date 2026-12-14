/* Zulip (REST API + event queues). Protocol: https://zulip.com/api/. Licence: no code is bundled; the API is open. */
(function () {
  "use strict";
  var S = null; // { server, email, key }
  var queue = null, running = false, chats = {};
  var EMOJI = { "👍": "thumbs_up", "❤️": "heart", "😂": "joy", "😮": "open_mouth", "😢": "cry", "🙏": "pray", "🎉": "tada", "🔥": "fire" };
  var CODE = { thumbs_up: "1f44d", heart: "2764", joy: "1f602", open_mouth: "1f62e", cry: "1f622", pray: "1f64f", tada: "1f389", fire: "1f525" };

  function form(o) { return Object.keys(o).filter(function (k) { return o[k] != null; }).map(function (k) { return encodeURIComponent(k) + "=" + encodeURIComponent(typeof o[k] === "string" ? o[k] : JSON.stringify(o[k])); }).join("&"); }
  function api(method, path, params, timeoutMs) {
    var url = S.server + "/api/v1" + path, init = { method: method, headers: { authorization: "Basic " + btoa(S.email + ":" + S.key) }, timeoutMs: timeoutMs };
    if (method === "GET" || method === "DELETE") { if (params) url += "?" + form(params); }
    else { init.headers["content-type"] = "application/x-www-form-urlencoded"; init.body = form(params || {}); }
    return fetch(url, init).then(function (r) { return r.json().then(function (v) { if (!r.ok || v.result === "error") { var e = new Error(v.msg || "HTTP " + r.status); e.status = r.status; e.code = v.code; throw e; } return v; }); });
  }
  function origin(raw) {
    var u = String(raw || "").trim();
    if (!/^https:\/\//i.test(u)) u = "https://" + u.replace(/^http:\/\//i, "");
    return u.replace(/\/+$/, "").replace(/^(https:\/\/)([^/]+)/i, function (_, a, host) { return a + host.toLowerCase(); });
  }

  var users = {};
  function who(id, name) { return { id: String(id), name: name || (users[id] && users[id].full_name) || String(id), me: S && id === S.userId }; }
  function dmKey(m) { return "dm:" + (m.display_recipient || []).map(function (u) { return u.id; }).sort(function (a, b) { return a - b; }).join(","); }
  // A stream is many conversations: one chat per topic, as Zulip itself reads them.
  function chatKey(m) { return m.type === "stream" ? "t:" + m.stream_id + ":" + encodeURIComponent(m.subject || "") : dmKey(m); }
  function toMessage(m) {
    var rs = {};
    (m.reactions || []).forEach(function (r) { var k = r.reaction_type === "unicode_emoji" ? String.fromCodePoint.apply(null, r.emoji_code.split("-").map(function (h) { return parseInt(h, 16); })) : ":" + r.emoji_name + ":"; var e = rs[k] || (rs[k] = { key: k, count: 0, mine: false }); e.count++; if (r.user_id === S.userId) e.mine = true; });
    // Uploaded files arrive as relative links; make them addresses that open.
    var body = (m.content || "").split("](/user_uploads/").join("](" + S.server + "/user_uploads/");
    return { id: String(m.id), chat_id: chatKey(m), sender: who(m.sender_id, m.sender_full_name), kind: "text", body: body, ts: m.timestamp * 1000, edited: !!m.last_edit_timestamp, reactions: Object.keys(rs).map(function (k) { return rs[k]; }) };
  }
  // Everyone but me; a note to myself is addressed to me.
  function recipientsOf(m) { var all = m.display_recipient || [], others = all.filter(function (u) { return u.id !== S.userId; }); return (others.length ? others : all).map(function (u) { return u.email; }); }
  function dmTitle(m) { var o = (m.display_recipient || []).filter(function (u) { return u.id !== S.userId; }); return (o.length ? o : m.display_recipient || []).map(function (u) { return u.full_name; }).join(", "); }

  function remember(m) {
    var key = chatKey(m), msg = toMessage(m);
    var c = chats[key] || (chats[key] = { id: key, kind: m.type === "stream" ? "channel" : (m.display_recipient || []).length > 2 ? "group" : "dm", title: m.type === "stream" ? "#" + m.display_recipient + " › " + (m.subject || "(no topic)") : dmTitle(m), unread: 0, activity_at: 0, recipients: m.type === "stream" ? m.display_recipient : recipientsOf(m), stream: m.stream_id, topic: m.subject });
    if (msg.ts >= c.activity_at) { c.last = msg; c.activity_at = msg.ts; }
    return { key: key, msg: msg };
  }
  function view(c) { return { id: c.id, title: c.title, kind: c.kind, unread: c.unread, last: c.last, activity_at: c.activity_at }; }

  function pump() {
    if (running || !S) return; running = true;
    (function loop(last) {
      if (!S) { running = false; return; }
      api("GET", "/events", { queue_id: queue.id, last_event_id: last }, 100000).then(function (r) {
        var next = last;
        (r.events || []).forEach(function (e) {
          next = Math.max(next, e.id);
          if (e.type === "message") { var x = remember(e.message); if (!e.message.sender_id || e.message.sender_id !== S.userId) chats[x.key].unread++; Decillion.emit("chat", { chat: view(chats[x.key]) }); Decillion.emit("message", { chat: x.key, message: x.msg }); }
        });
        Decillion.emit("status", { state: "connected" });
        loop(next);
      }, function (e) {
        if (e.code === "BAD_EVENT_QUEUE_ID") { running = false; return register().then(pump); }
        Decillion.emit("status", { state: "reconnecting", reason: e.message });
        setTimeout(function () { loop(last); }, 5000);
      });
    })(queue.last);
  }
  function register() {
    return api("POST", "/register", { event_types: ["message"], apply_markdown: false, client_gravatar: false }).then(function (r) { queue = { id: r.queue_id, last: r.last_event_id }; S.userId = r.user_id; });
  }
  // What is on screen at first: the latest messages of the person's home view (direct messages and the streams they follow), grouped
  // into chats. A stream's topics that have had no message in those are not listed until one arrives.
  function recent() {
    return api("GET", "/messages", { anchor: "newest", num_before: 300, num_after: 0, apply_markdown: false, narrow: [{ operator: "in", operand: "home" }] }).then(function (r) {
      r.messages.forEach(remember);
      return Object.keys(chats).map(function (k) { return view(chats[k]); });
    });
  }

  // POST /user_uploads, a multipart form with one file; the answer names the uploaded file's path.
  function upload(media) {
    var boundary = "----decillion" + Math.random().toString(16).slice(2);
    var enc = new TextEncoder();
    var head = enc.encode("--" + boundary + "\r\nContent-Disposition: form-data; name=\"file\"; filename=\"" + media.name.replace(/["\r\n]/g, "_") + "\"\r\nContent-Type: " + (media.mime || "application/octet-stream") + "\r\n\r\n");
    var tail = enc.encode("\r\n--" + boundary + "--\r\n");
    var file = Decillion.unb64(media.b64);
    var body = new Uint8Array(head.length + file.length + tail.length);
    body.set(head, 0); body.set(file, head.length); body.set(tail, head.length + file.length);
    return fetch(S.server + "/api/v1/user_uploads", { method: "POST", headers: { authorization: "Basic " + btoa(S.email + ":" + S.key), "content-type": "multipart/form-data; boundary=" + boundary }, body: body, timeoutMs: 120000 }).then(function (r) {
      return r.json().then(function (v) { if (!r.ok || v.result === "error") throw new Error(v.msg || "The upload failed"); return v.url || v.uri; });
    });
  }

  Decillion.register({
    loginStart: function (p) {
      var key = p.flow === "api_key";
      return { process_id: "", step_id: "creds", type: "user_input",
        instructions: key ? "Paste your API key from Zulip → Personal settings → Account & privacy → Manage your API key. Use this if your organisation signs in with Google, GitHub or single sign-on." : "Sign in with the email and password of your Zulip account. The password is used once to get an API key, and only the key is kept on this device.",
        fields: [{ id: "server", type: "url", name: "Zulip address", placeholder: "yourorg.zulipchat.com" }, { id: "email", type: "email", name: "Email" }, key ? { id: "key", type: "token", name: "API key" } : { id: "password", type: "password", name: "Password" }] };
    },
    loginStep: function (p) {
      var d = p.data || {}, server = origin(d.server);
      return Decillion.allow(server).then(function () {
        S = { server: server, email: String(d.email).trim(), key: d.key || "" };
        if (d.key) return { api_key: d.key, email: S.email };
        return fetch(server + "/api/v1/fetch_api_key", { method: "POST", headers: { "content-type": "application/x-www-form-urlencoded" }, body: form({ username: S.email, password: d.password }) }).then(function (r) { return r.json().then(function (v) { if (v.result !== "success") { var e = new Error(v.msg || "Login failed"); e.bad = true; throw e; } return v; }); });
      }).then(function (v) {
        S.key = v.api_key; S.email = v.email || S.email;
        return api("GET", "/users/me");
      }).then(function (me) {
        S.userId = me.user_id;
        Decillion.emit("session", { session: S });
        return { process_id: "", step_id: "done", type: "complete", login_id: me.full_name + " · " + server.replace("https://", "") };
      }).catch(function (e) {
        if (e.bad || e.status === 401) return { bad_input: e.bad ? e.message : "That email or key was not accepted." };
        throw e;
      });
    },
    loginCancel: function () { S = null; },
    connect: function (p) {
      S = p.session; if (!S) throw new Error("Not signed in.");
      return Decillion.allow(S.server).then(register).then(function () { pump(); });
    },
    disconnect: function () { S = null; },
    chats: function () { return recent(); },
    history: function (p) {
      var c = chats[p.chat];
      var narrow = c.kind === "channel" ? [{ operator: "stream", operand: c.recipients }, { operator: "topic", operand: c.topic }] : [{ operator: "dm", operand: c.recipients }];
      return api("GET", "/messages", { anchor: p.before || "newest", num_before: Math.min(p.limit || 40, 100) + (p.before ? 1 : 0), num_after: 0, apply_markdown: false, narrow: narrow }).then(function (r) {
        var ms = r.messages.filter(function (m) { return !p.before || String(m.id) !== String(p.before); });
        var first = ms[0];
        return { messages: ms.map(toMessage), next: r.found_oldest || !first ? undefined : String(first.id) };
      });
    },
    send: function (p) {
      var c = chats[p.chat];
      if (p.edit_of) return api("PATCH", "/messages/" + p.edit_of, { content: p.text }).then(function () { return { event_id: p.edit_of }; });
      var send = function (content) {
        var body = c.kind === "channel" ? { type: "stream", to: c.stream, topic: c.topic, content: content } : { type: "direct", to: c.recipients, content: content };
        return api("POST", "/messages", body).then(function (r) { return { event_id: String(r.id) }; });
      };
      if (!p.media) return send(p.text);
      return upload(p.media).then(function (uri) { return send((p.text ? p.text + "\n" : "") + "[" + p.media.name.replace(/[\[\]]/g, "") + "](" + uri + ")"); });
    },
    "delete": function (p) { return api("DELETE", "/messages/" + p.event).then(function () { return null; }); },
    react: function (p) {
      var name = EMOJI[p.key]; if (!name) throw new Error("Zulip reactions here support: " + Object.keys(EMOJI).join(" "));
      return api(p.on ? "POST" : "DELETE", "/messages/" + p.event + "/reactions", { emoji_name: name, emoji_code: CODE[name], reaction_type: "unicode_emoji" }).then(function () { return null; });
    },
    read: function (p) {
      var c = chats[p.chat]; if (!c) return null; c.unread = 0;
      if (c.kind === "channel") return api("POST", "/mark_topic_as_read", { stream_id: c.stream, topic_name: c.topic }).then(function () { return null; }, function () { return null; });
      return api("POST", "/messages/flags/narrow", { anchor: "newest", num_before: 500, num_after: 0, narrow: [{ operator: "dm", operand: c.recipients }], op: "add", flag: "read" }).then(function () { return null; }, function () { return null; });
    }
  });
})();
