#!/usr/bin/env bash
set -eu
cd "$(dirname "$0")"
exec python3 outil/lancer_web.py "$@"
