#!/bin/bash
# Guarda el fuente en la rama «fuente», exporta la versión de navegador y la sube a la rama main (GitHub Pages)
# SOLO como paquete de pruebas (versión beta): lo ven las cuentas probadoras. El paquete estable (el de todos) no se toca.
# Para pasar la beta a todos: herramientas/pasar_a_todos.sh, solo con una decisión de Javier.
# Uso: bash herramientas/publicar_web.sh        (hace falta haber entrado antes con: gh auth login)
#      bash herramientas/publicar_web.sh --estable <fichero.pck>   (solo para montar o reponer el paquete estable)
set -e
cd "$(dirname "$0")/.."
ESTABLE_NUEVO=""
[ "$1" = "--estable" ] && ESTABLE_NUEVO="$(cd "$(dirname "$2")" && pwd)/$(basename "$2")"
U=$(gh api user --jq .login)
ID=$(gh api user --jq .id)
SELLO=$(TZ=Europe/Madrid date '+%m%d%H%M')
# Primero el fuente: se guarda en la rama «fuente» y se sube. La web (rama main) lleva su hash.
[ "$(git branch --show-current)" = "fuente" ] || { echo "Hay que estar en la rama «fuente» para publicar."; exit 1; }
# datos/version.txt: línea 1, el sello de esta publicación; línea 2, el número de la próxima versión para todos (v0.X).
# Línea 3, cuántas subidas a la beta lleva ese número: cada publicación la sube en uno («v0.6.3 beta») y no sale sin
# sus líneas de «Nuevo en tu beta» en datos/novedades_beta.json (qué es, dónde probarlo y qué mirar).
NUM=$(sed -n 2p datos/version.txt 2>/dev/null); [ -n "$NUM" ] || NUM="v0.5"
BETA=$(sed -n 3p datos/version.txt 2>/dev/null); [ -n "$BETA" ] || BETA=0
if [ -z "$ESTABLE_NUEVO" ]; then
  BETA=$((BETA + 1))
  python3 -I herramientas/novedades_beta.py comprobar "${NUM#v}.$BETA" || { echo "No se publica: escribe antes las líneas de la v${NUM#v}.$BETA en datos/novedades_beta.json."; exit 1; }
fi
# La historia tiene que poder hacerse entera, en la beta y en la de todos (D-POKEHISPANIA-PRUEBA-PUNTA-A-PUNTA). Si no, no se publica.
bash herramientas/punta_a_punta.sh || { echo "No se publica: la historia no se puede terminar (mira arriba dónde se corta)."; exit 1; }
{ TZ=Europe/Madrid date '+%d-%m %H:%M'; echo "$NUM"; echo "$BETA"; } > datos/version.txt
git config user.name "$U"; git config user.email "$ID+$U@users.noreply.github.com"
git add -A
git diff --cached --quiet || git commit -q -m "Versión $(head -1 datos/version.txt) ($NUM.$BETA beta)"
git push -q origin fuente
FUENTE=$(git rev-parse --short HEAD)
godot --headless --path . --export-release "Web" exportado/web/index.html >/dev/null 2>&1
AQUI=$(pwd)
T=$(mktemp -d)
gh repo clone "$U/pokehispania" "$T" -- -q --depth 1
for f in index.html index.js index.wasm index.png index.icon.png index.apple-touch-icon.png index.audio.worklet.js index.audio.position.worklet.js; do cp "exportado/web/$f" "$T/"; done
cp web_extra/manifest.webmanifest web_extra/icono-*.png "$T/"
cd "$T"
# Los ficheros del juego cambian de nombre en cada subida: así ningún móvil enseña uno viejo guardado.
if [ -n "$ESTABLE_NUEVO" ]; then
  git rm -q --cached --ignore-unmatch juego-*.pck; rm -f juego-*.pck
  cp "$ESTABLE_NUEVO" "juego-estable-$SELLO.pck"
fi
ESTABLE=$(ls juego-estable-*.pck 2>/dev/null | head -1)
[ -n "$ESTABLE" ] || { echo "En main no hay paquete estable: monta uno con --estable <fichero.pck>."; exit 1; }
git rm -q --cached --ignore-unmatch juego-pruebas-*.pck; rm -f juego-pruebas-*.pck
cp "$AQUI/exportado/web/index.pck" "juego-pruebas-$SELLO.pck"
python3 -I "$AQUI/herramientas/pagina_web.py" index.html "$ESTABLE" "juego-pruebas-$SELLO.pck"
echo "$FUENTE $NUM" > beta.txt  # de qué fuente y de qué número es la beta publicada (lo lee pasar_a_todos.sh)
git config user.name "$U"; git config user.email "$ID+$U@users.noreply.github.com"
git add -A
git commit -q -m "Versión beta $(TZ=Europe/Madrid date '+%Y-%m-%d %H:%M') (fuente $FUENTE); la de todos sigue en $ESTABLE" || { echo "Sin cambios"; exit 0; }
git push -q
echo "Subido como versión beta $NUM.$BETA: https://$U.github.io/pokehispania/ (la de todos sigue en $ESTABLE)"
