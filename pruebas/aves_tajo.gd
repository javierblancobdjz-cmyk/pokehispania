extends Node
## Prueba de las CUATRO AVES de Tajo arriba (15-12, solo beta; D-POKEHISPANIA-TAJO-ARRIBA-TEXTOS, pieza 4): Calvorote,
## Abantillo, Capuchón y Hombrera tienen ficha, dibujo, dato con fuente y ataques que existen; salen en el Salto del
## Gitano (el Abantillo solo en verano); la Hombrera, una sola, al amanecer en el castillo, y se puede capturar; y
## Herminia y su ayudante las llevan.
## Uso: godot --headless --path . -- --prueba=res://pruebas/aves_tajo.gd --guardado=<copia de la partida de humo>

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


const AVES := ["calvorote", "abantillo", "capuchon", "hombrera"]

func cosa_de(mapa: String, id: String, k: int = 0) -> Dictionary:
	var n := 0
	for o in Datos.mapa(mapa)["objetos"]:
		if str(o.get("id", "")) == id:
			if n == k:
				return o
			n += 1
	return {}

func salen(veces: int) -> Dictionary:
	var r := {}
	for i in veces:
		var a: Dictionary = P.sortear_encuentro("salto_gitano")
		if not a.is_empty():
			r[str(a["especie"])] = int(r.get(str(a["especie"]), 0)) + 1
	return r

func _correr() -> void:
	await cuadros(5)
	P.pulsar("aceptar")  # Continuar
	await cuadros(5)
	M = P.mundo
	Datos._noche_forzada = 0
	M.sin_encuentros = 99999

	# ---------------- 1. Fichas, dibujos, datos y ataques
	var mal: Array = []
	for id in AVES:
		var a: Dictionary = Datos.alimanas.get(id, {})
		if a.is_empty() or str(a.get("tipo", "")) != "aire" or str(a.get("dato", "")).length() < 30 or str(a.get("fuente", "")).begins_with("Sin contrastar") or str(a.get("nombre_latin", "")) == "":
			mal.append(id + ":ficha")
			continue
		if Arte.textura("alimanas/" + id) == null:
			mal.append(id + ":dibujo")
		var ind: Dictionary = Alimana.crear(id, 16)
		if (ind.get("ataques", []) as Array).size() < 3:
			mal.append(id + ":ataques")
		for at in ind.get("ataques", []):
			if not Datos.ataques.has(str(at)):
				mal.append(id + ":" + str(at))
	ok(mal.is_empty(), "las cuatro tienen ficha de tipo aire, dato con fuente, dibujo y ataques que existen %s" % str(mal))
	ok(str(Datos.alimanas["capuchon"]["rareza"]) == "muy_rara" and str(Datos.alimanas["hombrera"]["rareza"]) == "muy_rara" and str(Datos.alimanas["abantillo"]["dato"]).contains("África") and str(Datos.alimanas["capuchon"]["dato"]).contains("árboles"), "Capuchón y Hombrera son muy raras; el dato del Abantillo habla de África y el del Capuchón, de los árboles")
	ok(Datos.orden_alimanas.size() == 65, "con ellas, las diez del 15-12 y las nueve formas de la revisión biológica y el Ruedón son 65 alimañas fichadas (%d)" % Datos.orden_alimanas.size())

	# ---------------- 2. En la hierba del Salto del Gitano: el Abantillo, solo en verano
	Datos._mes_forzado = 12
	var inv: Dictionary = salen(600)
	ok(inv.has("calvorote") and inv.has("capuchon") and not inv.has("abantillo") and not inv.has("hombrera") and int(inv["calvorote"]) > int(inv["capuchon"]), "en diciembre salen Calvorotes y algún Capuchón, y ningún Abantillo %s" % str(inv))
	Datos._mes_forzado = 7
	var ver: Dictionary = salen(600)
	ok(ver.has("abantillo") and ver.has("calvorote") and not ver.has("hombrera"), "en julio sale también el Abantillo %s" % str(ver))
	ok(Datos.es_verano() and not Datos.encuentro_ahora({"solo_noche": true}), "«solo_verano» y «solo_noche» se miran en el mismo sitio")
	Datos._mes_forzado = -1

	# ---------------- 3. La Hombrera: una sola, al amanecer, en la almena del castillo
	Partida.datos["banderas"].erase("vencido_hombrera_castillo")
	var hom := cosa_de("salto_gitano", "hombrera_castillo")
	ok(not hom.is_empty() and str(hom.get("especie", "")) == "hombrera" and str(hom.get("captura", "")) == "si" and int(hom["x"]) == 9 and int(hom["y"]) == 24, "la Hombrera está en la almena del castillo y se puede capturar")
	Datos._hora_forzada = 12
	await en("salto_gitano", 8, 24, "derecha")
	var o = M.objeto_en(9, 24)
	ok(o != null and str(o.get("tipo", "")) == "invisible" and not M.objeto_visible(hom), "a mediodía la almena está vacía: solo se mira")
	var marca := vistos.size()
	await hablar("derecha")
	await pasar_textos()
	ok(dicho("Dicen que al amanecer se posa aquí un águila imperial.", marca) and el_combate() == null, "y al mirarla dice cuándo viene")
	await cerrar_todo()
	Datos._hora_forzada = 7
	await en("salto_gitano", 8, 24, "derecha")
	o = M.objeto_en(9, 24)
	ok(o != null and str(o.get("id", "")) == "hombrera_castillo" and Datos.es_amanecer(), "a las siete de la mañana está posada")
	var rival: Dictionary = M.rival_de(hom)
	ok(str(rival.get("especie", "")) == "hombrera" and int(rival.get("nivel", 0)) == 16, "es una Hombrera de nivel 16")
	Partida.poner_bandera("vencido_hombrera_castillo")
	ok(M.objeto_en(9, 24) == null, "capturada, la almena queda vacía para siempre")
	Partida.datos["banderas"].erase("vencido_hombrera_castillo")
	Datos._hora_forzada = -1

	# ---------------- 4. Herminia y su ayudante las llevan
	var ay := cosa_de("salto_gitano", "ayudante_herminia")
	var he := cosa_de("salto_gitano", "herminia_buitrera")
	var he2 := cosa_de("salto_gitano", "herminia_buitrera", 1)
	var eq_ay: Array = [str(M.rival_de(ay)["especie"])]
	for r in M._reserva_de(ay):
		eq_ay.append(str(r["especie"]))
	var eq_he: Array = [str(M.rival_de(he)["especie"])]
	for r in M._reserva_de(he):
		eq_he.append(str(r["especie"]))
	ok(eq_ay == ["calvorote", "abantillo"], "el ayudante lleva Calvorote y Abantillo %s" % str(eq_ay))
	ok(eq_he == ["calvorote", "abantillo", "capuchon", "zancanegra"] and str(he2.get("equipo", "")) == str(he.get("equipo", "")), "Herminia lleva Calvorote, Abantillo, Capuchón y Zancanegra %s" % str(eq_he))
	M.sin_encuentros = 0
	Datos._noche_forzada = -1
	print("RESULTADO: %s (%d fallos)" % ["BIEN" if fallos == 0 else "MAL", fallos])
	get_tree().quit(1 if fallos > 0 else 0)
