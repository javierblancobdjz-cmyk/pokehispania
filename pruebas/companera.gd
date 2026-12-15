extends Node
## Prueba de LA ALIMAÑA QUE TE SIGUE (15-12, solo beta; D-POKEHISPANIA-ALIMANA-TE-SIGUE): la primera del equipo va una casilla
## detrás; mirándola con Hablar·Ver hace su gesto, suena su grito y sale su frase; no entra en casas pequeñas; se apaga
## con un acompañante de misión; se quita y se pone en el menú.
## Uso: godot --headless --path . -- --prueba=res://pruebas/companera.gd --guardado=<copia de la partida de humo>

const MenuPausa = preload("res://codigo/menu.gd")  ## el menú de pausa: lleva «opciones» y «sel» como un diálogo
const UI = preload("res://codigo/ui.gd")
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
	return (t is Dialogo or t is MenuPausa) and not t.opciones.is_empty() and t._ultima()

func _apuntar() -> void:
	var t = arriba()
	if (t is Dialogo or t is MenuPausa) and not t.paginas.is_empty():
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

func cerrar_todo() -> void:
	for i in 40:
		if P.pila.is_empty() and not M.bloqueado:
			break
		P.pulsar("aceptar")
		await cuadros(3)

func en(mapa: String, x: int, y: int, d: String) -> void:
	M.cargar_mapa(mapa, x, y, d)
	await cuadros(3)
	await cerrar_todo()

func habla(d: String) -> int:
	var marca := vistos.size()
	await hablar(d)
	await cerrar_todo()
	return marca

func aqui(mapa: String, x: int, y: int) -> bool:
	return M.mapa_id == mapa and M.jx == x and M.jy == y

func donde() -> String:
	return "%s %d,%d" % [M.mapa_id, M.jx, M.jy]


func detras() -> Variant:
	return Companera.casilla(M)

