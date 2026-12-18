"""Serveur local de TP. La machine accède au Léger via le VPN."""
import http.client
from http.cookies import SimpleCookie
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
import os
from pathlib import Path
import re
import sys
from urllib.parse import urlsplit, unquote, quote

SITE = urlsplit(os.getenv("API_URL", "http://172.16.200.254/AP/Ecole_Indirecte/public"))
NOM = os.getenv("SESSION_COOKIE", "PHPSESSID")
WEB = Path(__file__).resolve().parents[1] / "build" / "web"
if (SITE.scheme not in ("https", "http") or not SITE.hostname or SITE.username
        or SITE.query or SITE.fragment or not re.fullmatch(r"[A-Za-z0-9_-]+", NOM)):
    sys.exit("Vérifiez API_URL et SESSION_COOKIE.")


def envoyer(methode, route, corps=None, session=None):
    client = (http.client.HTTPSConnection if SITE.scheme == "https"
              else http.client.HTTPConnection)(SITE.hostname, SITE.port, timeout=10)
    headers = {"Accept": "application/json" if corps else "text/html"}
    if corps:
        headers["Content-Type"] = "application/json; charset=utf-8"
    if session:
        headers["Cookie"] = NOM + "=" + session
    try:
        client.request(methode, SITE.path.rstrip("/") + "/" + route, corps, headers)
        with client.getresponse() as r:
            return r.status, r.headers, r.read()
    finally:
        client.close()


def verifier():
    try:
        code, entetes, page = envoyer("GET", "authentification")
    except (OSError, http.client.HTTPException) as exc:
        sys.exit(f"Serveur inaccessible depuis cet ordinateur ({exc}). Vérifiez FortiClient et API_URL.")
    if code != 200 or b"form-authentification" not in page:
        sys.exit(f"Formulaire du Léger introuvable (HTTP {code}). Vérifiez API_URL, "
                 "les redirections et la branche sqlversion du serveur.")
    print("Formulaire Symfony accessible depuis cet ordinateur.", flush=True)


def cookie(entete, nom):
    jar = SimpleCookie()
    jar.load(entete)
    valeur = jar[nom].value if nom in jar else ""
    return valeur if re.fullmatch(r"[a-zA-Z0-9,-]{1,256}", valeur) else None


class Relais(SimpleHTTPRequestHandler):
    def __init__(self, *args, **kwargs):
        super().__init__(*args, directory=str(WEB), **kwargs)

    def log_message(self, *args):
        pass  # Ne pas journaliser les identifiants.

    def list_directory(self, path):
        self.send_error(404)

    def do_GET(self):
        if self.path.startswith("/api/"):
            return self.api()
        super().do_GET()

    def do_POST(self):
        self.api()

    def repondre(self, code, contenu=b"", session=None, effacer=False):
        self.send_response(code)
        self.send_header("Content-Type", "text/plain; charset=utf-8")
        self.send_header("X-Content-Type-Options", "nosniff")
        self.send_header("Cache-Control", "no-store")
        self.send_header("Content-Length", str(len(contenu)))
        if session or effacer:
            valeur = "EcoleTP=" + ("" if effacer else session)
            if effacer:
                valeur += "; Max-Age=0"
            self.send_header("Set-Cookie", valeur + "; Path=/api/; HttpOnly; SameSite=Strict")
        self.end_headers()
        self.wfile.write(contenu)

    def api(self):
        host = "127.0.0.1:" + str(self.server.server_port)
        if self.headers.get("Host") != host or self.headers.get("Origin", "http://" + host) != "http://" + host:
            return self.repondre(403)
        if self.headers.get("Sec-Fetch-Site", "same-origin") != "same-origin":
            return self.repondre(403)
        route = self.path[5:]
        corps = None
        if self.command == "POST" and self.path in ("/api/authentification", "/api/deconnexion"):
            if self.headers.get_content_type() != "application/json":
                return self.repondre(415)
            taille = self.headers.get("Content-Length", "")
            if not re.fullmatch("[0-9]{1,5}", taille) or not 0 < int(taille) <= 32768:
                return self.repondre(400)
            corps = self.rfile.read(int(taille))
        elif self.command == "GET" and re.fullmatch(r"(notes|message)/[^/?#]+", route):
            rubrique, identifiant = route.split("/")
            identifiant = unquote(identifiant)
            if identifiant in (".", "..") or "/" in identifiant or "\\" in identifiant:
                return self.repondre(400)
            route = rubrique + "/" + quote(identifiant, safe="")
        else:
            return self.repondre(404)
        login = route == "authentification"
        sortie = route == "deconnexion"
        session = None if login else cookie(self.headers.get("Cookie", ""), "EcoleTP")
        if not login and not session:
            return self.repondre(204 if sortie else 401, effacer=True)
        try:
            code, entetes, contenu = envoyer(self.command, route, corps, session)
        except (OSError, http.client.HTTPException) as exc:
            print("Erreur de connexion au Léger :", type(exc).__name__, flush=True)
            return self.repondre(502, effacer=sortie or login)
        if 300 <= code < 400:
            cible = urlsplit(entetes.get("Location", "")).path.rstrip("/")
            if cible.endswith("/authentification") and not login:
                return self.repondre(204 if sortie else 401, effacer=True)
            return self.repondre(502, effacer=sortie or login)
        if sortie or code != 200:
            return self.repondre(code, effacer=sortie or login or code in (401, 403))
        nouveau = None
        for valeur in entetes.get_all("Set-Cookie", []):
            nouveau = cookie(valeur, NOM) or nouveau
        if login and not nouveau:
            return self.repondre(503, effacer=True)
        self.repondre(200, contenu, nouveau)


def servir():
    if not (WEB / "index.html").is_file():
        sys.exit("Relancez sans --rapide pour compiler le projet.")
    with ThreadingHTTPServer(("127.0.0.1", 8090), Relais) as serveur:
        print("Ouvrez http://127.0.0.1:8090 dans votre navigateur. Arrêt avec Ctrl+C.", flush=True)
        try:
            serveur.serve_forever()
        except KeyboardInterrupt:
            pass


if __name__ == "__main__":
    if "--verifier" in sys.argv:
        verifier()
    else:
        servir()
