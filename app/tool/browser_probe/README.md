# Browser probe for the local-messenger sandbox

`flutter test --platform chrome` could not load the sandbox iframe in this repo's CI-less setup, so the web
glue (iframe sandbox, RPC, broker-style fetch, WebCrypto storage) is checked in a real Chromium with this probe:

```sh
cd app
dart compile js -o /tmp/probe/main.js tool/browser_probe/probe.dart
echo '<html><body><script src="main.js"></script></body></html>' > /tmp/probe/index.html
(cd /tmp/probe && python3 -m http.server 8765 &)
node tool/browser_probe/run.js   # needs playwright; prints READY / CONNECT / ESCAPE / KV / DONE
```

Expected: `ESCAPE {fn: blocked, parent: blocked, ls: blocked}` (no eval, no access to the page, no storage).