func _correr() -> void:
	await cuadros(5)
	P.pulsar("aceptar")  # Continuar
	await cuadros(5)
	M = P.mundo
	Datos._noche_forzada = 0
	M.sin_encuentros = 99999
	Vida.cfg["pasea_persona"] = 0
	Vida.cfg["pasea_animal"] = 0
	Partida.datos.erase("companera")
	var eq: Array = Partida.datos["equipo"]
	ok(not eq.is_empty(), "la partida de prueba tiene equipo (%d)" % eq.size())
	# 0. En las demás pruebas está apagada.
	await en("dehesa_norte", 10, 17, "derecha")
	await andar("derecha")
	ok(Companera.cosa(M) == null and detras() == null, "en las pruebas de antes no sale (no les cambia nada)")
	Companera.en_pruebas = true
	# 1. Va una casilla detrás.
	await en("dehesa_norte", 10, 17, "derecha")
	ok(detras() == null, "recién llegado a un mapa aún no ha entrado detrás de ti")
	await andar("derecha")
	ok(detras() == Vector2i(10, 17) and aqui("dehesa_norte", 11, 17), "tras un paso va en la casilla que acabas de dejar (%s)" % str(detras()))
	var c: Dictionary = Companera.cosa(M)
	ok(str(c["sprite"]) == "alimanas/" + str(eq[0]["especie"]) and Arte.textura(str(c["sprite"])) != null, "es la primera del equipo, con su dibujo (%s)" % str(c["sprite"]))
	await andar("derecha", 2)
	ok(detras() == Vector2i(12, 17), "y te sigue paso a paso")
	await andar("arriba")
	ok(detras() == Vector2i(13, 17) and aqui("dehesa_norte", 13, 16), "también al doblar")
	ok(M.transitable(13, 17), "no estorba: su casilla se puede pisar")
	await foto("companera_1_detras")
	# 2. Girarse hacia ella y Hablar·Ver: gesto, grito y frase.
	var gritos := int(Sonido.cuenta.get("grito", 0))
	var marca := vistos.size()
	var esp := str(eq[0]["especie"])
	var d: Dictionary = Companera.de_especie(esp)
	M.dir = "abajo"
	await cuadros(1)
	P.pulsar("aceptar")
	await cuadros(2)
	ok(Companera.reacciones == 1 and Companera.ultima == esp and Companera.gesto == str(d["gesto"]), "al mirarla y pulsar Hablar·Ver reacciona con su gesto (%s)" % Companera.gesto)
	ok(Companera.gesto_t >= 0.0 and (Companera.gesto != "salto" or true), "el gesto se está viendo")
	await foto("companera_2_gesto")
	ok(int(Sonido.cuenta.get("grito", 0)) == gritos + 1 and Sonido.ultimo_grito == esp, "suena el grito de su especie")
	await pasar_textos()
	await cerrar_todo()
	var frase := str(d["frase"]).replace("{n}", Partida.Alimana.nombre(eq[0]))
	ok(dicho(frase.left(30), marca), "y sale su frase: «%s»" % frase.left(60))
	ok(not M.bloqueado, "después se sigue andando")
	# Mirando a otro lado no reacciona.
	M.dir = "arriba"
	await cuadros(1)
	P.pulsar("aceptar")
	await cuadros(3)
	await cerrar_todo()
	ok(Companera.reacciones == 1, "mirando a otro lado no reacciona")
	# 3. Con mote, la frase lleva el mote.
	var mote_antes := str(eq[0].get("mote", ""))
	eq[0]["mote"] = "Trasto"
	marca = vistos.size()
	M.dir = "abajo"
	await cuadros(1)
	P.pulsar("aceptar")
	await cuadros(2)
	await pasar_textos()
	await cerrar_todo()
	ok(dicho("Trasto", marca) and Companera.reacciones == 2, "si tiene mote, la frase lo usa")
	eq[0]["mote"] = mote_antes
	# 4. Todas las especies tienen gesto y frase, y caben.
	var faltan: Array = []
	var largas: Array = []
	var gestos := {}
	for id in Datos.alimanas:
		if str(id).begins_with("_"):
			continue
		if not Companera.cfg["especies"].has(id):
			faltan.append(id)
			continue
		var e: Dictionary = Companera.cfg["especies"][id]
		gestos[str(e["gesto"])] = true
		if not (str(e["gesto"]) in ["salto", "sacudida", "ladeo"]) or not str(e["frase"]).begins_with("{n} "):
			faltan.append(id)
		if UI.alto_parrafo(str(e["frase"]).replace("{n}", "Rabolumbrero"), 864, 30) > 134.0:
			largas.append(id)
	ok(faltan.is_empty() and gestos.size() == 3, "las %d especies tienen su gesto y su frase %s" % [Companera.cfg["especies"].size(), str(faltan)])
	ok(largas.is_empty(), "todas las frases caben en tres líneas %s" % str(largas))
	# Cada gesto mueve el dibujo.
	Companera.gesto = "salto"
	Companera.gesto_t = 0.25
	ok(Companera.desplazo().y < 0.0, "el salto la levanta del suelo")
	Companera.gesto = "sacudida"
	Companera.gesto_t = 0.05
	ok(Companera.desplazo().x != 0.0, "la sacudida la mueve a los lados")
	Companera.gesto = "ladeo"
	Companera.gesto_t = 0.1
	var v1: bool = Companera.vuelta()
	Companera.gesto_t = 0.3
	ok(v1 != Companera.vuelta(), "el ladeo la hace mirar a un lado y a otro")
	Companera.gesto_t = -1.0
	ok(Companera.desplazo() == Vector2.ZERO and not Companera.vuelta(), "sin gesto, quieta")
	# 5. Casas pequeñas: no entra; reaparece al salir.
	var casa := ""
	var grande := ""
	for id in ["casa_gomez", "cortijo", "casa_jugador", "laboratorio", "teatro", "hospital"]:
		if not FileAccess.file_exists(Datos.ruta("mapas/%s.json" % id)):
			continue
		var m: Dictionary = Datos.mapa(id)
		var lado := mini(str(m["filas"][0]).length(), m["filas"].size())
		if bool(m.get("interior", false)) and lado <= 9 and casa == "":
			casa = id
		if bool(m.get("interior", false)) and lado > 9 and grande == "":
			grande = id
	ok(casa != "", "hay una casa pequeña para probar (%s)" % casa)
	var sal: Dictionary = Datos.mapa(casa)["salidas"][0]
	M.cargar_mapa(casa, int(sal["x"]), int(sal["y"]) - 1, "arriba")
	await cuadros(3)
	await cerrar_todo()
	await andar("arriba")
	ok(Companera.cosa(M) == null and detras() == null, "en una casa pequeña (%s) no entra: se queda en la puerta" % casa)
	if grande != "":
		var sg: Dictionary = Datos.mapa(grande)["salidas"][0]
		M.cargar_mapa(grande, int(sg["x"]), int(sg["y"]) - 1, "arriba")
		await cuadros(3)
		await cerrar_todo()
		ok(Companera.cosa(M) != null, "en un interior grande (%s) sí entra" % grande)
	await en("dehesa_norte", 10, 17, "derecha")
	await andar("derecha")
	ok(detras() == Vector2i(10, 17), "al salir a la calle vuelve a ir detrás")
	# 6. Se quita y se pone (lo que hace el menú: «Alimaña detrás: no»).
	Partida.datos["companera"] = false
	ok(not Companera.puesta() and Companera.cosa(M) == null and detras() == null, "con «Alimaña detrás: no» no sale")
	var n_antes: int = Companera.reacciones
	M.dir = "izquierda"
	await cuadros(1)
	P.pulsar("aceptar")
	await cuadros(3)
	await cerrar_todo()
	ok(Companera.reacciones == n_antes, "ni reacciona")
	Partida.datos["companera"] = true
	ok(Companera.puesta() and detras() == Vector2i(10, 17), "con «sí» vuelve")
	# El menú lleva la opción.
	P.abrir_menu()
	await cuadros(4)
	var t = arriba()
	var esta := false
	var k_op := -1
	if t != null:
		for i in t.opciones.size():
			if str(t.opciones[i]) == "Alimaña detrás: sí":
				esta = true
				k_op = i
	ok(esta, "el menú tiene «Alimaña detrás: sí»")
	if k_op >= 0:
		await elige(k_op)
		await cuadros(3)
		t = arriba()
		ok(not Companera.puesta() and t != null and str(t.opciones[k_op]) == "Alimaña detrás: no", "al pulsarla pasa a «no» y queda apuntado en la partida")
		await elige(k_op)
		await cuadros(3)
		ok(Companera.puesta(), "y al pulsarla otra vez, a «sí»")
	await cerrar_todo()
	for i in 6:
		if P.pila.is_empty():
			break
		P.pulsar("cancelar")
		await cuadros(3)
	M.bloqueado = false
	# 7. Sin equipo no sale.
	var copia: Array = eq.duplicate()
	Partida.datos["equipo"] = []
	ok(Companera.cosa(M) == null, "sin alimañas no hay quien te siga")
	Partida.datos["equipo"] = copia
	# 8. Con un acompañante de misión (una oveja recogida), se apaga.
	await en("sierra_san_pedro", 13, 3, "derecha")
	var B: Dictionary = Partida.datos["banderas"]
	var puesta_b := ""
	for o in M.mapa.get("objetos", []):
		if str(o.get("tipo", "")) == "recoger" and str(o.get("sigue", "")) == "si" and puesta_b == "":
			puesta_b = str(o.get("bandera", ""))
	ok(puesta_b != "", "hay una oveja de las que siguen en la sierra")
	var tenia: bool = B.get(puesta_b, false)
	var entregada := false
	for o in M.mapa.get("objetos", []):
		if str(o.get("tipo", "")) == "prueba" and str(o.get("id", "")) == "anselmo":
			entregada = Partida.bandera(str(o.get("bandera", "")))
			B.erase(str(o.get("bandera", "")))
	B[puesta_b] = true
	await andar("abajo")
	ok(M._seguidores().size() >= 1 and detras() == null, "mientras sigue un acompañante de misión, la alimaña no va detrás")
	if not tenia:
		B.erase(puesta_b)
	M.sin_encuentros = 0
	Datos._noche_forzada = -1
	print("RESULTADO: %s (%d fallos)" % ["BIEN" if fallos == 0 else "MAL", fallos])
	get_tree().quit(1 if fallos > 0 else 0)
