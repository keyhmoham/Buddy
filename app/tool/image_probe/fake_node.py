import http.server, socketserver, random, time, base64, sys, threading
PNG = open('/tmp/probe/big.png','rb').read()
import os
FAULT = float(os.environ.get('FAULT','0'))
class H(http.server.BaseHTTPRequestHandler):
    protocol_version = 'HTTP/1.1'
    def log_message(self, *a): pass
    def do_OPTIONS(self):
        self.send_response(204); self.send_header('Access-Control-Allow-Origin','*'); self.send_header('Content-Length','0'); self.end_headers()
    def do_GET(self):
        time.sleep(random.uniform(0.03, 0.4))
        r = random.random()
        if r < FAULT:
            self.send_response(503); self.send_header('Content-Length','0'); self.send_header('Access-Control-Allow-Origin','*'); self.end_headers(); return
        trunc = FAULT < r < 2*FAULT
        reset = 2*FAULT <= r < 2.6*FAULT
        self.send_response(200)
        for k,v in {"Content-Type":"image/png","Content-Disposition":"inline","Cache-Control":"private, no-store","X-Content-Type-Options":"nosniff","Content-Security-Policy":"sandbox","Access-Control-Allow-Origin":"*","Transfer-Encoding":"chunked"}.items():
            self.send_header(k,v)
        self.end_headers()
        body = PNG[:len(PNG)//2] if trunc else PNG
        if reset:
            self.wfile.write(b'%x\r\n%s' % (len(PNG), PNG[:len(PNG)//2])); self.wfile.flush(); self.close_connection=True; return
        self.wfile.write(b'%x\r\n%s\r\n0\r\n\r\n' % (len(body), body)); self.wfile.flush()
class S(socketserver.ThreadingMixIn, http.server.HTTPServer): daemon_threads=True
S(('127.0.0.1', 9101), H).serve_forever()
