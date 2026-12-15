extends Node
## Prueba del fallo de Canelo (D-POKEHISPANIA-CANELO-SIGUE-ENTRE-MAPAS, 15-12): «cuando salgo hacia el norte Canelo se
## pierde». El perro (misión 34, «sigue: si» + «sigue_hasta: hecha_eusebio») tiene que seguir al jugador de mapa en
## mapa desde el claro del monte hasta entregárselo a Eusebio en Villarreal; la cuenta de la misión se guarda aunque
## no se vea; el modo creador no lo rompe; las ovejas (que se entregan en su mismo mapa) siguen como antes.
## Uso: godot --headless --path . -- --prueba=res://pruebas/canelo_sigue.gd --guardado=<copia de la partida de humo>

const Dialogo = preload("res://codigo/dialogo.gd")
const Combate = preload("res://codigo/combate.gd")
const Alimana = preload("res://codigo/alimana.gd")

var P
var M
var fallos := 0
var vistos: Array = []
var _apuntadas := {}

func ok(c: bool, t: String) -> void:
	print(("OK     " if c else "FALLO  ") + t)
	if not c:
		fallos += 1

func _ready() -> void:
	P = get_parent()
	_correr.call_deferred()

func cuadros(n: int = 2) -> void:
	for i in n:
		await get_tree().process_frame

func foto(nombre: String) -> void:
	if not Partida.args.has("cap") or DisplayServer.get_name() == "headless":
		return
	await cuadros(6)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(str(Partida.args["cap"]).path_join(nombre + ".png"))

func arriba():
	return P.pila.back() if not P.pila.is_empty() else null

func con_opciones() -> bool:
	var t = arriba()
	return t is Dialogo and not t.opciones.is_empty() and t._ultima()

func _apuntar() -> void:
	var t = arriba()
	if t is Dialogo and not t.paginas.is_empty():
		var clave := "%d:%d" % [t.get_instance_id(), t.i]
		if not _apuntadas.has(clave):
			_apuntadas[clave] = true
			vistos.append(str(t.paginas[t.i]))

func dicho(trozo: String, desde: int = 0) -> bool:
	for k in range(desde, vistos.size()):
		if str(vistos[k]).contains(trozo):
			return true
	return false

func el_combate():
	for n in P.pila:
		if n is Combate:
			return n
	return null

## Pasa textos hasta que no quede nada, haya que elegir o se abra un combate. foto_en: trozo de texto ante el que sacar foto.
func pasar_textos(foto_en: String = "", nombre_foto: String = "") -> void:
	for i in 900:
		await cuadros(2)
		_apuntar()
		if foto_en != "" and not vistos.is_empty() and str(vistos.back()).contains(foto_en):
			await foto(nombre_foto)
			foto_en = ""
		if con_opciones() or el_combate() != null:
			return
		if P.pila.is_empty() and not M.bloqueado and not M.moviendo:
			return
		if not P.pila.is_empty():
			P.pulsar("aceptar")

func elige(k: int) -> void:
	var t = arriba()
	t.sel = k
	t.cerrado.emit(k)
	await cuadros(3)

## Habla hacia d desde donde está.
func hablar(d: String) -> void:
	M.dir = d
	await cuadros(1)
	P.pulsar("aceptar")
	await pasar_textos()

## Lleva el combate abierto hasta el final. acciones: opciones del menú del combate que se prueban antes de luchar
## (1 = red, 4 = huir); después siempre Luchar con el primer ataque. Devuelve el resultado.
func combatir(acciones: Array = [], fotos: Dictionary = {}) -> String:
	var c = el_combate()
	if c == null:
		return "sin_combate"
	var res := [""]
	c.terminado.connect(func(r): res[0] = r)
	var pendientes := acciones.duplicate()
	for i in 8000:
		if res[0] != "":
			break
		_apuntar()
		for trozo in fotos.keys():
			if not vistos.is_empty() and str(vistos.back()).contains(trozo):
				await foto(fotos[trozo])
				fotos.erase(trozo)
		if c.intro != "":
			c.saltar_entrada()
			await cuadros(1)
			continue
		if con_opciones():
			var t = arriba()
			if str(t.opciones[0]) == "Luchar" and not pendientes.is_empty():
				await elige(int(pendientes.pop_front()))
			else:
				await elige(0)
		else:
			P.pulsar("aceptar")
			await cuadros(2)
	for i in 900:
		await cuadros(2)
		_apuntar()
		for trozo in fotos.keys():
			if not vistos.is_empty() and str(vistos.back()).contains(trozo):
				await foto(fotos[trozo])
				fotos.erase(trozo)
		if P.pila.is_empty() and not M.bloqueado and not M.moviendo:
			break
		if not P.pila.is_empty():
			P.pulsar("aceptar")
	return res[0]

func andar(d: String, n: int = 1) -> void:
	for i in n:
		var mapa_antes: String = M.mapa_id
		M.mover(d)
		for k in 60:
			await cuadros(1)
			if not M.moviendo:
				break
		await pasar_textos()
		if M.mapa_id != mapa_antes:
			await cuadros(3)
			return

func perros() -> Array:
	var r: Array = []
	for o in M._seguidores():
		if str(o.get("objeto_mision", "")) == "canelo":
			r.append(o)
	return r

