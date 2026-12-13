extends Node
## Saca una captura con los botones táctiles, para ver cómo queda en una pantalla de móvil.
## Uso: godot --path . --resolution 1560x720 -- --prueba=res://pruebas/foto_movil.gd --tactil=1 --guardado=/tmp/no.json --foto=movil_horizontal

func _ready() -> void:
	_correr.call_deferred()

func _correr() -> void:
	var P = get_parent()
	for i in 10:
		await get_tree().process_frame
	for k in (1 if Partida.args.has("quieto") else 6):
		P.pulsar("aceptar")
		for i in 3:
			await get_tree().process_frame
	if not Partida.args.has("quieto"):
		P.mundo.paso("abajo")
	for i in 10:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var ruta := ProjectSettings.globalize_path("res://capturas/%s.png" % str(Partida.args.get("foto", "movil")))
	var err := get_viewport().get_texture().get_image().save_png(ruta)
	print("guardada en ", ruta, " error=", err)
	print("FOTO ", get_viewport().get_visible_rect().size)
	get_tree().quit()
