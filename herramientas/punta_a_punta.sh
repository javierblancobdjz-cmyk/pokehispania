#!/bin/bash
# Pasa pruebas/punta_a_punta.gd sobre la beta (esta carpeta) y sobre la versión de todos (la rama que dice
# herramientas/rama_de_todos.txt, en una copia aparte que se borra al acabar). Sale con 1 si en alguna no se puede terminar
# la historia. La llama publicar_web.sh antes de cada publicación. Uso: bash herramientas/punta_a_punta.sh
cd "$(dirname "$0")/.."
T=$(mktemp -d)
pasa() {  # carpeta, nombre
  ( cd "$1" && godot --headless --path . -- --prueba=res://pruebas/punta_a_punta.gd --guardado="$T/$2.json" --semilla=7 > "$T/$2.log" 2>&1 ) & local p=$!
  for i in $(seq 1 300); do kill -0 $p 2>/dev/null || break; grep -q "SCRIPT ERROR\|Parse Error" "$T/$2.log" 2>/dev/null && break; sleep 2; done
  kill $p 2>/dev/null
  if grep -q "^RESULTADO: BIEN" "$T/$2.log"; then echo "Punta a punta, $2: BIEN ($(grep 'pasos andados' "$T/$2.log" | sed 's/^ *//'))"; return 0; fi
  echo "Punta a punta, $2: MAL"; grep "^FALLO\|SCRIPT ERROR\|Parse Error" "$T/$2.log" | head -5; return 1
}
MAL=0
pasa . beta || MAL=1
RAMA=$(cat herramientas/rama_de_todos.txt)
git worktree add -q --detach "$T/todos_fuente" "$RAMA" || { echo "No encuentro la rama de la versión de todos ($RAMA)."; exit 1; }
cp pruebas/punta_a_punta.gd "$T/todos_fuente/pruebas/"
( cd "$T/todos_fuente" && godot --headless --path . --import >/dev/null 2>&1 )
pasa "$T/todos_fuente" todos || MAL=1
git worktree remove --force "$T/todos_fuente"
exit $MAL
