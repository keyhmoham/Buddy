# Voice probe

Plays N speech clips one after the other through a live-voice clip player in a real browser, and records what the page's audio
elements did (each clip: ended whole, or cut off).

    # clips: /tmp/vprobe/clips/0.mp3 … 5.mp3 (any short speech)
    flutter build web --profile -t tool/voice_probe/main.dart -o /tmp/vprobe/web
    python3 tool/voice_probe/serve.py 9101 &
    NODE_PATH=$(npm root -g) node tool/voice_probe/run.js old 6    # just_audio
    NODE_PATH=$(npm root -g) node tool/voice_probe/run.js new 6    # the browser's audio element

Result (headless Chromium, six clips, 14.4 s of speech): `old` reports all six said after 2.3 s and only the first clip played;
`new` takes 16.1 s and every clip ends whole, in order. `just_audio` on the web returns from `play()` before the clip is over, so
each clip cut off the one before it.
