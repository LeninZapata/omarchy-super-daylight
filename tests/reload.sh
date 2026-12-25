#!/usr/bin/env bash
# Carga el código nuevo: pruebas en verde y `omarchy restart shell` (Quickshell compila los plugins al
# arrancar y no vigila esta carpeta). Enseña la respuesta de `state`.
set -euo pipefail
cd "$(dirname "$0")"
node --test ./*.test.mjs >/dev/null || { echo "tests en rojo: no se reinicia"; exit 1; }
omarchy restart shell >/dev/null 2>&1 || true
for _ in $(seq 120); do
  out=$(omarchy-shell leninzapata.super-daylight state 2>/dev/null || true)
  [[ $out == *'"ready":true'* ]] && { echo "$out"; exit 0; }
  sleep 0.25
done
echo "no volvió a cargar: ${out:-sin respuesta}"; exit 1
