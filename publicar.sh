#!/bin/zsh
# Publica una nueva versión al repo para que los boxes se actualicen solos.
# Uso:  ./publicar.sh <componente> <archivo.apk>
#   componentes: inicio | xuper | fcz | hydra
#     inicio = launcher propio (com.sebas.tvhome)
#     xuper  = Xuper NF        (com.android.mgstxNF)
#     fcz    = XuperFCZ        (com.fczx.xuper)
#     hydra  = Xuper Hydra     (com.netxxus.vip)
# Ojo: el componente tiene que existir también en el updater de Limpito (COMPONENTS en Updater.java),
# o los boxes no lo instalan aunque esté en el repo.
set -e
cd "${0:A:h}"
BT=~/android-build/sdk/build-tools/34.0.0
command -v "$BT/aapt2" >/dev/null || BT=""
AAPT="${BT:+$BT/}aapt2"
COMP="$1"; F="$2"

case "$COMP" in
  inicio) DEST="apks/Inicio.apk";    THIRD=0 ;;
  xuper)  DEST="apks/XuperTV.apk";   THIRD=1 ;;
  fcz)    DEST="apks/XuperFCZ.apk";  THIRD=1 ;;
  hydra)  DEST="apks/XuperHydra.apk";THIRD=1 ;;
  *) echo "Uso: ./publicar.sh <inicio|xuper|fcz|hydra> <apk>"; exit 2 ;;
esac
[[ -f "$F" ]] || { echo "No existe: $F"; exit 2; }

# Las apps de terceros (Xuper y sus mods) se validan antes de publicar.
[[ "$THIRD" == 1 ]] && ./validar-apk.sh "$F"

CODE=$("$AAPT" dump badging "$F" 2>/dev/null | grep -m1 "^package:" | grep -oE "versionCode='[0-9]+'" | grep -oE "[0-9]+")
NAME=$("$AAPT" dump badging "$F" 2>/dev/null | grep -m1 "^package:" | grep -oE "versionName='[^']+'" | sed "s/versionName='//;s/'//")
[[ -n "$CODE" ]] || { echo "No pude leer el versionCode."; exit 1; }
cp "$F" "$DEST"

# Actualiza (o crea) la entrada del componente en version.json.
python3 -I - "$COMP" "$CODE" "$DEST" <<'PY'
import json, sys
comp, code, dest = sys.argv[1], int(sys.argv[2]), sys.argv[3]
d = json.load(open("version.json"))
d.setdefault(comp, {})["versionCode"] = code
d[comp]["url"] = dest
json.dump(d, open("version.json", "w"), indent=2, ensure_ascii=False)
PY

git add -A
git commit -q -m "Publicar $COMP v$NAME ($CODE)" -m "Co-Authored-By: Claude Opus 4.8 <noreply@anthropic.com>"
git push -q origin main
echo "✓ Publicado $COMP v$NAME (code $CODE). Los boxes lo tomarán al encender o dentro de 6 h."
