# Messengers in Buddy: cloud login and on-device mode

Buddy is the client of the Decillion node's messenger system. Two things are built on the client side:

1. **Cloud mode login** (`app/lib/src/features/messengers/presentation/login/`): signing in to a node bridge on the network's own page.
2. **Local mode** (`app/lib/src/data/local_messenger/`): the network's client runs on this device as a JavaScript plugin in a hidden sandbox. The plugin files and the sandbox runtime are the ones the Expo client ships (`DecillionAIOS/frontend/src/features/localMessenger/`), reused as they are.

Status: written and unit-tested; **nothing has run on a real phone, a real node or a real account.**

## Cloud login

| Step | Phone / desktop with a web view | Web build |
|------|---------------------------------|-----------|
| form, QR, code, emoji | drawn by the sheet | same |
| `cookies` step | in-app web view (`flutter_inappwebview`); cookies read from the platform store (HttpOnly included), the bridge's script run in the page, request headers noted for LinkedIn and Discord | a live window onto a browser the node runs (`browser_start`); the node reads the cookies |
| Discord token | page's own `Authorization` header | node browser |
| fallback | "Paste instead": the guided paste, as before | same |

`embedded_login.dart` is a port of the Expo client's planner and is tested against the steps captured from the node's bridges (`test/fixtures/messenger_steps`).

## Local mode

```
LoginFlowSheet / chat list / chat  ->  CompositeMessengerApi  ->  NodeMessengerApi (cloud)
                                              |
                                       LocalMessengerEngine  -- RpcPeer --  sandbox (headless web view | iframe)
                                              |                                  runtime.js + one plugin
                                       Broker (host checks every call)
```

- **Sandbox**: `HeadlessInAppWebView` (Android, iOS, macOS, Windows; incognito, no file access, navigation blocked) or a hidden `<iframe sandbox="allow-scripts">` on the web. The page's CSP allows only the two inline scripts by hash and `connect-src 'none'`.
- **Host policy**: https/wss only, hosts from the manifest (or one the person typed), size and socket limits, storage namespaced per account.
- **Storage**: `flutter_secure_storage` (Keychain / Keystore, this device only); on the web AES-GCM under a non-extractable key in IndexedDB (protects against reading browser files, **not** against script on the page).
- **Room sync**: the node learns an opaque id, the network, the kind, the activity to the minute and a sealed title (XChaCha20-Poly1305), nothing else.
- **Cookie networks**: on a phone the web view signs in and the plugin gets the values directly. Where there is no web view (web build, Linux), the node's browser signs in and the values come to the device once (`browser_handoff`), then the node forgets them. On the web, `web: "relay"` plugins send their requests through the node (`relay_fetch`).
- **WhatsApp**: its 26 MB WebAssembly core is `app/assets/plugins/whatsapp.wasm`, tracked with Git LFS (`.gitattributes`). Builds need `git lfs pull`.

## Limits that are real

- Nothing is received while the app is closed (no background sync, no push).
- Linux desktop has no web view: local mode is off there and the cloud mode's node-browser sign-in is used.
- The web build runs only plugins whose manifest allows it (`web` is not `no`); browsers enforce CORS.
- Groups, polls and node plugins that draw messages are cloud-only; a chat on this device says so. Pin, mute and clear are device-only and sit in the chat's menu (they never reach the node).
- Agents on a local chat: the "agent access" switch is a device-only flag, and each question goes through `local_agent_ask` with only the messages shown (`LocalAwareAgentApi`; thread key `local:<chatId>`). The routing is unit-tested for the key only; the node call is untested against a live node.
- New strings are in `app_en.arb` and `app_fa.arb`; the Persian is machine-written and has not been reviewed by a native speaker.

## Not verified

- Every plugin against its real network. WhatsApp (whatsmeow, written blind), Instagram, Messenger, Facebook (guessed send path), Discord, Slack, LinkedIn, X, Google Voice are unverified in the Expo client too.
- `HeadlessInAppWebView` loading the sandbox page with the runtime bridge script (the bridge script's exemption from the page CSP, memory and start-up of the 26 MB core on a low-end phone).
- The in-app sign-in web view against real pages (Google and Meta may refuse an embedded view).
- The node-browser window against a live node (touch and keyboard handling).
- Checked for real in Chromium (`app/tool/browser_probe`): the iframe sandbox, the RPC, a plugin's fetch through the host, WebCrypto storage, and that the sandbox refuses eval, parent access and storage.

## AI assistants as chats (Dots, Grok Bot, Muse, Claude)

None of these has a public way to message it from outside, so each is reached through a messenger it already lives in. Nothing here was run against a live account.

- **OpenAI Dots: through Slack.** Dots can be messaged in Slack (OpenAI's own Dots docs). Connect Slack in Decillion, message your dot in Slack, and the DM appears as a chat. Needs a ChatGPT plan and workspace admin setting that allow the Slack integration.
- **Grok Bot: through Slack, with a relay you run.** Grok Bot has Slack event triggers, not a chat of its own in Slack. Community relays (for example `xukp20/grok-slack-bridge`) turn Slack DMs into webhook runs and post the answer back as a Slack bot. Decillion only sees the Slack side. The relays are experimental.
- **Meta Muse: through WhatsApp.** Muse is a separate chat inside WhatsApp. Connect WhatsApp in Decillion and it should show like any other chat (to be confirmed with a real account).
- **Claude (claude.ai): `claudeai` plugin, through a browser the node keeps.** claude.ai sits behind bot protection, so the device does not call it. You sign in on claude.ai in the node's browser (like the other cookie sign-ins), the device keeps the `sessionKey` cookie, and every request the plugin makes is passed to the node (`browser_fetch`), which makes it from inside a real Chromium page that stays signed in. It lists your Claude conversations, plus a "New conversation" chat. It reaches ordinary chats only: Claude Duet's own agent features have no known web requests. Every claude.ai path and answer shape in the plugin is a guess, and Anthropic's terms may not allow automating a consumer account.

  **What this costs in privacy, unlike the sign-in browser (which keeps nothing):** the node keeps the signed-in browser profile on its disk (`DECILLION_SITE_BROWSER_DIR`, a short path; default `/var/lib/decillion/br` or the temp directory) until the person disconnects (`browser_forget` deletes it) and sees every request and answer. `DECILLION_SITE_BROWSER=off` turns it off. A device may ask only for the listed sites (claude.ai), `/api/` paths, GET or POST. Works on the web build too, because the node makes the request.

What the Slack plugin does so these answers show: it reads Block Kit and attachment text when a bot sends no `text`; it reads the newest reply in a thread, and thread replies in the history of chats with people or apps (not channels); and it re-reads a chat the other side wrote in during the last two minutes, so an answer edited while it streams updates. Tests: Tests live in the Decillion repo (`frontend/src/features/localMessenger/__tests__/slack.test.ts`, `claudeai.test.ts`); the plugin files here are copies of those.

Known gaps: Slack still polls (every 20 s); a thread has no view of its own; Claude chats poll every 30 s, no files, no editing.
