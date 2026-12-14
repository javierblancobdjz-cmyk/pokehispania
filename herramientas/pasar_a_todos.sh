#!/bin/bash
# Pasa a TODOS la versión beta que está publicada: copia el paquete de pruebas como paquete estable, sin reconstruir.
# SOLO con una decisión de Javier que lo pida para esa versión. Uso: bash herramientas/pasar_a_todos.sh --si-lo-ha-dicho-javier
# Cada paso a todos es una versión numerada (v0.5, v0.6…): el número va en la línea 2 de datos/version.txt y sus
# novedades en datos/novedades.json. Antes de pasar se comprueba que la beta publicada es la del fuente de ahora, con
# ese número y con sus novedades (de 3 a 6 líneas). Al terminar, el número del fuente sube 0,1 para la beta siguiente.
set -e
cd "$(dirname "$0")/.."
[ "$1" = "--si-lo-ha-dicho-javier" ] || { echo "Esto cambia la versión de todos. Solo con decisión de Javier: repite con --si-lo-ha-dicho-javier"; exit 1; }
AQUI=$(pwd)
[ "$(git branch --show-current)" = "fuente" ] || { echo "Hay que estar en la rama «fuente»."; exit 1; }
NUM=$(sed -n 2p datos/version.txt)
[ -n "$NUM" ] || { echo "datos/version.txt no lleva número de versión en la línea 2 (v0.X)."; exit 1; }
CUANTAS=$(python3 -I - "$NUM" <<'PY'
import json, sys
d = json.load(open('datos/novedades.json', encoding='utf-8'))
l = d.get(sys.argv[1].lstrip('v'), [])
print(len(l) if isinstance(l, list) and all(isinstance(x, str) and x.strip() for x in l) else 0)
PY
)
[ "$CUANTAS" -ge 3 ] && [ "$CUANTAS" -le 6 ] || { echo "Faltan las novedades de $NUM en datos/novedades.json (de 3 a 6 líneas; hay $CUANTAS). No se pasa."; exit 1; }
git diff --quiet HEAD -- || { echo "Hay cambios sin publicar en el fuente: publica antes la beta (publicar_web.sh). No se pasa."; exit 1; }
FUENTE=$(git rev-parse --short HEAD)
U=$(gh api user --jq .login)
ID=$(gh api user --jq .id)
T=$(mktemp -d)
gh repo clone "$U/pokehispania" "$T" -- -q --depth 1
cd "$T"
[ "$(cat beta.txt 2>/dev/null)" = "$FUENTE $NUM" ] || { echo "La beta publicada ($(cat beta.txt 2>/dev/null)) no es la del fuente de ahora ($FUENTE $NUM): publica antes la beta. No se pasa."; exit 1; }
PRUEBAS=$(ls juego-pruebas-*.pck | head -1)
SELLO=${PRUEBAS#juego-pruebas-}; SELLO=${SELLO%.pck}
git rm -q --cached --ignore-unmatch juego-estable-*.pck; rm -f juego-estable-*.pck
cp "$PRUEBAS" "juego-estable-$SELLO.pck"
python3 -I "$AQUI/herramientas/pagina_web.py" index.html "juego-estable-$SELLO.pck" "$PRUEBAS"
echo "$NUM $SELLO" > estable.txt
git config user.name "$U"; git config user.email "$ID+$U@users.noreply.github.com"
git add -A
git commit -q -m "Versión $NUM para todos (beta $SELLO, fuente $FUENTE)" || { echo "Sin cambios"; exit 0; }
git push -q
# El fuente pasa al número siguiente: la próxima beta será «v0.(X+1) beta».
cd "$AQUI"
SIG=$(python3 -I -c "import sys; a, b = sys.argv[1].lstrip('v').split('.'); print('v%s.%d' % (a, int(b) + 1))" "$NUM")
{ sed -n 1p datos/version.txt; echo "$SIG"; } > datos/version.txt.nuevo && mv datos/version.txt.nuevo datos/version.txt
git config user.name "$U"; git config user.email "$ID+$U@users.noreply.github.com"
git add datos/version.txt
git commit -q -m "Versión $NUM para todos (estable $SELLO); la beta siguiente será $SIG"
git push -q origin fuente
echo "Pasado a todos: $NUM (juego-estable-$SELLO.pck), con $CUANTAS novedades. La beta siguiente será $SIG."
