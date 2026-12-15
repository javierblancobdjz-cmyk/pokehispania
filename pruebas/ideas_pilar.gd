extends Node
## Prueba de las ideas de Pilar (D-POKEHISPANIA-IDEAS-PILAR, 15-12, solo beta): el tío Juanillo y «Un salto de leyenda»
## con el catalejo del mirador, el nido de buitre negro (dos fotogramas, no se pisa), la frase corregida de Ulpiano y la
## anilla leída desde la orilla, la fila «Leyendas» del cuaderno de campo con su aviso, Farolona y la vecina de Villarreal.
## Uso: godot --headless --path . -- --prueba=res://pruebas/ideas_pilar.gd --guardado=<copia de la partida de humo>

const PantallaCuaderno = preload("res://codigo/pantalla_cuaderno.gd")
const Leyendas = preload("res://codigo/leyendas.gd")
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

func cosa_de(mapa: String, x: int, y: int, tipo: String) -> Dictionary:
	for o in Datos.mapa(mapa).get("objetos", []):
		if int(o["x"]) == x and int(o["y"]) == y and str(o.get("tipo", "")) == tipo:
			return o
	return {}

func cerrar_todo() -> void:
	for i in 40:
		if P.pila.is_empty() and not M.bloqueado:
			break
		P.pulsar("aceptar")
		await cuadros(3)