func _correr() -> void:
	await cuadros(5)
	P.pulsar("aceptar")  # Continuar
	await cuadros(5)
	M = P.mundo
	Datos._noche_forzada = 0
	M.sin_encuentros = 99999
	var B: Dictionary = Partida.datos["banderas"]
	for b in ["cogido_jaraltajo_centro_8_3", "cuenta_canelo", "hecha_eusebio"]:
		B.erase(b)
	for s in ["villarreal", "jaraltajo_centro"]:
		Partida.datos["visitados"][s] = true

	# ---------------- 1. Recogerlo en el claro
	M.cargar_mapa("jaraltajo_centro", 8, 4, "arriba")
	await cuadros(3)
	var canelo = M.objeto_en(8, 3)
	ok(canelo != null and str(canelo.get("objeto_mision", "")) == "canelo" and str(canelo.get("sigue", "")) == "si" and str(canelo.get("sigue_hasta", "")) == "hecha_eusebio" and perros().is_empty(), "Canelo está enganchado en el claro del monte y todavía no sigue a nadie")
	var marca := vistos.size()
	await hablar("arriba")
	await cuadros(3)
	ok(dicho("¡Canelo!", marca) and M.cuenta("canelo") == 1 and M.objeto_en(8, 3) == null and perros().size() == 1, "al soltarlo cuenta para la misión y empieza a seguirte")

	# ---------------- 2. Salir por el norte: el fallo
	M.cargar_mapa("jaraltajo_centro", 6, 2, "arriba")
	await cuadros(2)
	await andar("arriba", 3)
	ok(M.mapa_id == "villarreal", "por el norte del claro se sale a Villarreal (%s %d,%d)" % [M.mapa_id, M.jx, M.jy])
	ok(perros().size() == 1 and M.cuenta("canelo") == 1, "y Canelo sigue contigo en Villarreal (antes se perdía)")
	await andar("arriba", 2)
	var detras: Vector2i = M._estela[M._estela.size() - 1] if not M._estela.is_empty() else Vector2i(-1, -1)
	ok(M._estela.size() >= 1 and detras != Vector2i(M.jx, M.jy) or M._estela.size() >= 2, "a los dos pasos ya va detrás, por donde has pasado")
	await foto("canelo_1_en_villarreal")

	# ---------------- 3. Guardar y volver a entrar; otros mapas; modo creador
	var copia: Dictionary = Partida.datos.duplicate(true)
	ok(Partida.aplicar(copia) and M.cuenta("canelo") == 1, "al guardar y cargar, el objeto de misión sigue contado")
	B = Partida.datos["banderas"]   # al cargar, la partida estrena diccionarios
	M.cargar_mapa(M.mapa_id, M.jx, M.jy, "arriba")
	ok(perros().size() == 1, "y al volver a entrar Canelo sigue ahí")
	M.cargar_mapa("casa", 4, 4, "abajo")
	ok(perros().size() == 1, "también si te vas a otro sitio antes de entregarlo")
	var era_creador = Nube.creador
	Nube.creador = true
	Partida.datos["fantasma"] = true
	M.cargar_mapa("jaraltajo_centro", 6, 5, "arriba")
	ok(perros().size() == 1 and M.cuenta("canelo") == 1 and M.objeto_en(8, 3) == null, "en modo creador (atravesando paredes) no se pierde ni se puede recoger dos veces")
	M.cargar_mapa("villarreal", 16, 16, "arriba")
	ok(perros().size() == 1 and M.cuenta("canelo") == 1, "ni al saltar de mapa como creador")
	Partida.datos.erase("fantasma")
	Nube.creador = era_creador

	# ---------------- 4. Entregarlo a Eusebio
	await cuadros(3)
	var eus = M.objeto_en(16, 15)
	ok(eus != null and str(eus.get("id", "")) == "eusebio" and str(eus.get("pide", "")) == "canelo x1", "Eusebio lo espera en Villarreal")
	marca = vistos.size()
	await hablar("arriba")
	await cuadros(6)
	for i in 30:
		if P.pila.is_empty() and not M.bloqueado:
			break
		P.pulsar("aceptar")
		await cuadros(3)
	ok(dicho("¡Canelo!", marca) and Partida.bandera("hecha_eusebio"), "al llevárselo, la prueba se cumple")
	ok(perros().is_empty(), "y Canelo se queda con su amo: deja de seguirte")
	M.cargar_mapa("jaraltajo_centro", 8, 4, "arriba")
	ok(perros().is_empty() and M.objeto_en(8, 3) == null, "tampoco vuelve a aparecer en el claro")

	# ---------------- 5. Las ovejas, como siempre
	var ovejas: Array = []
	for o in Datos.mapa("sierra_san_pedro").get("objetos", []):
		if str(o.get("tipo", "")) == "recoger" and str(o.get("objeto_mision", "")) == "oveja":
			ovejas.append(o)
	var antes := {}
	for o in ovejas:
		antes[o["bandera"]] = B.get(o["bandera"])
		B[o["bandera"]] = true
	var hecha_antes = B.get("hecha_anselmo")
	B.erase("hecha_anselmo")
	M.cargar_mapa("sierra_san_pedro", int(ovejas[0]["x"]), int(ovejas[0]["y"]), "abajo")
	var n_en_su_mapa: int = M._seguidores().size()
	M.cargar_mapa("casa", 4, 4, "abajo")
	ok(ovejas.size() == 3 and n_en_su_mapa == 3 and M._seguidores().is_empty(), "las ovejas siguen en su sierra y no se van contigo a otro mapa (como antes)")
	for o in ovejas:
		if antes[o["bandera"]] == null:
			B.erase(o["bandera"])
		else:
			B[o["bandera"]] = antes[o["bandera"]]
	if hecha_antes != null:
		B["hecha_anselmo"] = hecha_antes
	M.sin_encuentros = 0
	Datos._noche_forzada = -1
	print("RESULTADO: %s (%d fallos)" % ["BIEN" if fallos == 0 else "MAL", fallos])
	get_tree().quit(1 if fallos > 0 else 0)
