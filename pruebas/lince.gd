extends Node
## Prueba del LINCE DIFÍCIL (15-12, solo beta; D-POKEHISPANIA-LINCE-DIFICIL): el Viejo del Risco ya no está en el risco. Puzzle de la
## segunda cámara trampa (tres pasos, uno del lince), aparición rara en el claro de los conejos (pista, crepúsculo, 30 combates,
## 1 de cada 50), red que se gasta y nunca agarra, huida a los 6 turnos y victoria como antes.
## Uso: godot --headless --path . -- --prueba=res://pruebas/lince.gd --guardado=<copia de la partida de humo> [--cap=carpeta]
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


const Lince = preload("res://codigo/lince.gd")

## ¿Se llega andando de una casilla a otra? (sin contar cuestas de un solo sentido)
func llega(x0: int, y0: int, x1: int, y1: int) -> bool:
	var vistas := {Vector2i(x0, y0): true}
	var cola: Array = [Vector2i(x0, y0)]
	while not cola.is_empty():
		var c: Vector2i = cola.pop_front()
		if c == Vector2i(x1, y1):
			return true
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n: Vector2i = c + d
			if not vistas.has(n) and M.transitable(n.x, n.y):
				vistas[n] = true
				cola.append(n)
	return false

## Mira la señal de delante y contesta a «¿Atas aquí la cámara?» (0 sí, 1 no; -1 = no debe preguntar). Devuelve si preguntó.
func mirar_senal(d: String, respuesta: int) -> bool:
	await hablar(d)
	var pregunto := con_opciones()
	if pregunto:
		await elige(max(respuesta, 1) if respuesta < 0 else respuesta)
		await pasar_textos()
	await cerrar_todo()
	return pregunto

