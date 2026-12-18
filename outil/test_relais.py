"""Tests locaux sans VPN ni compte réel."""
from contextlib import contextmanager
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
import http.client
from threading import Thread
from urllib.parse import urlsplit
import unittest
import relais


class Leger(BaseHTTPRequestHandler):
    def log_message(self, *args):
        pass

    def traiter(self):
        code, data, headers = 404, b"", {}
        if self.path == "/public/authentification":
            if self.command == "GET":
                code, data = 200, b'<form id="form-authentification">'
            elif self.rfile.read(int(self.headers["Content-Length"])) == b'{"ok":1}':
                code, data = 200, b'{"success":true,"identifiant":"lea"}'
                headers["Set-Cookie"] = "PHPSESSID=abc123; Path=/public; HttpOnly"
            else:
                code = 401
        elif self.headers.get("Cookie") != "PHPSESSID=abc123":
            code = 403
        elif self.path in ("/public/notes/lea", "/public/message/lea"):
            code, data = 200, b"<article>OK</article>"
        else:
            code, headers = 302, {"Location": "/public/authentification"}
        self.send_response(code)
        for k, v in headers.items():
            self.send_header(k, v)
        self.end_headers()
        self.wfile.write(data)

    do_GET = do_POST = traiter


@contextmanager
def local(handler):
    with ThreadingHTTPServer(("127.0.0.1", 0), handler) as srv:
        thread = Thread(target=srv.serve_forever)
        thread.start()
        try:
            yield srv.server_port
        finally:
            srv.shutdown()
            thread.join()


class Test(unittest.TestCase):
    def test_session(self):
        with local(Leger) as php, local(relais.Relais) as port:
            relais.SITE = urlsplit(f"http://127.0.0.1:{php}/public")
            relais.verifier()
            def appel(route, code, body=None, cookie="", origine=None):
                c = http.client.HTTPConnection("127.0.0.1", port, timeout=3)
                c.request("POST" if body else "GET", "/api/" + route, body, {
                    "Origin": origine or f"http://127.0.0.1:{port}",
                    "Content-Type": "application/json", "Cookie": cookie})
                r = c.getresponse()
                self.assertEqual(r.status, code, route)
                contenu = r.read()
                c.close()
                if code == 200 and not body:
                    self.assertIn(b"OK", contenu)
                return r.getheader("Set-Cookie", "")

            appel("notes/lea", 401)
            appel("authentification", 401, "{}")
            appel("authentification", 403, "{}", origine="http://autre.test")
            entete = appel("authentification", 200, '{"ok":1}')
            self.assertIn("HttpOnly", entete)
            cookie = entete.split(";")[0]
            self.assertEqual(cookie, "EcoleTP=abc123")
            appel("notes/lea", 200, cookie=cookie)
            appel("message/lea", 200, cookie=cookie)
            appel("notes/%2e%2e", 400, cookie=cookie)
            appel("notes/expire", 401, cookie=cookie)
            self.assertIn("Max-Age=0", appel("deconnexion", 204, "{}", cookie))


if __name__ == "__main__":
    unittest.main()
