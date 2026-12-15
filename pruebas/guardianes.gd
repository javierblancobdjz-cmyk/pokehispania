extends Node
## Prueba de LOS CUATRO GUARDIANES (15-12, solo beta; D-POKEHISPANIA-GUARDIANES).
## Uso: godot --headless --path . -- --prueba=res://pruebas/guardianes.gd --guardado=<copia de la partida de humo>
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


const Gu = preload("res://codigo/guardianes.gd")
const Rep = preload("res://codigo/reputacion.gd")

func _junto(x: int, y: int) -> Array:
	for par in [["arriba", Vector2i(0, 1)], ["abajo", Vector2i(0, -1)], ["izquierda", Vector2i(1, 0)], ["derecha", Vector2i(-1, 0)]]:
		var p: Vector2i = Vector2i(x, y) + par[1]
		if M.transitable(p.x, p.y) and M.objeto_en(p.x, p.y) == null:
			return [p.x, p.y, par[0]]
	return []

func _toca(mapa: String, x: int, y: int) -> int:
	if M.mapa_id != mapa:
		M.cargar_mapa(mapa, x, y, "abajo")
		await cuadros(2)
	var s: Array = _junto(x, y)
	await en(mapa, s[0], s[1], s[2])
	M.dir = s[2]
	await cuadros(1)
	var marca := vistos.size()
	P.pulsar("aceptar")
	await pasar_textos()
	return marca

func _cosa(id: String) -> Dictionary:
	for o in M.mapa.get("objetos", []):
		if str(o.get("id", "")) == id:
			return o
	return {}

## Para la prueba, el guardián a nivel 1 (los niveles de verdad los ajusta quien pruebe a mano).
func _flojo(mapa: String, id: String) -> void:
	for o in Datos.mapa(mapa).get("objetos", []):
		if str(o.get("id", "")) == id:
			o["nivel"] = 1
	_cosa(id)["nivel"] = 1
	Partida.curar_equipo()

func _se_ve(mapa: String, id: String) -> bool:
	if M.mapa_id != mapa:
		M.cargar_mapa(mapa, 1, 1, "abajo")
	var o := _cosa(id)
	return not o.is_empty() and M.objeto_visible(o)

func _fin() -> void:
	await pasar_textos()
	await cerrar_todo()

