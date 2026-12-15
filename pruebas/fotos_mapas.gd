extends Node
## Saca una foto de cada mapa entero (16 px por casilla), tal y como lo pinta el juego.
var P
var M
func _ready() -> void:
	P = get_parent()
	M = P.mundo
	_correr.call_deferred()
func _correr() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	Datos._noche_forzada = 0
	var sv := SubViewport.new()
	sv.transparent_bg = false
	sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	sv.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	add_child(sv)
	M.get_parent().remove_child(M)
	sv.add_child(M)
	M.visible = true
	M.position = Vector2.ZERO
	var k := 1.0 / 3.0
	M.scale = Vector2(k, k)
	var dir_out := str(Partida.args.get("cap", "/tmp/fotos"))
	var ids: Array = []
	for f in (str(Partida.args.get("solo","")).split(",") if Partida.args.has("solo") else DirAccess.get_files_at("res://datos/mapas")):
		f = f if f.ends_with(".json") else f + ".json"
		if f.ends_with(".json"):
			ids.append(f.get_basename())
	ids.sort()
	var info := {}
	for id in ids:
		M.cargar_mapa(id, -60, -60, "abajo")
		M.rotulo_t = 0.0
		M.mapa["oscuro"] = false
		M.tapa = 0.0
		M.pantalla = Vector2(M.ancho, M.alto) * M.T
		sv.size = Vector2i(M.ancho * 16, M.alto * 16)
		M.queue_redraw()
		for i in 4:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		sv.get_texture().get_image().save_png(dir_out.path_join(id + ".png"))
		info[id] = {"nombre": str(M.mapa.get("nombre", id)), "interior": bool(M.mapa.get("interior", false)), "ancho": M.ancho, "alto": M.alto, "region": str(M.mapa.get("region", "")), "salidas": M.mapa.get("salidas", [])}
		print("FOTO ", id)
	var fa := FileAccess.open(dir_out.path_join("info.json"), FileAccess.WRITE)
	fa.store_string(JSON.stringify(info))
	fa.close()
	get_tree().quit()
