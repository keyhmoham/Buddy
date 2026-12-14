/* X (Twitter) direct messages, on the device: the classic (not end-to-end encrypted) DM endpoints only. Protocol notes (endpoints,
 * query flags, payload shapes, the public web bearer token) were learned from reading mautrix-twitter v0.2609.0 (AGPL-3.0); no code
 * is copied, this is an independent client. NOT verified against a live X account.
 * NOT supported: X's encrypted chats ("XChat": end-to-end keys recovered with a PIN through Juicebox). Those conversations cannot be
 * read or answered here. Also not done: the x-client-transaction-id signature the web client computes from the page (the plugin
 * sends the same placeholder the bridge falls back to when it cannot sign; X may refuse requests that need the real one).
 * X's terms forbid unofficial clients. Runs only where the host can send Cookie, Origin and Referer headers (the phone apps). */
(function () {
  "use strict";
  var BASE = "https://x.com";
  var BEARER = "Bearer AAAAAAAAAAAAAAAAAAAAANRILgAAAAAAnNwIzUejRCOuH5E6I8xnZz4puTs%3D1Zv7ttfk8LF81IUq16cHjhLTvJu4FA33AGWWjCpTnA";
  var LOGIN_STEP = {
    "process_id": "",
    "step_id": "cookies",
    "type": "cookies",
    "instructions": "Sign in to X in the window that opens. The app reads the session from the page; nothing is typed here.",
    "cookies": {
      "url": "https://x.com/i/flow/login",
      "fields": [
        {
          "id": "ct0",
          "required": true,
          "sources": [
            {
              "type": "cookie",
              "name": "ct0"
            }
          ]
        },
        {
          "id": "auth_token",
          "required": true,
          "sources": [
            {
              "type": "cookie",
              "name": "auth_token"
            }
          ]
        },
        {
          "id": "twid",
          "required": true,
          "sources": [
            {
              "type": "cookie",
              "name": "twid"
            }
          ]
        },
        {
          "id": "user-agent",
          "sources": [
            {
              "type": "request_header",
              "name": "User-Agent",
              "request_url_regex": "https://x.com"
            }
          ]
        }
      ],
      "extract_js": "Promise.resolve({\"user-agent\": navigator.userAgent})"
    }
  };
  var UA = "Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/141.0.0.0 Safari/537.36";
  var S = null;                  // { ct0, auth, me, ua, cursor, uuid }
  var chats = {}, users = {}, seen = {}, timer = null, polling = false, bad = false;

  var QUERY = {
    nsfw_filtering_enabled: "false", filter_low_quality: "true", include_quality: "all", include_profile_interstitial_type: "1", include_blocking: "1",
    include_conversation_info: "true", include_blocked_by: "1", include_followed_by: "1", include_want_retweets: "1", include_mute_edge: "1", include_can_dm: "1",
    include_can_media_tag: "1", include_ext_is_blue_verified: "1", include_ext_verified_type: "1", include_ext_profile_image_shape: "1", skip_status: "1",
    dm_secret_conversations_enabled: "false", krs_registration_enabled: "false", cards_platform: "Web-12", include_cards: "1", include_ext_alt_text: "true",
    include_ext_limited_action_results: "true", include_quote_count: "true", include_reply_count: "1", tweet_mode: "extended", include_ext_views: "true", dm_users: "true",
    include_groups: "true", include_inbox_timelines: "true", include_ext_media_color: "true", supports_reactions: "true", supports_edit: "true",
    include_ext_edit_control: "true", ext: "mediaColor,altText,businessAffiliationsLabel,mediaStats,highlightedLabel,parodyCommentaryFanLabel,voiceInfo,birdwatchPivot,superFollowMetadata,unmentionInfo,editControl,article"
  };
  function qs(extra) {
    var o = {}; Object.keys(QUERY).forEach(function (k) { o[k] = QUERY[k]; }); Object.keys(extra || {}).forEach(function (k) { o[k] = extra[k]; });
    return Object.keys(o).map(function (k) { return encodeURIComponent(k) + "=" + encodeURIComponent(o[k]); }).join("&");
  }
  function headers(referer, extra) {
    var h = { authorization: BEARER, cookie: "auth_token=" + S.auth + "; ct0=" + S.ct0, "x-csrf-token": S.ct0, "x-twitter-auth-type": "OAuth2Session", "x-twitter-active-user": "yes",
      "x-twitter-client-language": "en", "x-client-uuid": S.uuid, "x-client-transaction-id": "ZToA", accept: "*/*", "user-agent": S.ua || UA, origin: BASE, referer: referer || BASE + "/messages" };
    Object.keys(extra || {}).forEach(function (k) { h[k] = extra[k]; });
    return h;
  }
  function call(method, path, referer, body, extra) {
    var init = { method: method, headers: headers(referer, extra) };
    if (body !== undefined) init.body = typeof body === "string" ? body : JSON.stringify(body);
    return fetch(BASE + path, init).then(function (res) {
      return res.text().then(function (t) {
        if (res.status >= 300) {
          var e = new Error("X answered " + res.status); e.status = res.status;
          if (res.status === 401 || res.status === 403) { e.auth = true; if (!bad) { bad = true; Decillion.emit("status", { state: "error", reason: "X signed this device out. Connect X again." }); } }
          throw e;
        }
        return t ? JSON.parse(t) : null;
      });
    });
  }
  function uuid() { return "xxxxxxxx-xxxx-4xxx-yxxx-xxxxxxxxxxxx".replace(/[xy]/g, function (c) { var r = Math.random() * 16 | 0; return (c === "x" ? r : (r & 3) | 8).toString(16); }); }

  function userName(id) { var u = users[id]; return id === S.me ? "Me" : u ? u.name || u.screen_name || id : id; }
  function absorbUsers(m) { Object.keys(m || {}).forEach(function (id) { users[id] = m[id]; }); }
  function toMessage(m, chat) {
    var d = m.message_data || {}, att = d.attachment || {}, kind = "text", body = d.text || "";
    if (att.photo) { kind = "image"; body = body.replace(/\s*https:\/\/t\.co\/\S+$/, "") || "[photo]"; }
    else if (att.video || att.animated_gif) { kind = "file"; body = body.replace(/\s*https:\/\/t\.co\/\S+$/, "") || "[video]"; }
    else if (att.tweet) body = body || "[shared post]";
    var out = { id: String(m.id || d.id), chat_id: chat, sender: { id: d.sender_id || "", name: userName(d.sender_id), me: d.sender_id === S.me }, kind: kind, body: body, ts: Number(d.time || m.time) || 0, edited: (d.edit_count || 0) > 0 };
    if (d.reply_data && d.reply_data.id) out.reply_to = String(d.reply_data.id);
    var rx = {};
    (m.message_reactions || []).forEach(function (r) { var k = r.emoji_reaction || r.reaction_key; var e = rx[k] || (rx[k] = { key: k, count: 0, mine: false }); e.count++; if (r.sender_id === S.me) e.mine = true; });
    if (Object.keys(rx).length) out.reactions = Object.keys(rx).map(function (k) { return rx[k]; });
    return out;
  }
  function title(c) {
    if (c.name) return c.name;
    var others = (c.participants || []).filter(function (p) { return p.user_id !== S.me; }).map(function (p) { return userName(p.user_id); });
    return others.join(", ") || "X conversation";
  }
  function toChat(c, last) {
    var prev = chats[c.conversation_id] || {};
    var v = { id: c.conversation_id, title: title(c), kind: c.type === "GROUP_DM" ? "group" : "dm", unread: 0, activity_at: Number(c.sort_timestamp) || prev.activity_at || 0, last: last || prev.last };
    var lastIsOther = v.last && !v.last.sender.me;
    v.unread = lastIsOther && c.last_read_event_id && c.sort_event_id && c.last_read_event_id !== c.sort_event_id ? 1 : 0;
    if (c.trusted === false) v.request = true;
    v.read_event = c.sort_event_id || prev.read_event;
    chats[v.id] = v;
    return v;
  }
  function entries(state) { return (state.entries || []).map(function (e) { return e.message ? e.message : null; }).filter(Boolean); }
  function view(c) { return { id: c.id, title: c.title, kind: c.kind, unread: c.unread, activity_at: c.activity_at, last: c.last, request: c.request }; }
  function ingest(state, announce) {
    absorbUsers(state.users);
    var latest = {};
    entries(state).forEach(function (m) { var cur = latest[m.conversation_id]; if (!cur || Number(m.time) >= Number(cur.time)) latest[m.conversation_id] = m; });
    var out = [];
    Object.keys(state.conversations || {}).forEach(function (id) {
      var c = state.conversations[id], m = latest[id], last = m ? toMessage(m, id) : undefined, v = toChat(c, last);
      if (last && !seen[last.id]) { seen[last.id] = 1; if (announce) Decillion.emit("message", { chat: id, message: last }); }
      out.push(v);
    });
    return out;
  }
  function poll() {
    if (polling || !S || !S.cursor) return;
    polling = true;
    call("GET", "/i/api/1.1/dm/user_updates.json?" + qs({ cursor: S.cursor, count: "50" }), null, undefined).then(function (r) {
      var ev = r.user_events || {};
      if (ev.cursor && ev.cursor !== S.cursor) { S.cursor = ev.cursor; Decillion.emit("session", { session: S }); }
      ingest(ev, true).forEach(function (c) { Decillion.emit("chat", { chat: view(c) }); });
      Decillion.emit("status", { state: "connected" });
    }).catch(function (e) { if (!e.auth) Decillion.emit("status", { state: "reconnecting", reason: e.message }); }).then(function () { polling = false; });
  }

  Decillion.register({
    loginStart: function () { return LOGIN_STEP; },
    loginStep: function (p) {
      var d = p.data || {}, twid = decodeURIComponent(String(d.twid || "")), id = /u=(\d+)/.exec(twid);
      if (!d.ct0 || !d.auth_token || !id) return { bad_input: "The sign-in did not include X's session cookies. Sign in again." };
      S = { ct0: String(d.ct0), auth: String(d.auth_token), me: id[1], ua: String(d["user-agent"] || ""), cursor: "", uuid: uuid() };
      bad = false;
      return call("GET", "/i/api/1.1/dm/inbox_initial_state.json?" + qs(), null, undefined).then(function (r) {
        var st = r.inbox_initial_state || {};
        absorbUsers(st.users);
        S.cursor = st.cursor || "";
        var name = users[S.me] && users[S.me].screen_name;
        Decillion.emit("session", { session: S });
        return { process_id: "", step_id: "done", type: "complete", login_id: name ? "@" + name : "X " + S.me };
      }).catch(function (e) { if (e.auth) return { bad_input: "X did not accept that sign-in." }; throw e; });
    },
    loginCancel: function () { S = null; },
    connect: function (p) {
      if (p.session) S = p.session;
      if (!S) throw new Error("Not signed in.");
      bad = false;
      return call("GET", "/i/api/1.1/dm/inbox_initial_state.json?" + qs(), null, undefined).then(function (r) {
        var st = r.inbox_initial_state || {}; absorbUsers(st.users); if (st.cursor) S.cursor = st.cursor;
        Decillion.emit("status", { state: "connected" });
        timer = setInterval(poll, 10000);
      });
    },
    disconnect: function () { clearInterval(timer); timer = null; S = null; chats = {}; users = {}; seen = {}; },
    chats: function () {
      return call("GET", "/i/api/1.1/dm/inbox_initial_state.json?" + qs(), null, undefined).then(function (r) {
        var st = r.inbox_initial_state || {}; if (st.cursor) S.cursor = st.cursor;
        return ingest(st, false).map(view);
      });
    },
    history: function (p) {
      var extra = { context: p.before ? "FETCH_DM_CONVERSATION_HISTORY" : "FETCH_DM_CONVERSATION" };
      if (p.before) extra.max_id = p.before;
      return call("GET", "/i/api/1.1/dm/conversation/" + encodeURIComponent(p.chat) + ".json?" + qs(extra), BASE + "/messages/" + p.chat, undefined).then(function (r) {
        var tl = r.conversation_timeline || {}; absorbUsers(tl.users);
        var ms = entries(tl).filter(function (m) { return m.conversation_id === p.chat; }).map(function (m) { return toMessage(m, p.chat); }).sort(function (a, b) { return a.ts - b.ts; });
        return { messages: ms, next: tl.status === "HAS_MORE" && tl.min_entry_id ? String(tl.min_entry_id) : undefined };
      });
    },
    send: function (p) {
      if (p.media) throw new Error("Sending files to X is not supported on this device yet.");
      if (p.edit_of) throw new Error("Editing X messages is not supported on this device yet.");
      var body = { conversation_id: p.chat, recipient_ids: false, request_id: p.txn || uuid(), text: p.text, cards_platform: "Web-12", include_cards: 1, include_quote_count: true, dm_users: false, audio_only_media_attachment: false };
      if (p.reply_to) body.reply_to_dm_id = p.reply_to;
      var path = "/i/api/1.1/dm/new2.json?" + qs({ ext: QUERY.ext.replace(",businessAffiliationsLabel", "").replace(",parodyCommentaryFanLabel", "") });
      return call("POST", path, BASE + "/messages/" + p.chat, body, { "content-type": "application/json" }).then(function (r) {
        var first = (r.entries || []).map(function (e) { return e.message; }).filter(Boolean)[0];
        var id = first ? String(first.id) : body.request_id; seen[id] = 1; return { event_id: id };
      });
    },
    "delete": function () { throw new Error("Deleting X messages is not supported on this device yet."); },
    react: function () { throw new Error("Reactions to X messages are not supported on this device yet."); },
    read: function (p) {
      var c = chats[p.chat]; if (c) c.unread = 0;
      if (!c || !c.read_event) return null;
      return call("POST", "/i/api/1.1/dm/conversation/" + encodeURIComponent(p.chat) + "/mark_read.json", null, "conversationId=" + encodeURIComponent(p.chat) + "&last_read_event_id=" + encodeURIComponent(c.read_event), { "content-type": "application/x-www-form-urlencoded" })
        .then(function () { return null; }, function (e) { if (e.auth) throw e; return null; });
    }
  });
})();
