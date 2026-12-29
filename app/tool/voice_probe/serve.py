#!/usr/bin/env python3
"""Serves /tmp/vprobe/clips/<n>.mp3 with CORS, and the probe build from /tmp/vprobe/web on the same port."""
import http.server, os, sys

class H(http.server.SimpleHTTPRequestHandler):
    def __init__(self, *a, **k):
        super().__init__(*a, directory="/tmp/vprobe", **k)

    def do_GET(self):
        if self.path.startswith("/clip/"):
            path = "/tmp/vprobe/clips/" + os.path.basename(self.path)
            data = open(path, "rb").read()
            self.send_response(200)
            self.send_header("Content-Type", "audio/mpeg")
            self.send_header("Content-Length", str(len(data)))
            self.send_header("Access-Control-Allow-Origin", "*")
            self.end_headers()
            self.wfile.write(data)
            return
        self.path = "/web" + self.path
        super().do_GET()

    def end_headers(self):
        self.send_header("Access-Control-Allow-Origin", "*")
        super().end_headers()

http.server.ThreadingHTTPServer(("0.0.0.0", int(sys.argv[1]) if len(sys.argv) > 1 else 9101), H).serve_forever()
