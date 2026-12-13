#!/bin/zsh
# Doble clic: abre Pokehispania en una ventana del Mac.
cd "$(dirname "$0")" && exec /opt/homebrew/bin/godot --path . >/dev/null 2>&1
