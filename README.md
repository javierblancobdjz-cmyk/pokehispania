# Pokehispania — código fuente

Juego de capturar y criar «alimañas» de la fauna ibérica, ambientado en Extremadura. Proyecto personal, hecho con **Godot 4.8** (GDScript). Arte propio, dibujado como texto en `arte/`.

- **Esta rama (`fuente`)** es el proyecto de Godot.
- **La rama `main`** es solo la web compilada que sirve GitHub Pages: no se edita a mano.

## Qué hay

| Carpeta | Qué es |
|---|---|
| `codigo/` | Las reglas del juego (GDScript). |
| `datos/` | Alimañas, ataques, mapas, misiones, tienda, región (CSV y JSON). |
| `arte/` | Dibujos como rejillas de letras; colores en `arte/paleta.txt`. |
| `ALIMANAS/`, `MISIONES/`, `MAPAS/` | Fichas de texto para cambiar el juego sin programar; cada una con su `LEEME.md`. |
| `herramientas/` | Comprobar y aplicar las fichas, pintar dibujos, publicar. |
| `pruebas/` | Pruebas que juegan solas. |
| `supabase/` | SQL del guardado en internet y de las salas de combate. |
| `web_extra/` | Manifiesto e iconos de la versión web. |

Más detalle en `LEEME.md`.

## Abrir y probar

Abrir `project.godot` con Godot 4.8. Prueba de humo:

```
godot --headless --path . -- --prueba=res://pruebas/humo.gd --guardado=/tmp/p.json
```

## Exportar a web

Con las plantillas de exportación de Godot 4.8 instaladas (el preset «Web» está en `export_presets.cfg`):

```
godot --headless --path . --export-release "Web" exportado/web/index.html
```

## Publicar

```
bash herramientas/publicar_web.sh
```

Hace falta `gh auth login`. El script, por este orden: sella la versión, guarda el fuente en la rama `fuente` y lo sube, exporta la web y la sube a `main` con el hash del fuente en el mensaje («Versión de navegador AAAA-MM-DD HH:MM (fuente abc1234)»).

## Servidor

Supabase, plan gratuito. `datos/config.json` lleva la dirección y la clave **pública** del proyecto (las mismas que van dentro del juego publicado). Las tablas no se tocan desde fuera: todo pasa por las funciones de `supabase/`. Aquí no hay, ni debe haber, ninguna clave secreta.