func _correr() -> void:
	await cuadros(5)
	P.pulsar("aceptar")  # Continuar
	await cuadros(5)
	M = P.mundo
	M.sin_encuentros = 99999
	Datos._noche_forzada = 0
	Datos._hora_forzada = 12
	var B: Dictionary = Partida.datos["banderas"]
	for k in B.keys():
		if str(k).begins_with("poder_") or str(k).begins_with("guardianes_") or str(k) in ["vencido_umbraal", "vencido_reina", "vencido_zanca", "vencido_viejo_risco", "campo_alarma_hecha", "campo_pinzas_hecha", "campo_charca_hecha"]:
			B.erase(k)
	for k in ["pluma_umbraal", "pluma_reina", "pluma_zanca"]:
		Partida.datos["objetos"].erase(k)
	for k in Partida.datos.keys():
		if str(k).begins_with("guardian_susto_"):
			Partida.datos.erase(k)
	Partida.poner_bandera("cuaderno")
	Partida.poner_bandera("reputacion_presentada")
	Partida.datos["reputacion"] = 40
	Partida.datos["corriendo"] = false
	Partida.sumar("red", 12)
	Partida.datos["equipo"] = [Alimana.crear("lincandela", 45)]  # un equipo que pueda con ellos en menos de seis turnos
	Partida.datos["equipo"][0]["ataques"] = ["salto_candela"]  # la prueba pega siempre con el primer ataque: que haga daño
	var marca := 0

	# ---------------- 1. El grabado: con la guía corta no se lee; con el 75 % abre la búsqueda
	var pct: float = load("res://codigo/estudio.gd").porcentaje()
	marca = await _toca("museo", 4, 0)
	await _fin()
	var antes: bool = pct < 75.0 and dicho("Con la guía más llena", marca) and not Gu.abierta()
	Gu.cfg()["guia_minima"] = 0
	marca = await _toca("museo", 4, 0)
	await foto("1_grabado")
	await _fin()
	ok(antes and Gu.abierta() and dicho("Cuentan que son los guardianes del campo", marca) and dicho("Paso uno: los encontramos", marca) and dicho("Los cuatro guardianes", marca), "el grabado del museo no se lee con la guía corta (%d %%); con el 75 %% hablan la guía y la Dra. Blanco y se abre «Los cuatro guardianes»" % int(pct))
	var diario: String = " ".join(Misiones.diario())
	ok(diario.contains("Umbraal (Peña Falcón") and diario.contains("pide reputación 55") and diario.contains("pide reputación 70"), "el diario lista cada guardián con la reputación que pide")

	# ---------------- 2. Umbraal: reputación 55, «La señal de alarma» y al amanecer; la red no sirve y a los 6 turnos se va
	var sin_rep: bool = not _se_ve("salto_gitano", "umbraal")
	Partida.datos["reputacion"] = 55
	Datos._hora_forzada = 7
	var sin_mision: bool = not _se_ve("salto_gitano", "umbraal")
	Partida.poner_bandera("campo_alarma_hecha")
	Datos._hora_forzada = 12
	var de_dia: bool = not _se_ve("salto_gitano", "umbraal")
	Datos._hora_forzada = 7
	ok(sin_rep and sin_mision and de_dia and _se_ve("salto_gitano", "umbraal"), "Umbraal no sale con reputación 40, ni sin «La señal de alarma», ni a mediodía; con todo y al amanecer, sí")
	_flojo("salto_gitano", "umbraal")
	var redes: int = Partida.cuantos("red") + Partida.cuantos("red_fina")
	marca = await _toca("salto_gitano", 29, 14)
	await foto("2_umbraal")
	var res: String = await combatir([1, 1, 1, 1, 1, 1])
	await _fin()
	ok(res == "se_va" and not Partida.bandera("vencido_umbraal") and (Partida.cuantos("red") + Partida.cuantos("red_fina")) < redes and dicho("Ese es Umbraal", marca) and dicho("la rapaz más grande de Europa", marca) and dicho("Hace el nido en lo alto de los árboles", marca), "no se captura (la red se gasta y no agarra), entre turnos se cuentan dos datos y a los seis turnos se va (%s)" % res)
	_flojo("salto_gitano", "umbraal")
	marca = await _toca("salto_gitano", 29, 14)
	res = await combatir()

	await _fin()
	ok(res == "victoria" and Partida.bandera("vencido_umbraal") and Partida.bandera("poder_desde_arriba") and Partida.cuantos("pluma_umbraal") == 1 and dicho("En el suelo deja una pluma negra", marca) and dicho("Poder «Desde arriba»", marca) and not _se_ve("salto_gitano", "umbraal"), "al ganarle deja la pluma negra y el poder «Desde arriba», y ya no vuelve")

	# ---------------- 3. Desde arriba: al cerrar el Mapa se ven los pasos ocultos del sitio
	M.cargar_mapa("sierra_san_pedro", 14, 9, "abajo")
	await cuadros(2)
	var hay := 0
	for o in M.mapa["objetos"]:
		if str(o.get("tipo", "")) == "paso_oculto" and M.objeto_visible(o):
			hay += 1
	Rep._avisos.clear()
	Gu.tras_mapa(M)
	ok(Gu._pasos.size() == hay and str(Rep._avisos.back()[0]).begins_with("Desde arriba:"), "«Desde arriba»: al cerrar el Mapa se señalan los pasos ocultos del sitio (%d) y sale su aviso" % hay)
	await cuadros(3)
	await foto("3_desde_arriba")

	# ---------------- 4. La Reina: reputación 60, al amanecer; corriendo se va hasta otro día
	Partida.datos["reputacion"] = 60
	var reina_sale: bool = _se_ve("dehesa_norte", "reina")
	var calzado := ""
	for id in Datos.objetos:
		if not str(id).begins_with("_") and Datos.objetos[id].get("clase", "") == "calzado":
			calzado = str(id)
	Partida.sumar(calzado, 1)
	await en("dehesa_norte", 18, 19, "arriba")
	Partida.datos["corriendo"] = true
	marca = vistos.size()
	Gu.al_pisar(M)
	await _fin()
	var susto: bool = dicho("Has llegado con prisa", marca) and not _se_ve("dehesa_norte", "reina")
	Partida.datos["corriendo"] = false
	Partida.datos.erase("guardian_susto_reina")
	marca = vistos.size()
	Gu.avisa(M, _cosa("vaquero_cipriano"))
	await _fin()
	var cipriano: bool = dicho("Ahí se posa la Reina", marca)
	_flojo("dehesa_norte", "reina")
	marca = await _toca("dehesa_norte", 18, 17)
	await foto("4_reina")
	res = await combatir()
	await _fin()
	ok(reina_sale and susto and cipriano and res == "victoria" and Partida.bandera("poder_vista_larga") and str(Datos.mapa("dehesa_norte")["objetos"].filter(func(o): return str(o.get("id", "")) == "reina")[0].get("texto_turnos", "")).contains("solo vive en la península ibérica") and dicho("una pluma con una mancha blanca", marca), "la Reina: Cipriano avisa; si se llega corriendo se va hasta otro día; andando, se le gana y deja «Vista larga»")
	M.cargar_mapa("sierra_san_pedro", 4, 16, "abajo")
	await cuadros(3)
	var escondidos := 0
	for o in M.mapa["objetos"]:
		if str(o.get("tipo", "")) == "objeto" and str(o.get("oculto", "")) == "si" and M.objeto_visible(o):
			escondidos += 1
	await foto("5_vista_larga")
	ok(Gu._brillos.size() == escondidos and escondidos > 0, "«Vista larga»: al entrar en un mapa brillan los objetos escondidos (%d en la Sierra de San Pedro)" % escondidos)

	# ---------------- 5. El Viejo del Risco: reputación 65; al ganarle, la Dra. Blanco y «Rastreo»
	var no_sale: bool = not Gu.deja_salir("viejo_risco")
	Partida.datos["reputacion"] = 65
	var t: Array = Gu.al_vencer({"id": "viejo_risco"})
	var rara: Array = Gu.mas_rara(M)
	M.cargar_mapa("sierra_san_pedro", 14, 9, "abajo")
	await cuadros(3)
	await foto("6_rastreo")
	ok(no_sale and Gu.deja_salir("viejo_risco") and " ".join(t).contains("Lo hemos conocido, que es mejor") and Partida.bandera("poder_rastreo") and rara.size() == 2 and not Gu._huellas.is_empty(), "el Viejo del Risco pide reputación 65; al ganarle habla la Dra. Blanco y deja «Rastreo»: huellas hacia la más rara (%s, %d huellas)" % [str(rara), Gu._huellas.size()])

	# ---------------- 6. La Abuela Zanca: reputación 70 y las dos misiones; «Vadear» y el cierre
	Partida.datos["reputacion"] = 70
	var sin_misiones: bool = not _se_ve("siberia", "zanca")
	Partida.poner_bandera("campo_pinzas_hecha")
	Partida.poner_bandera("campo_charca_hecha")
	var agua: bool = not M.transitable(18, 5)
	_flojo("siberia", "zanca")
	marca = await _toca("siberia", 28, 5)
	await foto("7_zanca")
	res = await combatir()
	await _fin()
	ok(sin_misiones and res == "victoria" and Partida.bandera("poder_vadear") and dicho("hoy se habla bajito", marca) and str(Datos.mapa("siberia")["objetos"].filter(func(o): return str(o.get("id", "")) == "zanca")[0].get("texto_turnos", "")).contains("En invierno se va a África") and dicho("una pluma negra con brillo verde", marca), "la Abuela Zanca pide reputación 70 y las misiones de las pinzas y la charca; al ganarle deja «Vadear»")
	ok(agua and M.transitable(18, 5) and M.transitable(18, 4) and M.transitable(18, 6), "las pasaderas del embalse no se pisan sin el poder y sí con él")
	await en("siberia", 18, 5, "arriba")
	await cuadros(3)
	await foto("8_pasaderas")
	ok(Gu.todos() and Partida.bandera("guardianes_cierre") and dicho("Cuatro plumas, un pincel y una guía casi llena", marca) and dicho("un camino pintado detrás del árbol", marca), "con los cuatro hablan la Profesora Encina y la Dra. Blanco: queda el gancho del camino pintado")
	print("RESULTADO: %s (%d fallos)" % ["BIEN" if fallos == 0 else "MAL", fallos])
	get_tree().quit(1 if fallos > 0 else 0)
