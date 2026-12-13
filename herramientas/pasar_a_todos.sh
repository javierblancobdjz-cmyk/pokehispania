#!/bin/bash
# Pasa a TODOS la versión beta que está publicada: copia el paquete de pruebas como paquete estable, sin reconstruir.
# SOLO con una decisión de Javier que lo pida para esa versión. Uso: bash herramientas/pasar_a_todos.sh --si-lo-ha-dicho-javier
set -e
cd "$(dirname "$0")/.."
[ "$1" = "--si-lo-ha-dicho-javier" ] || { echo "Esto cambia la versión de todos. Solo con decisión de Javier: repite con --si-lo-ha-dicho-javier"; exit 1; }
AQUI=$(pwd)
U=$(gh api user --jq .login)
ID=$(gh api user --jq .id)
T=$(mktemp -d)
gh repo clone "$U/pokehispania" "$T" -- -q --depth 1
cd "$T"
PRUEBAS=$(ls juego-pruebas-*.pck | head -1)
SELLO=${PRUEBAS#juego-pruebas-}; SELLO=${SELLO%.pck}
git rm -q --cached --ignore-unmatch juego-estable-*.pck; rm -f juego-estable-*.pck
cp "$PRUEBAS" "juego-estable-$SELLO.pck"
python3 -I "$AQUI/herramientas/pagina_web.py" index.html "juego-estable-$SELLO.pck" "$PRUEBAS"
git config user.name "$U"; git config user.email "$ID+$U@users.noreply.github.com"
git add -A
git commit -q -m "La versión beta $SELLO pasa a todos" || { echo "Sin cambios"; exit 0; }
git push -q
echo "Pasado a todos: juego-estable-$SELLO.pck"