func _correr() -> void:
	await cuadros(5)
	P.pulsar("aceptar")  # Continuar
	await cuadros(5)
	M = P.mundo
	Partida.datos["reputacion"] = 65  # desde el 15-12 (GUARDIANES) el Viejo del Risco pide reputación 65
	Datos._noche_forzada = 0
	M.sin_encuentros = 99999
	var B: Dictionary = Partida.datos["banderas"]
	for b in ["camara_lince", "pista_lince", "vencido_viejo_risco"]:
		B.erase(b)
	Partida.datos.erase("lince_combates")
	Partida.poner_bandera("foto_vista")
	Partida.poner_bandera("vencido_barquero_lucio")
	for s in ["alburquerque", "sierra_san_pedro", "alcantara"]:
		Partida.datos["visitados"][s] = true
	Partida.datos["cuaderno"].erase("lincandela")
	Partida.datos["objetos"].erase("pincel_lince")
	var fuerte: Dictionary = Alimana.crear("rabolumbre", 60)
	Partida.datos["equipo"] = [fuerte]
	var cfg_lince: Dictionary = Datos.config["lince"]
	ok(int(cfg_lince["combates"]) == 30 and int(cfg_lince["uno_de"]) == 50 and int(cfg_lince["turnos"]) == 6, "los números de Javier: 30 combates, 1 de cada 50, 6 turnos")

	# ---------------- 1. El risco ya no tiene al Viejo, ni al atardecer
	Datos._hora_forzada = 19
	await en("sierra_san_pedro", 1, 10, "derecha")
	var o = M.objeto_en(2, 10)
	var marca: int = vistos.size()
	await hablar("derecha")
	await cerrar_todo()
	ok(o != null and str(o.get("tipo", "")) == "invisible" and el_combate() == null and dicho("Habría que contárselo a la Dra. Blanco", marca), "al atardecer en el risco no hay lince: solo rastros, y manda a la Dra. Blanco")
	var viejo: Dictionary = Lince._cosa(M, "viejo_risco")
	ok(not viejo.is_empty() and not M.objeto_visible(viejo) and str(viejo.get("red_inutil", "")) == "si" and int(viejo.get("huye_turnos", 0)) == 6 and int(viejo.get("nivel", 0)) == 22 and str(viejo.get("ataques", "")).contains("salto_candela"), "el Viejo no está puesto en el mapa: nivel 22 y ataques de siempre, red inútil y huida a los 6 turnos")

	# ---------------- 2. Las seis señales, sin cámara: se miran y no preguntan
	var senales := 0
	for x in M.mapa["objetos"]:
		if str(x.get("guion", "")) == "lince_senal" and M.objeto_visible(x):
			senales += 1
	await en("sierra_san_pedro", 27, 18, "arriba")
	marca = vistos.size()
	var pregunto: bool = await mirar_senal("arriba", -1)
	ok(senales == 6 and not pregunto and dicho("Una huella redonda, de cuatro dedos y sin marca de uñas.", marca), "hay seis señales (dos por paso) y sin cámara solo se miran")
	await foto("lince_1_huella")

	# ---------------- 3. La Dra. Blanco presta la segunda cámara
	await en("sierra_san_pedro", 33, 23, "arriba")
	marca = vistos.size()
	await hablar("arriba")
	await cerrar_todo()
	ok(Partida.bandera("camara_lince") and dicho("Toma, la otra cámara.", marca) and dicho("Recibes la segunda cámara trampa.", marca), "en el arroyo, la Dra. Blanco presta la segunda cámara y explica las señales")
	marca = vistos.size()
	await hablar("arriba")
	await cerrar_todo()
	ok(dicho("Tres pasos, y solo uno es del lince.", marca), "y si se le vuelve a hablar, repite cómo distinguirlas")

	# ---------------- 4. Los pasos equivocados: sale el otro animal y se explica el fallo; se puede repetir
	await en("sierra_san_pedro", 17, 25, "arriba")
	marca = vistos.size()
	pregunto = await mirar_senal("arriba", 1)
	ok(pregunto and not dicho("zorro", marca), "con la cámara, al mirar una señal pregunta si se ata allí; con «No» no pasa nada")
	marca = vistos.size()
	pregunto = await mirar_senal("arriba", 0)
	ok(pregunto and dicho("cruza un zorro", marca) and dicho("marcaban las uñas", marca) and not Partida.bandera("pista_lince"), "paso del zorro: la foto es de un zorro y la Dra. Blanco dice que la huella marcaba las uñas")
	await en("sierra_san_pedro", 23, 13, "arriba")
	marca = vistos.size()
	pregunto = await mirar_senal("arriba", 0)
	ok(pregunto and dicho("jabalina con cuatro rayones", marca) and dicho("era de pezuña", marca) and not Partida.bandera("pista_lince"), "paso del jabalí (desde la otra señal): la foto es de jabalíes y se explica la pezuña")
	await foto("lince_2_hozadura")

	# ---------------- 5. El paso del lince: la foto del Viejo y la pista
	Partida.datos["lince_combates"] = 7
	await en("sierra_san_pedro", 21, 17, "arriba")
	marca = vistos.size()
	pregunto = await mirar_senal("arriba", 0)
	ok(pregunto and dicho("un lince viejo con una cicatriz en el hocico", marca) and dicho("¡Es él! El Viejo del Risco.", marca) and Partida.bandera("pista_lince") and Lince.combates() == 0, "paso del cruce: la foto es del Viejo cazando conejos, queda la pista y la cuenta de combates empieza en 0")
	marca = vistos.size()
	pregunto = await mirar_senal("arriba", -1)
	ok(not pregunto, "con la pista ya no se vuelve a poner la cámara")
	await en("sierra_san_pedro", 33, 23, "arriba")
	marca = vistos.size()
	await hablar("arriba")
	await cerrar_todo()
	ok(dicho("Caza en el claro de los conejos", marca) and dicho("Combates ganados en la sierra desde la foto: 0 de 30.", marca), "la Dra. Blanco dice dónde caza y lleva la cuenta de combates")

	# ---------------- 6. El claro de los conejos y las condiciones para que salga
	# A estas alturas del juego (ganado el barquero) las misiones de la sierra están hechas y sus guardas, apartados.
	for mi in Datos.misiones:
		if str(mi.get("bandera", "")) != "":
			Partida.poner_bandera(str(mi["bandera"]))
	for x in M.mapa["objetos"]:
		if str(x.get("bloquea", "")) != "" and str(x.get("id", "")) != "":
			Partida.poner_bandera("vencido_" + str(x["id"]))
			Partida.poner_bandera("hecha_" + str(x["id"]))
	B.erase("vencido_viejo_risco")
	await en("sierra_san_pedro", 27, 18, "arriba")
	var claro := 0
	for yy in range(2, 5):
		for xx in range(8, 12):
			if M.letra(xx, yy) == "y" and bool(M.casilla(xx, yy).get("encuentro", false)):
				claro += 1
	ok(claro == 12 and str(M.mapa["encuentros"].get("y", "")) == "claro_conejos" and llega(27, 18, 9, 3) and llega(33, 23, 9, 3) == false and str(Datos.encuentros["claro_conejos"][0]["id"]) == "gazapin", "el claro de los conejos son 12 casillas de hierba alta, se llega andando desde el cruce y lo que más sale son conejos (%d, %s)" % [claro, llega(27, 18, 9, 3)])
	cfg_lince["uno_de"] = 1
	var pila0: int = P.pila.size()
	Partida.datos["lince_combates"] = 30
	Datos._hora_forzada = 13
	Lince.al_encuentro(M, "claro_conejos")
	var de_dia: bool = P.pila.size() == pila0
	Datos._hora_forzada = 19
	Partida.datos["lince_combates"] = 29
	Lince.al_encuentro(M, "claro_conejos")
	var con_29: bool = P.pila.size() == pila0
	Partida.datos["lince_combates"] = 30
	Lince.al_encuentro(M, "sierra_san_pedro")
	var otra_hierba: bool = P.pila.size() == pila0
	B.erase("pista_lince")
	Lince.al_encuentro(M, "claro_conejos")
	var sin_pista: bool = P.pila.size() == pila0
	Partida.poner_bandera("pista_lince")
	ok(de_dia and con_29 and otra_hierba and sin_pista, "no sale a mediodía, ni con 29 combates, ni en otra hierba, ni sin la pista (%s %s %s %s)" % [de_dia, con_29, otra_hierba, sin_pista])
	# Con la semilla fija y el 1 de cada 50 de verdad: ¿a la de cuántas sale?
	cfg_lince["uno_de"] = 50
	Partida.rng.seed = 20261215
	var veces := 0
	for i in 3000:
		veces += 1
		Lince.al_encuentro(M, "claro_conejos")
		if P.pila.size() != pila0:
			break
	ok(veces > 1 and veces < 3000 and P.pila.size() != pila0, "con la semilla 20261215 y 1 de cada 50, el Viejo sale al encuentro número %d de esa hierba" % veces)
	print("       (sale al encuentro número %d)" % veces)

	# ---------------- 7. El combate: la red se gasta y no agarra; a los 6 turnos se va
	Partida.datos["objetos"]["red"] = 4
	Partida.datos["objetos"]["red_fina"] = 3
	marca = vistos.size()
	await pasar_textos()
	var c = el_combate()
	ok(c != null and not c.salvaje and c.red_inutil and c.huye_turnos == 6 and str(c.rival["especie"]) == "lincandela" and int(c.rival["nivel"]) == 22 and str(c.rival.get("entrada", "")) == "jefe" and dicho("La hierba del claro se abre sin ruido.", marca), "sale con entrada de jefe, a nivel 22, y la red se puede lanzar")
	var res: String = await combatir([1, 1, 1, 1, 1, 1], {"Lanzas la red": "lince_3_red"})
	var zafadas := 0
	for k in range(marca, vistos.size()):
		if str(vistos[k]).contains("Se zafa de la red como si no estuviera."):
			zafadas += 1
	ok(res == "se_va" and zafadas == 6 and Partida.cuantos("red") == 0 and Partida.cuantos("red_fina") == 1, "seis redes lanzadas, las seis gastadas y de las seis se zafa (%s, %d; quedan %d y %d)" % [res, zafadas, Partida.cuantos("red"), Partida.cuantos("red_fina")])
	var guardado := false
	for ind in Partida.datos["equipo"] + Partida.datos["caja"]:
		if str(ind["especie"]) == "lincandela":
			guardado = true
	ok(dicho("se pierde entre las jaras", marca) and not Partida.bandera("vencido_viejo_risco") and Lince.combates() == 0 and not guardado and M.mapa_id == "sierra_san_pedro", "a los 6 turnos se pierde entre las jaras: no queda vencido ni capturado y la cuenta vuelve a 0")

	# ---------------- 8. La cuenta sube con los combates ganados en la sierra
	fuerte["vida"] = Alimana.vida_max(fuerte)
	P.iniciar_encuentro("sierra_san_pedro")
	await cuadros(3)
	res = await combatir()
	ok(res == "victoria" and Lince.combates() == 1, "un combate ganado en la sierra cuenta uno (%s, %d)" % [res, Lince.combates()])

	# ---------------- 9. Si te gana, también vuelve a empezar; andando por el claro, sale de verdad
	cfg_lince["uno_de"] = 1
	Datos.config["prob_encuentro"] = 1.0
	Partida.datos["lince_combates"] = 30
	Partida.datos["equipo"] = [Alimana.crear("gazapin", 3)]
	await en("sierra_san_pedro", 7, 3, "derecha")
	M.sin_encuentros = 0
	marca = vistos.size()
	M.mover("derecha")
	for k in 60:
		await cuadros(1)
		if not M.moviendo:
			break
	await pasar_textos()
	ok(el_combate() != null and str(el_combate().rival.get("mote", "")) == "Viejo del Risco", "pisando la hierba del claro al atardecer, con 30 combates, salta el Viejo")
	res = await combatir()
	ok(res == "derrota" and Lince.combates() == 0 and not Partida.bandera("vencido_viejo_risco") and dicho("tardará en fiarse otra vez", marca) and M.mapa_id == "alburquerque", "si te gana despiertas en Alburquerque y la cuenta vuelve a 0 (%s, %s)" % [res, M.mapa_id])

	# ---------------- 10. Ganarle: pincel, visto en el Cuaderno, cierre de la Dra. Blanco, y no vuelve
	fuerte["vida"] = Alimana.vida_max(fuerte)
	Partida.datos["equipo"] = [fuerte]
	Partida.datos["lince_combates"] = 30
	await en("sierra_san_pedro", 7, 3, "derecha")
	M.sin_encuentros = 0
	marca = vistos.size()
	M.mover("derecha")
	for k in 60:
		await cuadros(1)
		if not M.moviendo:
			break
	await pasar_textos()
	await foto("lince_4_en_el_claro")
	res = await combatir()
	await cerrar_todo()
	ok(res == "victoria" and Partida.bandera("vencido_viejo_risco") and Partida.cuantos("pincel_lince") == 1 and str(Partida.datos["cuaderno"].get("lincandela", "")) == "vista", "al ganarle: pincel del lince y «vista» en el Cuaderno (%s)" % res)
	ok(dicho("Al lince no se le tiene: se le deja vivir.", marca) and dicho("Te llevas un recuerdo: pincel del lince.", marca), "y el cierre de la Dra. Blanco, como antes")
	pila0 = P.pila.size()
	Partida.datos["lince_combates"] = 99
	Lince.al_encuentro(M, "claro_conejos")
	senales = 0
	for x in M.mapa["objetos"]:
		if str(x.get("guion", "")) == "lince_senal" and M.objeto_visible(x):
			senales += 1
	ok(P.pila.size() == pila0 and senales == 0, "no vuelve a salir, y las señales de los pasos desaparecen")
	await en("sierra_san_pedro", 1, 10, "derecha")
	marca = vistos.size()
	await hablar("derecha")
	await cerrar_todo()
	ok(dicho("El risco está vacío. El Viejo se fue al monte", marca), "el risco dice que el Viejo se fue al monte")
	M.sin_encuentros = 0
	Datos._noche_forzada = -1
	Datos._hora_forzada = -1
	print("RESULTADO: %s (%d fallos)" % ["BIEN" if fallos == 0 else "MAL", fallos])
	get_tree().quit(1 if fallos > 0 else 0)
