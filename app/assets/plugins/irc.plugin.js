/* IRC over WebSocket (IRCv3 "WebSocket support": one IRC line per text frame). Spec: https://ircv3.net/specs/extensions/websocket. No code bundled. */
(function () {
  "use strict";
  var S = null;           // { url, nick, pass, channels:[...] }
  var ws = null, nick = "", buf = {}, chatsById = {}, stopped = false, tries = 0, caps = {}, ready = false;
  var MAX = 300;

  function tags(raw) { var t = {}; raw.split(";").forEach(function (kv) { var i = kv.indexOf("="); t[i < 0 ? kv : kv.slice(0, i)] = i < 0 ? "" : kv.slice(i + 1).replace(/\\s/g, " ").replace(/\\:/g, ";").replace(/\\\\/g, "\\"); }); return t; }
  function parse(line) {
    var m = { tags: {}, prefix: "", cmd: "", params: [] }, rest = line;
    if (rest[0] === "@") { var i = rest.indexOf(" "); m.tags = tags(rest.slice(1, i)); rest = rest.slice(i + 1); }
    if (rest[0] === ":") { var j = rest.indexOf(" "); m.prefix = rest.slice(1, j); rest = rest.slice(j + 1); }
    var k = rest.indexOf(" :"), trailing = null;
    if (k >= 0) { trailing = rest.slice(k + 2); rest = rest.slice(0, k); }
    var parts = rest.split(" ").filter(Boolean); m.cmd = (parts.shift() || "").toUpperCase(); m.params = parts;
    if (trailing !== null) m.params.push(trailing);
    return m;
  }
  function tx(line) { if (ws && ws.readyState === 1) ws.send(line.replace(/[\r\n]+/g, " ")); }
  var nickOf = function (prefix) { return prefix.split("!")[0]; };
  var isChan = function (t) { return /^[#&+!]/.test(t); };
  function chatFor(target, from) {
    var id = isChan(target) ? target.toLowerCase() : (from || target).toLowerCase();
    var c = chatsById[id];
    if (!c) { c = chatsById[id] = { id: id, title: isChan(target) ? target : (from || target), kind: isChan(target) ? "channel" : "dm", unread: 0, activity_at: 0 }; }
    return c;
  }
  var seq = 0;
  function add(c, from, text, ts, mine) {
    var m = { id: "irc-" + ts + "-" + (++seq), chat_id: c.id, sender: { id: from.toLowerCase(), name: from, me: mine }, kind: /^\u0001ACTION /.test(text) ? "emote" : "text", body: text.replace(/^\u0001ACTION (.*?)\u0001?$/, "$1"), ts: ts };
    var b = buf[c.id] || (buf[c.id] = []); b.push(m); if (b.length > MAX) b.shift();
    c.last = m; c.activity_at = ts; if (!mine) c.unread++;
    Decillion.emit("chat", { chat: view(c) }); Decillion.emit("message", { chat: c.id, message: m });
  }
  function view(c) { return { id: c.id, title: c.title, kind: c.kind, unread: c.unread, last: c.last, activity_at: c.activity_at }; }

  function onLine(line) {
    var m = parse(line), P = m.params;
    switch (m.cmd) {
      case "PING": tx("PONG :" + (P[0] || "")); break;
      case "CAP":
        if (P[1] === "LS") { var want = ["sasl", "server-time", "echo-message", "message-tags"].filter(function (c) { return (P[P.length - 1] || "").split(" ").some(function (x) { return x.split("=")[0] === c; }); }); if (!S.pass) want = want.filter(function (c) { return c !== "sasl"; }); tx(want.length ? "CAP REQ :" + want.join(" ") : "CAP END"); }
        else if (P[1] === "ACK") { (P[P.length - 1] || "").split(" ").forEach(function (c) { caps[c] = true; }); if (caps.sasl) tx("AUTHENTICATE PLAIN"); else tx("CAP END"); }
        else if (P[1] === "NAK") tx("CAP END");
        break;
      case "AUTHENTICATE": if (P[0] === "+") tx("AUTHENTICATE " + btoa(unescape(encodeURIComponent(S.nick + "\u0000" + S.nick + "\u0000" + S.pass)))); break;
      case "903": tx("CAP END"); break;
      case "902": case "904": case "905": case "906": fail("The server did not accept the password."); break;
      case "001": nick = P[0]; ready = true; tries = 0; Decillion.emit("status", { state: "connected" }); (S.channels || []).forEach(function (ch) { tx("JOIN " + ch); }); if (onReady) { var f = onReady; onReady = null; f(); } break;
      case "433": if (!ready) { S.nick += "_"; tx("NICK " + S.nick); } break;
      case "JOIN": if (nickOf(m.prefix) === nick) { var c = chatFor(P[0]); Decillion.emit("chat", { chat: view(c) }); } break;
      case "PRIVMSG": case "NOTICE": {
        var from = nickOf(m.prefix), ts = m.tags.time ? Date.parse(m.tags.time) : Date.now();
        var mine = from.toLowerCase() === nick.toLowerCase();
        if (mine && !caps["echo-message"]) break;
        add(chatFor(P[0], mine ? P[0] : from), from, P[1] || "", ts, mine);
        break;
      }
    }
  }
  var onReady = null, failed = null;
  function fail(reason) { failed = reason; stopped = true; Decillion.emit("status", { state: "failed", reason: reason }); try { ws && ws.close(); } catch (e) {} }

  function open() {
    return new Promise(function (resolve, reject) {
      ready = false; caps = {}; nick = S.nick; failed = null;
      var sock = ws = new WebSocket(S.url, ["text.ircv3.net"]), partial = "";
      onReady = resolve;
      sock.onopen = function () { tx("CAP LS 302"); tx("NICK " + S.nick); tx("USER " + S.nick + " 0 * :" + S.nick); };
      sock.onmessage = function (e) { String(e.data).split(/\r?\n/).forEach(function (l) { if (l) onLine(l); }); };
      sock.onerror = function () { if (!ready) reject(new Error("Could not reach the IRC server.")); };
      sock.onclose = function () {
        ready = false;
        if (failed) { if (onReady) { onReady = null; reject(new Error(failed)); } return; }
        if (!ready && onReady) { onReady = null; reject(new Error("The server closed the connection.")); }
        if (stopped) return;
        Decillion.emit("status", { state: "reconnecting" });
        setTimeout(function () { if (!stopped) open().catch(function () {}); }, Math.min(60000, 2000 * Math.pow(2, tries++)));
      };
    });
  }

  Decillion.register({
    loginStart: function () {
      return { process_id: "", step_id: "server", type: "user_input",
        instructions: "IRC from a phone or browser needs a server that speaks IRC over WebSocket (wss://). Pick a preset or enter the address of your network's WebSocket gateway. Your nickname and optional password are kept on this device only.",
        fields: [
          { id: "preset", type: "select", name: "Network", options: [{ id: "libera", name: "Libera.Chat (web gateway)" }, { id: "custom", name: "Other (enter address)" }], default: "libera" },
          { id: "url", type: "url", name: "WebSocket address (Other only)", placeholder: "wss://irc.example.org/", optional: true },
          { id: "nick", type: "username", name: "Nickname", pattern: "^[A-Za-z\\[\\]\\\\`_^{|}][A-Za-z0-9\\[\\]\\\\`_^{|}-]{0,29}$" },
          { id: "password", type: "password", name: "NickServ / SASL password (optional)", optional: true },
          { id: "channels", type: "text", name: "Channels to join (optional)", placeholder: "#libera, #ircv3", optional: true }
        ] };
    },
    loginStep: function (p) {
      var d = p.data || {};
      var url = d.preset === "libera" ? "wss://web.libera.chat/webirc/websocket/" : String(d.url || "").trim();
      if (!/^wss:\/\//i.test(url)) return { bad_input: "Enter a wss:// address for Other." };
      S = { url: url, nick: d.nick, pass: d.password || "", channels: String(d.channels || "").split(/[ ,]+/).filter(function (c) { return /^[#&]/.test(c); }) };
      stopped = false; tries = 0;
      return Decillion.allow(url).then(open).then(function () {
        Decillion.emit("session", { session: S });
        return { process_id: "", step_id: "done", type: "complete", login_id: S.nick + " · " + url.replace(/^wss:\/\//i, "").split("/")[0] };
      }).catch(function (e) { stopped = true; return { bad_input: e.message }; });
    },
    loginCancel: function () { stopped = true; try { ws && ws.close(); } catch (e) {} },
    connect: function (p) {
      if (p.session) S = p.session;
      if (ws && ws.readyState === 1 && ready) return null; // already connected by the login that just finished
      stopped = false;
      return Decillion.allow(S.url).then(open);
    },
    disconnect: function () { stopped = true; tx("QUIT :Decillion"); try { ws && ws.close(); } catch (e) {} },
    chats: function () { return Object.keys(chatsById).map(function (k) { return view(chatsById[k]); }); },
    history: function (p) { return { messages: (buf[p.chat] || []).slice(-(p.limit || 40)) }; },
    send: function (p) {
      var c = chatsById[p.chat]; if (!c) throw new Error("Unknown chat.");
      if (p.edit_of) throw new Error("IRC messages cannot be edited.");
      tx("PRIVMSG " + (c.kind === "channel" ? c.title : c.title) + " :" + p.text);
      if (!caps["echo-message"]) add(c, nick, p.text, Date.now(), true);
      return { event_id: "irc-local-" + Date.now() };
    },
    "delete": function () { throw new Error("IRC messages cannot be deleted."); },
    react: function () { throw new Error("IRC has no reactions."); },
    read: function (p) { var c = chatsById[p.chat]; if (c) c.unread = 0; return null; }
  });
})();
