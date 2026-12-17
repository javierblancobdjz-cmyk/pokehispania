extends Node
## Fotos de la escena del atajo del Laberinto de los cerezos, a ritmo de verdad (no es una prueba: se mira).
## Uso: godot --path . --resolution 540x1170 -- --prueba=res://pruebas/fotos_atajo.gd --ritmo=1 --tactil=1 --guardado=<copia> --cap=<carpeta>
const AbrePaso = preload("res://codigo/abre_paso.gd")
var P
var n := 0
var acaba := false
func _ready() -> void:
	P = get_parent()
	_correr.call_deferred()
func _correr() -> void:
	for i in 8: await get_tree().process_frame
	P.pulsar("aceptar")
	for i in 8: await get_tree().process_frame
	var M = P.mundo
	Partida.datos["banderas"].erase("vencido_vieja_cerezo")
	Partida.poner_bandera("visto_laberinto_cerezos")
	M.cargar_mapa("laberinto_cerezos", 22, 17, "arriba")
	for i in 20: await get_tree().process_frame
	var v: Dictionary = {}
	for o in M.mapa["objetos"]:
		if str(o.get("id", "")) == "vieja_cerezo": v = o
	var t: Array = AbrePaso.pasos(M, v)
	Partida.poner_bandera("vencido_vieja_cerezo")
	_lleva(M, v, t)
	var t0 := Time.get_ticks_msec()
	var ult := 0
	while not acaba:
		await RenderingServer.frame_post_draw
		if Time.get_ticks_msec() - ult > 500:
			ult = Time.get_ticks_msec()
			get_viewport().get_texture().get_image().save_png(str(Partida.args["cap"]).path_join("atajo_%02d.png" % n))
			n += 1
		if not P.pila.is_empty() and Time.get_ticks_msec() - _desde > 1900:
			_desde = Time.get_ticks_msec()
			P.pulsar("aceptar")
		elif P.pila.is_empty():
			_desde = Time.get_ticks_msec()
		await get_tree().process_frame
	print("ESCENA %.1f s, %d fotos" % [(Time.get_ticks_msec() - t0) / 1000.0, n])
	get_tree().quit()
var _desde := 0
func _lleva(M, v, t) -> void:
	await AbrePaso.correr(M, v, t)
	acaba = true