func _correr() -> void:
	await cuadros(5)
	P.pulsar("aceptar")  # Continuar
	await cuadros(5)
	M = P.mundo
	Datos._noche_forzada = 0
	M.sin_encuentros = 99999
	var B: Dictionary = Partida.datos["banderas"]
	Partida.leyendas_nuevas.clear()
	for b in ["hecha_salto_leyenda", "visto_guardia_piedra", "cuenta_guardia_piedra", "vencido_vieja_cerezo", "leyenda_avisada_salto_gitano", "leyenda_avisada_vieja_cerezo", "cogido_salto_gitano_22_13", "cuenta_anilla", "hecha_ulpiano"]:
		B.erase(b)
	Partida.poner_bandera("cuaderno")
	Partida.poner_bandera("vencido_ayudante_herminia")
	Partida.poner_bandera("visto_salto")   # la pone el texto de entrada al mapa, que aquí no se anda

	# ---------------- 1. Los datos
	ok(Datos.leyendas.size() == 2 and str(Datos.leyendas[0]["id"]) == "salto_gitano" and str(Datos.leyendas[1]["bandera"]) == "vencido_vieja_cerezo", "hay dos leyendas: el Salto del Gitano y la Vieja del Cerezo")
	var cuentan := true
	for l in Datos.leyendas:
		cuentan = cuentan and str(l["texto"]).begins_with("Cuentan que") and Arte.textura(str(l["dibujo"])) != null
	ok(cuentan, "las dos se cuentan como «Cuentan que» y tienen su dibujo")
	var nido: Dictionary = cosa_de("salto_gitano", 24, 2, "cosa")
	ok(not nido.is_empty() and int(nido.get("fotogramas", 1)) == 2 and Arte.textura("casillas/nido_buitre_negro") != null and Arte.textura("casillas/nido_buitre_negro_b") != null and Arte.textura("casillas/nido_buitre_negro").get_width() == 32, "el nido de buitre negro está en 24,2 con sus dos fotogramas")
	ok(not cosa_de("salto_gitano", 25, 3, "cosa").is_empty() and str(cosa_de("salto_gitano", 25, 3, "cosa").get("sprite", "")) == "casillas/buitre", "el buitre anillado está junto al nido, en 25,3 (lo movió Pilar)")
	var ulp: Dictionary = cosa_de("salto_gitano", 23, 16, "prueba")
	ok("del alcornoque de enfrente" in str(ulp.get("texto", "")) and not ("de la peña" in str(ulp.get("texto", ""))), "Ulpiano ya dice «del alcornoque de enfrente», no «de la peña»")
	var vieja: Dictionary = cosa_de("laberinto_cerezos", 22, 16, "npc")
	ok(str(vieja.get("mote", "")) == "Farolona" and "Muchos años llevaba Farolona sin perder una pluma" in str(vieja.get("texto_gana", "")), "el búho de la Vieja del Cerezo se llama Farolona y la Vieja dice lo suyo al perder")
	ok("obispa de Plasencia" in str(cosa_de("villarreal", 9, 7, "npc").get("texto", "")), "una vecina de Villarreal no se cree al tío Juanillo")

	# Todas las pantallas de texto nuevas caben en tres líneas (la misma medida que pruebas/casas.gd).
	var largos: Array = []
	var n_textos := 0
	for sitio in [["salto_gitano", 10, 10], ["salto_gitano", 31, 15], ["salto_gitano", 22, 13], ["salto_gitano", 24, 2], ["salto_gitano", 25, 3], ["salto_gitano", 23, 16], ["laberinto_cerezos", 22, 16], ["villarreal", 9, 7]]:
		for o in Datos.mapa(sitio[0]).get("objetos", []):
			if int(o["x"]) == sitio[1] and int(o["y"]) == sitio[2]:
				for k in o:
					if str(k).begins_with("texto"):
						for pag in (o[k] if o[k] is Array else [o[k]]):
							n_textos += 1
							if UI.alto_parrafo(str(pag), 864, 30) > 134.0:
								largos.append("%s %d,%d %s: %s" % [sitio[0], sitio[1], sitio[2], k, str(pag).left(40)])
	for m in Misiones.secundarias():
		if str(m["id"]) == "un_salto_de_leyenda":
			for k in ["texto_inicio", "texto_pendiente", "texto_fin"]:
				for pag in (m[k] if m[k] is Array else str(m[k]).split("|")):
					n_textos += 1
					if UI.alto_parrafo(str(pag).strip_edges(), 864, 30) > 134.0:
						largos.append("misión %s: %s" % [k, str(pag).left(40)])
	ok(largos.is_empty() and n_textos >= 20, "las %d pantallas de texto nuevas caben en tres líneas %s" % [n_textos, str(largos)])

	# ---------------- 2. El cuaderno, sin leyendas todavía
	var cua := PantallaCuaderno.new()
	P.abrir(cua)
	await cuadros(2)
	var extra: int = cua._extra()
	ok(cua._hay_leyendas() and cua.sel == extra and extra >= 1, "el cuaderno se abre, como siempre, en la primera alimaña, con la fila «Leyendas» arriba")
	for i in extra:
		P.pulsar("arriba")
		await cuadros(1)
	ok(cua.sel == 0 and cua._en_leyendas() and Leyendas.cuantas() == 0, "subiendo se llega a «Leyendas (0 de 2)»")
	await foto("pilar_1_leyendas_sin_conseguir")
	P.pulsar("derecha")
	await cuadros(1)
	ok(cua.pag_leyenda == 1, "con derecha se pasa a la segunda leyenda, que sale como «???» con su sitio")
	P.cerrar(cua)
	await cuadros(3)

	# ---------------- 3. El nido y el tío Juanillo
	M.cargar_mapa("salto_gitano", 21, 4, "derecha")
	await cuadros(3)
	ok(not M.transitable(24, 2) and not M.transitable(22, 2), "el nido no se pisa: está en la peña, al otro lado")
	await foto("pilar_2_nido")
	M.cargar_mapa("salto_gitano", 10, 9, "abajo")
	await cuadros(3)
	ok(M.objeto_en(10, 10) != null and str(M.objeto_en(10, 10).get("id", "")) == "tio_juanillo" and Misiones.marca(M.objeto_en(10, 10)) != "", "el tío Juanillo está en 10,10 con su aviso de misión")
	await foto("pilar_3_tio_juanillo")
	var marca := vistos.size()
	await hablar("abajo")
	await cerrar_todo()
	ok(dicho("¡Yo crucé el Tajo de un salto", marca) and dicho("Busca un guardia civil con su tricornio", marca) and Misiones.estado("un_salto_de_leyenda") == "activa", "al hablarle cuenta lo suyo y da «Un salto de leyenda»")
	marca = vistos.size()
	await hablar("abajo")
	await cerrar_todo()
	ok(dicho("El catalejo está en el mirador, chiquinino", marca) and Misiones.estado("un_salto_de_leyenda") == "activa", "si vuelves sin mirar, te manda al mirador")

	# ---------------- 4. El catalejo
	M.cargar_mapa("salto_gitano", 31, 14, "abajo")
	await cuadros(3)
	ok(M.objeto_en(31, 15) != null and str(M.objeto_en(31, 15).get("sprite", "")) == "casillas/catalejo" and M.objeto_en(30, 15) != null, "el catalejo está en el mirador, junto al cartel")
	await foto("pilar_4_catalejo")
	marca = vistos.size()
	await hablar("abajo")
	await cerrar_todo()
	ok(dicho("una roca con la forma de un guardia civil con su tricornio", marca) and dicho("Un buitre negro le da de comer a su pollo", marca) and Partida.bandera("visto_guardia_piedra") and M.cuenta("guardia_piedra") == 1, "por el catalejo se ve el guardia de piedra y el nido, y queda apuntado")
	marca = vistos.size()
	await hablar("abajo")
	await cerrar_todo()
	ok(M.objeto_en(31, 15) != null and dicho("una roca con la forma de un guardia civil", marca) and M.cuenta("guardia_piedra") == 1, "el catalejo se queda: se puede volver a mirar y no cuenta dos veces")
	ok(Leyendas.cuantas() == 0 and M.aviso_corto != "Nueva leyenda en el cuaderno", "mirar por el catalejo todavía no da la leyenda")

	# ---------------- 5. Volver con el tío Juanillo: premio, leyenda y aviso
	var perras: int = Partida.cuantos("perras")
	M.cargar_mapa("salto_gitano", 10, 9, "abajo")
	await cuadros(3)
	marca = vistos.size()
	await hablar("abajo")
	await cerrar_todo()
	ok(dicho("más de cien años sin quitarse el tricornio", marca) and dicho("Cuentan que un gitano venía huyendo por la cañada", marca) and dicho("saltaba charcos", marca), "al volver cuenta la leyenda, como «cuentan que»")
	ok(Misiones.estado("un_salto_de_leyenda") == "hecha" and Partida.bandera("hecha_salto_leyenda") and Partida.cuantos("perras") == perras + 10, "misión cumplida: 10 perras y la bandera de la leyenda")
	for i in 30:
		await cuadros(2)
		if M.aviso_corto == "Nueva leyenda en el cuaderno":
			break
	ok(M.aviso_corto == "Nueva leyenda en el cuaderno" and M.aviso_corto_t > 0.0 and Partida.leyendas_nuevas.is_empty(), "sale el aviso «Nueva leyenda en el cuaderno»")
	await foto("pilar_5_aviso_leyenda")
	M.aviso_corto = ""
	await cuadros(30)
	ok(M.aviso_corto == "", "el aviso sale una sola vez")
	marca = vistos.size()
	await hablar("abajo")
	await cerrar_todo()
	ok(dicho("saltaba charcos", marca), "después, el tío Juanillo sigue con su cuento")

	# ---------------- 6. El cuaderno, con la leyenda
	cua = PantallaCuaderno.new()
	P.abrir(cua)
	await cuadros(2)
	for i in cua._extra():
		P.pulsar("arriba")
		await cuadros(1)
	ok(cua._en_leyendas() and cua.pag_leyenda == 0 and Leyendas.cuantas() == 1, "en el cuaderno, «Leyendas (1 de 2)» se abre por El Salto del Gitano")
	await foto("pilar_6_leyenda_salto")
	P.pulsar("derecha")
	await cuadros(1)
	await foto("pilar_7_leyenda_por_conseguir")
	P.pulsar("aceptar")
	await cuadros(1)
	var vuelta: int = cua.pag_leyenda
	P.pulsar("aceptar")
	await cuadros(1)
	ok(vuelta == 0 and cua.pag_leyenda == 1, "con Aceptar también se pasa de leyenda y da la vuelta (en el móvil no hay izquierda ni derecha en el cuaderno)")
	P.cerrar(cua)
	await cuadros(3)

	# ---------------- 7. La anilla de Ulpiano, desde la orilla
	M.cargar_mapa("salto_gitano", 22, 14, "arriba")
	await cuadros(3)
	marca = vistos.size()
	await hablar("arriba")
	await cerrar_todo()
	ok(dicho("en el alcornoque de enfrente: un buitre negro con una anilla", marca) and M.cuenta("anilla") == 1, "la anilla se lee desde la orilla, mirando al alcornoque de enfrente")
	marca = vistos.size()
	await hablar("arriba")
	await cerrar_todo()
	ok(M.objeto_en(22, 13) != null and dicho("Los prismáticos de Ulpiano", marca) and M.cuenta("anilla") == 1, "los prismáticos se quedan en la orilla y no cuentan dos veces")
	await foto("pilar_8_prismaticos_orilla")

	# ---------------- 8. La leyenda de la Vieja del Cerezo, al ganarle
	Partida.poner_bandera("vencido_vieja_cerezo")
	for i in 30:
		await cuadros(2)
		if M.aviso_corto == "Nueva leyenda en el cuaderno":
			break
	ok(M.aviso_corto == "Nueva leyenda en el cuaderno" and Leyendas.cuantas() == 2, "al ganar a Farolona sale la leyenda de la Vieja del Cerezo")
	var copia: Dictionary = Partida.datos.duplicate(true)
	ok(Partida.aplicar(copia) and Leyendas.cuantas() == 2 and Leyendas.sin_avisar() == "", "las leyendas van con la partida y no se vuelve a avisar al cargar")
	M.sin_encuentros = 0
	Datos._noche_forzada = -1
	print("RESULTADO: %s (%d fallos)" % ["BIEN" if fallos == 0 else "MAL", fallos])
	get_tree().quit(1 if fallos > 0 else 0)
