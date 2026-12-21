# Image probe

Draws N chat pictures in a real browser the way a chat does, against a fake node that fails at random (FAULT = share of 503s;
the same share again is cut short, and a bit more is reset). Compares Flutter's plain network image (`old`) with the app's loader (`new`).

    FAULT=0.08 python3 tool/image_probe/fake_node.py &          # needs /tmp/probe/big.png (any ~24 KB PNG)
    flutter build web --release -t tool/image_probe/main.dart -o /tmp/probe/web
    (cd /tmp/probe/web && python3 -m http.server 9100 &)
    node tool/image_probe/run.js old 80 ; node tool/image_probe/run.js new 80   # playwright's chromium

With FAULT=0.08 the plain image failed 15 of 80; the app's loader 0 of 80.
