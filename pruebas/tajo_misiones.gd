extends Node
## Prueba de las MISIONES 30 a 38 de «Tajo arriba» (15-12, solo beta; D-POKEHISPANIA-TAJO-ARRIBA-TEXTOS, pieza 1):
## cada una empieza con quien toca, dice lo del guion, se cumple como toca, deja su marca y paga; la lata no se da a
## quien ya ganó a Herminia; y en los mapas ya no se dice ni se paga dos veces.
## Uso: godot --headless --path . -- --prueba=res://pruebas/tajo_misiones.gd --guardado=<copia de la partida de humo>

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


func cosa_de(mapa: String, id: String, k: int = 0) -> Dictionary:
	var n := 0
	for o in Datos.mapa(mapa)["objetos"]:
		if str(o.get("id", "")) == id:
			if n == k:
				return o
			n += 1
	return {}

## Habla con esa persona por la vía de las misiones y pasa los textos.
func habla_con(mapa: String, id: String) -> void:
	Misiones.al_hablar(P, cosa_de(mapa, id))
	await cuadros(2)
	await pasar_textos()
	await cuadros(2)

## Como si se acabara de ganar ese combate o cumplir esa prueba.
func logra_ya(bandera: String) -> void:
	Partida.poner_bandera(bandera)
	Misiones.al_lograr(P)
	await cuadros(2)
	await pasar_textos()
	await cuadros(2)

