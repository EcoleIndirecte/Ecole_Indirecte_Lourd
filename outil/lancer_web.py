"""Compilation Flutter Web dans Docker, relais VPN sur la machine hôte."""
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import uuid

import relais

RACINE = Path(__file__).resolve().parents[1]


def compiler():
    if not shutil.which("docker"):
        sys.exit("Docker est introuvable. Installez Docker et démarrez-le.")
    subprocess.run(["docker", "info"], stdout=subprocess.DEVNULL, check=True)
    nom = "ecole-web-" + uuid.uuid4().hex
    # Compiler dans le conteneur évite les fichiers créés par root sous Linux
    # et préserve le cache Flutter local utilisé pour construire l'APK Android.
    commande = [
        "docker", "create", "--name", nom,
        "-v", f"{RACINE}:/sources:ro", "-w", "/app",
        "plugfox/flutter:latest", "sh", "-ec",
        "cp -R /sources/.metadata /sources/lib /sources/web /sources/pubspec.yaml /sources/pubspec.lock . "
        "&& flutter pub get && flutter build web --release",
    ]
    subprocess.run(commande, check=True, stdout=subprocess.DEVNULL)
    try:
        subprocess.run(["docker", "start", "-a", nom], check=True)
        relais.WEB.parent.mkdir(exist_ok=True)
        with tempfile.TemporaryDirectory(dir=relais.WEB.parent) as dossier:
            sortie = Path(dossier) / "web"
            subprocess.run(["docker", "cp", nom + ":/app/build/web", str(sortie)], check=True)
            if not (sortie / "index.html").is_file():
                sys.exit("Compilation incomplète. Le fichier index.html manque.")
            if relais.WEB.exists():
                relais.WEB.rename(Path(dossier) / "ancien-web")
            sortie.rename(relais.WEB)
    finally:
        subprocess.run(["docker", "rm", "-f", nom], stdout=subprocess.DEVNULL)


if __name__ == "__main__":
    if sys.argv[1:] not in ([], ["--rapide"]):
        sys.exit("Option disponible : --rapide pour réutiliser la compilation précédente.")
    try:
        relais.verifier()
        if not sys.argv[1:]:
            compiler()
        relais.servir()
    except subprocess.CalledProcessError as erreur:
        sys.exit(f"Échec de docker {erreur.cmd[1]}. Vérifiez les messages ci-dessus.")
    except OSError as erreur:
        sys.exit(f"Lancement impossible ({erreur}). Vérifiez notamment le port 8090.")
    except KeyboardInterrupt:
        sys.exit(130)
