#!/usr/bin/env bash
set -eu
cd "$(dirname "$0")"
if ! command -v flutter >/dev/null 2>&1; then
  echo "Installez Flutter et le SDK Android sur cet ordinateur, puis lancez flutter doctor." >&2
  exit 1
fi
api=${API_URL:-http://172.16.200.254/AP/Ecole_Indirecte/public}
case "$api" in
  http://172.16.200.254/*) echo "HTTP : utilisez uniquement un compte de test sur le réseau du TP." ;;
  https://*) ;;
  *) echo "Utilisez une URL HTTPS ou l’adresse HTTP du TP." >&2; exit 1 ;;
esac
flutter pub get
flutter build apk --debug "--dart-define=API_URL=$api" \
  "--dart-define=SESSION_COOKIE=${SESSION_COOKIE:-PHPSESSID}"
apk=build/app/outputs/flutter-apk/app-debug.apk
test -s "$apk" || { echo "APK introuvable : $apk" >&2; exit 1; }
echo "APK de test : $PWD/$apk"