func _correr() -> void:
	await cuadros(5)
	P.pulsar("aceptar")  # Continuar
	await cuadros(5)
	M = P.mundo
	for pl in ["poleo", "miel", "madrono", "bellota"]:  # las plantas de los premios empiezan en cero
		Partida.datos["objetos"][pl] = 0
	var poleo0 := 0
	var miel0 := 0
	var madr0 := 0
	Datos._noche_forzada = 0
	M.sin_encuentros = 99999
	var ids := ["lata_de_lucio", "los_del_selfi", "la_montanera", "el_puente_que_se_mudo", "canelo_en_el_jaral", "la_guia_herminia", "la_anilla_del_buitre", "herminia_la_buitrera", "correo_herminia"]

	# ---------------- 0. Las fichas: nueve seguidas, en su orden, y dos secundarias
	var lista: Array = Misiones.lista().filter(func(m): return str(m["id"]) != "las_zapatillas_de_jorge")  # sin contar la 0, «Las zapatillas de Jorge» (16-12): los números de misión siguen igual
	var orden: Array = []
	for m in lista.slice(29, 38):
		orden.append(str(m["id"]))
	ok(lista.size() == 38 and orden == ids, "las misiones 30 a 38 y el correo van seguidas y en su orden %s" % str(orden))
	var sec := {}
	for m in Misiones.secundarias():
		sec[str(m["id"])] = m
	ok(sec.has("el_buho_de_aldonza") and sec.has("la_zancanegra_sana"), "el búho de Aldonza y la Zancanegra de la ornitóloga son secundarias")
	Partida.poner_bandera("inicial_elegido")
	ok(not Misiones.disponible(lista[29]) and not Misiones.disponible(lista[31]) and not Misiones.disponible(lista[37 - 1]), "antes de ganar al tío Lucio no se ofrece ninguna de Tajo arriba")

	# ---------------- 1. Mapas: lo que dice y paga la misión ya no está en el mapa
	var iker := cosa_de("riberos_tajo", "selfi_iker")
	var pesc := cosa_de("jaraltajo_1", "pescador_alconetar")
	var herm := cosa_de("salto_gitano", "herminia_buitrera")
	var herm2 := cosa_de("salto_gitano", "herminia_buitrera", 1)
	var fulg := cosa_de("garrovillas", "fulgencio")
	var ulp := cosa_de("salto_gitano", "ulpiano")
	var ald := cosa_de("salto_gitano", "aldonza_buho")
	var sobran: Array = []
	for o in [iker, pesc, herm, herm2]:
		if o.is_empty() or o.has("texto") or o.has("texto_gana") or o.has("perras"):
			sobran.append(str(o.get("id", "?")))
	for o in [fulg, ulp, ald]:
		if o.is_empty() or o.has("premio") or o.has("texto_cumple"):
			sobran.append(str(o.get("id", "?")))
	ok(sobran.is_empty() and herm.has("texto_entre") and str(iker.get("guion", "")) == "combate" and int(pesc.get("nivel", 0)) == 12, "Iker, el pescador, Herminia, Fulgencio, Ulpiano y Aldonza ya no dicen ni pagan dos veces; sus combates y pruebas siguen igual %s" % str(sobran))
	var eus := cosa_de("alcantara", "eusebio_alcantara")
	ok(not eus.is_empty() and str(eus.get("si_bandera", "")) == "vencido_barquero_lucio" and str(eus.get("si_no_bandera", "")) == "hecha_eusebio" and str(eus["texto"][0]).contains("Canelo"), "Eusebio pregunta por Canelo en Alcántara, pasado el puente, hasta que se le devuelve")

	# ---------------- 2. La 30: Lucio, ya vencido, da la lata
	for id in ids + ["el_buho_de_aldonza", "la_zancanegra_sana"]:
		Partida.datos["misiones"].erase(id)
	for b in ["lata_lucio", "nido_a_salvo", "montanera", "canelo_encontrado", "lata_entregada", "anilla_leida", "buho_devuelto", "vencido_selfi_iker", "hecha_fulgencio", "vencido_pescador_alconetar", "hecha_ulpiano", "vencido_herminia_buitrera", "hecha_aldonza_buho", "hecha_correo_herminia", "lata_abierta"]:
		Partida.datos["banderas"].erase(b)
	Partida.datos["objetos"].erase("perrunilla")
	Partida.poner_bandera("vencido_barquero_lucio")
	await en("riberos_tajo", 6, 20, "abajo")
	var marca := vistos.size()
	await habla_con("riberos_tajo", "barquero_lucio")
	ok(Misiones.estado("lata_de_lucio") == "hecha" and Partida.bandera("lata_lucio") and dicho("Tío Lucio: Son doce. Las he contado.", marca) and dicho("Misión cumplida: «La lata de Lucio». Recibes 12 perrunillas.", marca) and Partida.cuantos("perrunilla") == 12, "30: Lucio, ya vencido, da la lata con doce perrunillas para Herminia y queda la marca")
	marca = vistos.size()
	await habla_con("riberos_tajo", "barquero_lucio")
	ok(not dicho("Son doce", marca), "y no la da dos veces")

	# ---------------- 3. La 31: Iker, de frente; al ganarle habla la ornitóloga y paga la misión
	var perras0: int = Partida.cuantos("perras")
	var pris0: int = Partida.cuantos("prismaticos")
	marca = vistos.size()
	await habla_con("riberos_tajo", "selfi_iker")
	ok(Misiones.estado("los_del_selfi") == "activa" and dicho("Iker: Quita, que voy a por la foto del nido.", marca) and dicho("Misión nueva: «Los del selfi».", marca), "31: empieza al topar con Iker, que dice lo suyo")
	marca = vistos.size()
	await logra_ya("vencido_selfi_iker")
	ok(Misiones.estado("los_del_selfi") == "hecha" and Partida.bandera("nido_a_salvo") and dicho("Ornitóloga: La cigüeña negra es tímida", marca) and Partida.cuantos("perras") == perras0 + 150 and Partida.cuantos("prismaticos") == pris0 + 1, "al ganarle, la ornitóloga lo cuenta, queda nido_a_salvo y paga 150 perras y unos prismáticos")
	await cerrar_todo()
	marca = vistos.size()
	await habla_con("riberos_tajo", "ornitologa_riberos")
	ok(Misiones.estado("la_zancanegra_sana") == "activa" and dicho("tráemela un momento", marca), "después la ornitóloga encarga capturar una Zancanegra (secundaria)")

	# ---------------- 4. La 32: Fulgencio y sus cochinos
	perras0 = Partida.cuantos("perras")
	var bell0: int = Partida.cuantos("bellota")
	marca = vistos.size()
	await habla_con("garrovillas", "fulgencio")
	ok(Misiones.estado("la_montanera") == "activa" and dicho("Fulgencio: ¡Mis cochinos!", marca), "32: empieza al topar con Fulgencio")
	marca = vistos.size()
	await logra_ya("hecha_fulgencio")
	ok(Misiones.estado("la_montanera") == "hecha" and Partida.bandera("montanera") and dicho("a eso le decimos la montanera", marca) and dicho("Ha pasao un perro rubio", marca) and Partida.cuantos("perras") == perras0 + 80 and Partida.cuantos("bellota") == bell0 + 3, "al devolverle los tres, cuenta lo de la montanera, avisa del perro y paga 80 perras y 3 bellotas")

	# ---------------- 5. La 33: el pescador del puente
	perras0 = Partida.cuantos("perras")
	marca = vistos.size()
	await habla_con("jaraltajo_1", "pescador_alconetar")
	ok(Misiones.estado("el_puente_que_se_mudo") == "activa" and dicho("Si quieres pasar, gáname.", marca), "33: empieza al topar con el pescador")
	marca = vistos.size()
	await logra_ya("vencido_pescador_alconetar")
	ok(Misiones.estado("el_puente_que_se_mudo") == "hecha" and dicho("lo desmontaron piedra a piedra", marca) and Partida.cuantos("perras") == perras0 + 110 and Partida.cuantos("poleo") == poleo0 + 2, "al ganarle cuenta que el puente se mudó y paga 110 perras y 2 ramos de poleo")

	# ---------------- 6. La 34: la Maruja y Canelo
	perras0 = Partida.cuantos("perras")
	marca = vistos.size()
	await habla_con("jaraltajo_1", "maruja")
	ok(Misiones.estado("canelo_en_el_jaral") == "activa" and dicho("La Maruja: Las abejas saben el camino: ve donde zumben.", marca), "34: la Maruja manda seguir a las abejas")
	marca = vistos.size()
	await habla_con("jaraltajo_1", "maruja")
	ok(Misiones.estado("canelo_en_el_jaral") == "activa" and dicho("ve donde zumben", marca), "si vuelves sin el perro, lo repite")
	marca = vistos.size()
	Misiones.al_pisar(P, "jaraltajo_centro", 7, 8)
	await cuadros(2)
	await pasar_textos()
	ok(Misiones.estado("canelo_en_el_jaral") == "hecha" and Partida.bandera("canelo_encontrado") and dicho("¡Es Canelo!", marca) and Partida.cuantos("perras") == perras0 + 100, "se cumple sola al llegar al claro del centro, y paga 100 perras")

	# ---------------- 7. La 35: Herminia recibe la lata
	var caldo0: int = Partida.cuantos("caldo")
	marca = vistos.size()
	await habla_con("villarreal", "herminia_villarreal")
	ok(Misiones.estado("la_guia_herminia") == "hecha" and Partida.bandera("lata_entregada") and dicho("Herminia: ¡Doce! O eres de fiar o no te gustan las perrunillas.", marca) and dicho("el rey Carlos III", marca) and Partida.cuantos("miel") == miel0 + 1 and Partida.cuantos("perrunilla") == 0, "35: Herminia cuenta las doce perrunillas, da miel de la Maruja, se queda la lata, habla de Carlos III y cita en el mirador")

	# ---------------- 8. La 37 y la del búho
	perras0 = Partida.cuantos("perras")
	marca = vistos.size()
	await habla_con("salto_gitano", "ulpiano")
	await logra_ya("hecha_ulpiano")
	ok(Misiones.estado("la_anilla_del_buitre") == "hecha" and Partida.bandera("anilla_leida") and dicho("Ulpiano: ¡Hombre, el de los Llanos!", marca) and dicho("Cada anilla es una carta", marca) and Partida.cuantos("perras") == perras0 + 100, "37: Ulpiano pide la anilla y, leída, cuenta de dónde es el buitre y paga")
	caldo0 = Partida.cuantos("caldo")
	marca = vistos.size()
	await habla_con("salto_gitano", "aldonza_buho")
	ok(Misiones.estado("el_buho_de_aldonza") == "activa" and dicho("busca dos ojos naranjas", marca), "el búho de Aldonza empieza al hablarle en el castillo")
	await logra_ya("hecha_aldonza_buho")
	ok(Misiones.estado("el_buho_de_aldonza") == "hecha" and Partida.cuantos("caldo") == caldo0 + 2, "y al devolvérselo paga 2 caldos")

	# ---------------- 9. La 38 y, detrás, el correo
	perras0 = Partida.cuantos("perras")
	marca = vistos.size()
	await habla_con("salto_gitano", "herminia_buitrera")
	ok(Misiones.estado("herminia_la_buitrera") == "activa" and dicho("Yo no soy tan blanda.", marca), "38: Herminia dice lo suyo antes del combate")
	marca = vistos.size()
	await logra_ya("vencido_herminia_buitrera")
	Misiones._ofrecer(P, "herminia_buitrera")
	await cuadros(2)
	await pasar_textos()
	ok(Misiones.estado("herminia_la_buitrera") == "hecha" and dicho("Ganas como mi hermano rema: sin parar.", marca) and Partida.cuantos("perras") == perras0 + 300 and Partida.cuantos("madrono") == madr0 + 1 and Misiones.estado("correo_herminia") == "activa", "al ganarle paga 300 perras, da un madroño y la carta para Lucio")
	var hechas := 0
	for id in ids.slice(0, 8):
		if Misiones.estado(id) == "hecha":
			hechas += 1
	ok(hechas == 8, "las ocho de Tajo arriba quedan cumplidas (%d)" % hechas)

	# ---------------- 10. A quien ya ganó a Herminia no se le da la lata
	Partida.datos["misiones"].erase("lata_de_lucio")
	Partida.datos["misiones"].erase("la_guia_herminia")
	Partida.datos["banderas"].erase("lata_lucio")
	ok(not Misiones.disponible(lista[29]) and not Misiones.disponible(lista[34]), "con Herminia ya vencida, ni Lucio da la lata ni Herminia la espera (partidas que ya pasaron)")
	M.sin_encuentros = 0
	Datos._noche_forzada = -1
	print("RESULTADO: %s (%d fallos)" % ["BIEN" if fallos == 0 else "MAL", fallos])
	get_tree().quit(1 if fallos > 0 else 0)
