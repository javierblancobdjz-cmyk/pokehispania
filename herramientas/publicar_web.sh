#!/bin/bash
# Guarda el fuente en la rama «fuente», exporta la versión de navegador y la sube a la rama main (GitHub Pages).
# Uso: bash herramientas/publicar_web.sh        (hace falta haber entrado antes con: gh auth login)
set -e
cd "$(dirname "$0")/.."
U=$(gh api user --jq .login)
ID=$(gh api user --jq .id)
SELLO=$(TZ=Europe/Madrid date '+%m%d%H%M')
# Primero el fuente: se guarda en la rama «fuente» y se sube. La web (rama main) lleva su hash.
[ "$(git branch --show-current)" = "fuente" ] || { echo "Hay que estar en la rama «fuente» para publicar."; exit 1; }
TZ=Europe/Madrid date '+%d-%m %H:%M' > datos/version.txt
git config user.name "$U"; git config user.email "$ID+$U@users.noreply.github.com"
git add -A
git diff --cached --quiet || git commit -q -m "Versión $(cat datos/version.txt)"
git push -q origin fuente
FUENTE=$(git rev-parse --short HEAD)
godot --headless --path . --export-release "Web" exportado/web/index.html >/dev/null 2>&1
T=$(mktemp -d)
gh repo clone "$U/pokehispania" "$T" -- -q --depth 1
for f in index.html index.js index.wasm index.pck index.png index.icon.png index.apple-touch-icon.png index.audio.worklet.js index.audio.position.worklet.js; do cp "exportado/web/$f" "$T/"; done
cp web_extra/manifest.webmanifest web_extra/icono-*.png "$T/"
cd "$T"
# El fichero del juego cambia de nombre en cada subida: así ningún móvil enseña uno viejo guardado.
git rm -q --cached --ignore-unmatch juego-*.pck; rm -f juego-*.pck
mv index.pck "juego-$SELLO.pck"
python3 -I - "$SELLO" <<'PY'
import re, sys
sello = sys.argv[1]
s = open('index.html', encoding='utf-8').read()
s = s.replace('"index.pck":', '"juego-%s.pck":' % sello)
s = re.sub(r'GODOT_CONFIG = \{', 'GODOT_CONFIG = {"mainPack":"juego-%s.pck",' % sello, s, count=1)
assert '"mainPack"' in s
# Instalable como app: manifiesto, iconos propios y avisos para iPhone.
cabecera = '''<link rel="manifest" href="manifest.webmanifest">
<meta name="theme-color" content="#1f4a2c">
<meta name="mobile-web-app-capable" content="yes">
<meta name="apple-mobile-web-app-capable" content="yes">
<meta name="apple-mobile-web-app-title" content="Pokehispania">
<meta name="apple-mobile-web-app-status-bar-style" content="black-translucent">
'''
s = s.replace('<title>', cabecera + '<title>', 1)
s = s.replace('href="index.apple-touch-icon.png"', 'href="icono-180.png"').replace('href="index.icon.png"', 'href="icono-192.png"')
assert 'manifest.webmanifest' in s and 'icono-180.png' in s
open('index.html', 'w', encoding='utf-8').write(s)
PY
git config user.name "$U"; git config user.email "$ID+$U@users.noreply.github.com"
git add -A
git commit -q -m "Versión de navegador $(TZ=Europe/Madrid date '+%Y-%m-%d %H:%M') (fuente $FUENTE)" || { echo "Sin cambios"; exit 0; }
git push -q
echo "Subido: https://$U.github.io/pokehispania/"
