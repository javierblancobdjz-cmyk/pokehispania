extends Node
## Prueba de la tanda 1: hierba que se mueve, revanchas y sonido. Es la del constructor, no la verificación independiente.
## Uso: godot --headless --path . -- --prueba=res://pruebas/tanda1.gd --guardado=<copia de la partida que deja humo.gd> --semilla=7
## Hace trampas a propósito y las dice: pone banderas de «vencido», suma pasos y sube de nivel al equipo.
## Lo temporal va a pruebas/_tmp/ y se borra al acabar.

const MenuPausa = preload("res://codigo/menu.gd")  ## el menú de pausa: lleva «opciones» y «sel» como un diálogo
const Dialogo = preload("res://codigo/dialogo.gd")
const Combate = preload("res://codigo/combate.gd")
const Alimana = preload("res://codigo/alimana.gd")

var P
var M
var fallos := 0

func _ready() -> void:
	P = get_parent()
	M = P.mundo
	_correr.call_deferred()

func cuadros(n: int = 2) -> void:
	for i in n:
		await get_tree().process_frame

func ok(cond: bool, que: String) -> void:
	print(("OK     " if cond else "FALLO  ") + que)
	if not cond:
		fallos += 1

func arriba() -> Variant:
	return P.pila.back() if not P.pila.is_empty() else null

func pulsar(a: String) -> void:
	P.pulsar(a)
	await cuadros()

func hay_lista() -> bool:
	var t = arriba()
	return (t is Dialogo or t is MenuPausa) and not t.opciones.is_empty() and t._ultima()

## Pasa textos hasta que no quede nada abierto o haya una lista de opciones.
func pasar_textos() -> void:
	for i in 400:
		await cuadros(1)
		var t = arriba()
		if t == null or not ((t is Dialogo or t is MenuPausa)) or hay_lista():
			return
		await pulsar("aceptar")

func elige(texto: String) -> bool:
	await pasar_textos()
	var t = arriba()
	if not hay_lista():
		return false
	for k in t.opciones.size():
		if str(t.opciones[k]).begins_with(texto):
			t.sel = k
			await pulsar("aceptar")
			return true
	return false

func combate_abierto() -> Variant:
	for n in P.pila:
		if n is Combate:
			return n
	return null

## Lleva el combate abierto hasta el final: lucha con el primer ataque o, si se pide, lanza redes.
func combatir(con_red: bool = false) -> String:
	var c = combate_abierto()
	if c == null:
		return ""
	var res := [""]
	c.terminado.connect(func(r): res[0] = r)
	for i in 4000:
		if res[0] != "":
			break
		if hay_lista():
			var t = arriba()
			if str(t.opciones[0]) == "Luchar":
				if con_red:
					Partida.sumar("red", 1)
					c.rival["vida"] = 1  # trampa: casi sin vida, para que la red entre pronto
					await elige("Lanzar red")
				else:
					await elige("Luchar")
			else:
				t.sel = 0
				await pulsar("aceptar")
		else:
			await pulsar("aceptar")
	await pasar_textos()
	await cuadros(3)
	return res[0]

## Una casilla que se pisa junto a (x, y), y hacia dónde hay que mirar desde ella: [Vector2i, dir] o [].
func junto_a(x: int, y: int) -> Array:
	for d in M.VEC:
		var c: Vector2i = Vector2i(x, y) - M.VEC[d]
		if M.transitable(c.x, c.y) and not M.casilla(c.x, c.y).get("encuentro", false):
			return [c, d]
	return []

func cosa(id: String) -> Dictionary:
	for o in M.mapa.get("objetos", []):
		if str(o.get("id", "")) == id:
			return o
	return {}

func _correr() -> void:
	await cuadros(5)
	P.pulsar("aceptar")  # Continuar
	await cuadros(5)
	ok(M.visible and not Partida.datos["equipo"].is_empty(), "partida cargada con equipo (mapa %s)" % M.mapa_id)
	Datos._noche_forzada = 0  # de día, para toda la prueba salvo donde se diga
	for ind in Partida.datos["equipo"]:
		ind["nivel"] = 40  # trampa: equipo fuerte, para no depender de la suerte
		Alimana.curar(ind)
	await _sonido()
	await _hierba()
	await _revanchas()
	DirAccess.remove_absolute(ProjectSettings.globalize_path("res://pruebas/_tmp/tanda1_ajustes.json"))
	print("RESULTADO: %s (%d fallos)" % ["BIEN" if fallos == 0 else "MAL", fallos])
	get_tree().quit(0 if fallos == 0 else 1)

# ---------------------------------------------------------------- sonido

func _sonido() -> void:
	print("--- SONIDO")
	var pedidos := ["menu", "golpe", "captura", "nivel", "salto", "alerta", "clic"]
	var faltan: Array = []
	var largos: Array = []
	for e in pedidos + ["hierba", "revancha", "perras"]:
		var w: AudioStreamWAV = Sonido.onda_efecto(e)
		if w == null or w.data.size() < 200 or w.data.size() > Sonido.FREC * 0.8:
			faltan.append(e)
		else:
			largos.append("%s %.2f s" % [e, float(w.data.size()) / Sonido.FREC])
	ok(faltan.is_empty(), "están los efectos pedidos (paso de menú, golpe, captura, subir nivel, salto, «!» y clic) y los propios, todos cortos: %s %s" % [", ".join(largos), str(faltan)])
	ok(Sonido.onda_efecto("no_existe") == null, "un efecto que no existe no da error ni suena")
	Sonido.efecto("no_existe")
	var mal: Array = []
	var datos_m: Array = []
	var t0 := Time.get_ticks_msec()
	for m in Sonido.nombres_musicas():
		var voces: Array = Sonido.partituras.get("musicas", {}).get(m, {}).get("voces", [])
		var negras: Array = []
		for v in voces:
			negras.append(Sonido.negras_de(v))
		var ondas: Array = Sonido.pista(m)
		var n: int = ondas[0].data.size() if not ondas.is_empty() else 0
		var bien: bool = ondas.size() == 3 and n > Sonido.FREC * 8 and n < Sonido.FREC * 30
		for w in ondas:
			var ruido := 0
			for i in range(0, w.data.size(), 97):
				if w.data[i] != 0:
					ruido += 1
			if w.data.size() != n or w.loop_mode != AudioStreamWAV.LOOP_FORWARD or w.loop_end != n or ruido < 50:
				bien = false
		for x in negras:
			if not is_equal_approx(x, negras[0]):
				bien = false
		if not bien:
			mal.append(m)
		datos_m.append("%s %.1f s" % [m, float(n) / Sonido.FREC])
	var ms := Time.get_ticks_msec() - t0
	ok(mal.is_empty() and datos_m.size() == 18, "las 18 músicas (ciudad, campo, sierra, los dos combates y las 13 de comarca) se montan con tres voces igual de largas y en bucle: %s %s" % [", ".join(datos_m), str(mal)])
	ok(ms < 10000, "montar las 18 músicas cuesta %d ms en total (en el juego se monta cada una al entrar en su zona)" % ms)
	# cada mapa tiene su música
	var d := DirAccess.open("res://datos/mapas")
	var sin_zona: Array = []
	var cuantos := 0
	for f in d.get_files():
		if f.ends_with(".json"):
			cuantos += 1
			if not Sonido.partituras.get("musicas", {}).has(Sonido.zona_de(f.get_basename())) or Sonido.zona_de(f.get_basename()).begins_with("combate"):
				sin_zona.append(f)
	ok(sin_zona.is_empty() and Sonido.zona_de("badajoz") == "badajoz" and Sonido.zona_de("vegas") == "vegas" and Sonido.zona_de("cueva_san_pedro") == "sierra" and Sonido.zona_de("sierra_san_pedro") == "sierra_san_pedro" and Sonido.zona_de("casa") == "ciudad" and Sonido.zona_de("alimana_inglesa_2") == "ciudad" and Sonido.zona_de("siberia") == "campo", "los %d mapas tienen su música (Badajoz y las Vegas, la suya; casas y tiendas, ciudad; la Siberia, campo; la cueva, sierra)" % cuantos)
	# un grito por alimaña, todos distintos
	var recetas := {}
	var sin_grito: Array = []
	for id in Datos.orden_alimanas:
		recetas[str(Sonido.receta_grito(id))] = true
		var w: AudioStreamWAV = Sonido.onda_grito(id)
		if w == null or w.data.size() < 1000 or w.data.size() > Sonido.FREC * 0.6:
			sin_grito.append(id)
	ok(sin_grito.is_empty() and recetas.size() == Datos.orden_alimanas.size(), "cada una de las %d alimañas tiene su sonido corto y no hay dos iguales (%d distintos)" % [Datos.orden_alimanas.size(), recetas.size()])
	# el director: la música sigue al mapa
	M.cargar_mapa("vegas", int(Partida.datos["x"]), int(Partida.datos["y"]), "abajo")
	await cuadros(3)
	ok(Sonido.pedida == "vegas" and Sonido.sonando == "vegas", "en las Vegas toca la música de las Vegas (%s)" % Sonido.pedida)
	Sonido.musica("sierra")
	await cuadros(2)
	var fijada: String = Sonido.pedida
	Sonido.musica("")
	await cuadros(2)
	ok(fijada == "sierra" and Sonido.pedida == "vegas", "Sonido.musica(\"sierra\") la fija y Sonido.musica(\"\") devuelve el mando al mapa")
	# sin ventana
	if DisplayServer.get_name() == "headless":
		ok(Sonido.sin_aparato and Sonido.get_child_count() == 0, "sin ventana no se crea ningún reproductor")
		t0 = Time.get_ticks_usec()
		for i in 20000:
			Sonido.efecto("golpe")
		var us := Time.get_ticks_usec() - t0
		ok(us < 200000, "sin ventana, 20.000 efectos pedidos cuestan %.1f ms (no frenan las pruebas)" % (us / 1000.0))
		Sonido.cuenta["golpe"] = 0
	else:
		ok(Sonido.get_child_count() == 7, "con ventana hay tres voces de música y cuatro reproductores de efectos")
	# navegador: nada hasta el primer toque
	Sonido.exige_toque = true
	Sonido.tocado = false
	await cuadros(2)
	var antes_toque: bool = not Sonido.puede_sonar() and Sonido.sonando == ""
	var ev := InputEventKey.new()
	ev.keycode = KEY_F12
	ev.pressed = true
	Input.parse_input_event(ev)
	await cuadros(3)
	ok(antes_toque and Sonido.puede_sonar() and Sonido.sonando == "vegas", "como en el navegador: nada suena hasta la primera tecla o toque, y después sí")
	Sonido.exige_toque = false
	# la opción del menú
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://pruebas/_tmp"))  # la carpeta de temporales puede no existir
	Sonido.ruta_ajustes = "res://pruebas/_tmp/tanda1_ajustes.json"
	await pulsar("menu")
	var t = arriba()
	ok((t is Dialogo or t is MenuPausa) and t.opciones.has("Sonido: sí") and t.opciones.find("Sonido: sí") == t.opciones.find("Aviso de misión: sí") + 1, "el menú tiene «Sonido: sí» debajo de «Aviso de misión»: %s" % (str(t.opciones) if (t is Dialogo or t is MenuPausa) else ""))
	var pasos_menu := int(Sonido.cuenta.get("menu", 0))
	await pulsar("abajo")
	ok(int(Sonido.cuenta.get("menu", 0)) == pasos_menu + 1, "moverse por el menú pide el efecto de paso de menú")
	await elige("Sonido: sí")
	await cuadros(3)
	t = arriba()
	ok(not Sonido.activo and (t is Dialogo or t is MenuPausa) and t.opciones.has("Sonido: no") and not Sonido.puede_sonar() and Sonido.sonando == "", "al tocarla queda «Sonido: no», y ya no suena ni música ni efectos")
	ok(FileAccess.file_exists(Sonido.ruta_ajustes), "la opción se guarda en el aparato (fichero de ajustes)")
	Sonido.activo = true
	Sonido.leer_ajustes()
	ok(not Sonido.activo, "al volver a abrir el juego se lee del aparato: sigue en «no»")
	await elige("Sonido: no")
	await cuadros(3)
	ok(Sonido.activo and Sonido.sonando == "vegas", "se vuelve a poner en «sí» y vuelve la música")
	await pulsar("cancelar")
	Sonido.ruta_ajustes = ""

# ---------------------------------------------------------------- hierba que se mueve

func _hierba() -> void:
	print("--- HIERBA QUE SE MUEVE")
	var H = HierbaViva
	ok(H.rng.seed == hash("hierba:" + str(Partida.args.get("semilla", ""))) or not Partida.args.has("semilla"), "el azar de la hierba sale de --semilla")
	var faltan: Array = []
	for l in Datos.casillas:
		if Datos.casillas[l] is Dictionary and Datos.casillas[l].get("encuentro", false):
			for k in [1, 2]:
				if Arte.textura("%s_mueve%d" % [str(Datos.casillas[l]["sprite"]), k]) == null:
					faltan.append("%s_mueve%d" % [str(Datos.casillas[l]["sprite"]), k])
	ok(faltan.is_empty(), "cada hierba alta tiene sus dos dibujos de movimiento (tres con el quieto) %s" % str(faltan))
	var fuera := true
	for i in 300:
		var e: float = H._nueva_espera()
		if e < 20.0 or e > 40.0:
			fuera = false
	ok(fuera, "la espera entre mata y mata sale siempre entre 20 y 40 segundos (300 tiradas)")
	# una casilla de carrizo de las Vegas con sitio al lado
	M.cargar_mapa("vegas", int(Partida.datos["x"]), int(Partida.datos["y"]), "abajo")
	var mata := Vector2i(-1, -1)
	var pie: Array = []
	for y in M.alto:
		for x in M.ancho:
			if mata.x < 0 and H.zona_en(M, x, y) != "" and M.objeto_en(x, y) == null and not junto_a(x, y).is_empty():
				mata = Vector2i(x, y)
				pie = junto_a(x, y)
	ok(mata.x >= 0, "en las Vegas hay carrizos con zona de encuentros (%s)" % H.zona_en(M, mata.x, mata.y))
	var zona: String = H.zona_en(M, mata.x, mata.y)
	M.cargar_mapa("vegas", pie[0].x, pie[0].y, pie[1])
	M.sin_encuentros = 0
	await cuadros(2)
	# el reloj
	ok(not H.activa, "en las pruebas el reloj de la hierba está parado (las demás pruebas no cambian)")
	H.espera = 0.01
	await cuadros(5)
	ok(not H.agitandose(M), "con el reloj parado no se agita nada")
	H.activa = true
	H.espera = 0.01
	await cuadros(5)
	var c: Vector2i = H.mata
	ok(H.agitandose(M) and H.zona_en(M, c.x, c.y) != "" and c != Vector2i(M.jx, M.jy) and absi(c.x - M.jx) <= 10 and absi(c.y - M.jy) <= 8, "con el reloj en marcha, al cumplirse la espera se agita una mata de hierba alta a la vista (%d,%d; jugador en %d,%d)" % [c.x, c.y, M.jx, M.jy])
	ok(H.mata_t > 6.0 and H.mata_t <= 7.0 and int(Sonido.cuenta.get("hierba", 0)) >= 1, "se agita 7 segundos y suena su roce")
	var vistos := {}
	for i in 40:
		vistos[H.dibujo()] = true
		await get_tree().create_timer(0.03).timeout
	ok(vistos.size() == 3, "la animación pasa por sus tres dibujos (%s)" % str(vistos.keys()))
	H.activa = false
	H.avanzar(M, 8.0)
	ok(not H.agitandose(M) and H.espera >= 20.0 and H.espera <= 40.0, "pasados sus segundos se queda quieta y la siguiente tarda entre 20 y 40 s (%.1f)" % H.espera)
	# sin encuentros: casilla que no es hierba, mapa sin hierba, amuleto del creador
	ok(not H.agitar(M, Vector2i(M.jx, M.jy)), "una casilla que no es hierba alta no se agita")
	M.cargar_mapa("merida", 1, 1, "abajo")
	ok(H.matas_a_la_vista(M).is_empty(), "en un mapa sin encuentros (Mérida) no hay matas que agitar")
	M.cargar_mapa("vegas", pie[0].x, pie[0].y, pie[1])
	await cuadros(2)
	Nube.creador = true
	Partida.datos["amuleto"] = true
	H.espera = 0.0
	H.avanzar(M, 0.1)
	var con_amuleto: bool = not H.agitandose(M)
	H.agitar(M, mata)
	await M.paso(pie[1])
	ok(con_amuleto and combate_abierto() == null and arriba() == null, "con el amuleto del creador ni se agita ni salta nada al pisar")
	Nube.creador = false
	Partida.datos.erase("amuleto")
	M.cargar_mapa("vegas", pie[0].x, pie[0].y, pie[1])
	await cuadros(2)
	# pisar la mata: encuentro seguro, cinco veces seguidas
	var seguros := 0
	var especies: Array = []
	var de_zona: Array = []
	for e in Datos.encuentros[zona]:
		de_zona.append(str(e["id"]))
	var musica_combate := ""
	for vuelta in 5:
		M.cargar_mapa("vegas", pie[0].x, pie[0].y, pie[1])
		M.sin_encuentros = 3  # ni el descanso entre encuentros normales lo impide
		H.agitar(M, mata)
		var azar_antes: int = Partida.rng.state
		M.paso(pie[1])
		await cuadros(2)
		var azar_igual: bool = Partida.rng.state == azar_antes
		await pasar_textos()
		var cb = combate_abierto()
		if cb != null and cb.salvaje and de_zona.has(str(cb.rival["especie"])) and azar_igual:
			seguros += 1
			especies.append(str(cb.rival["especie"]))
		await cuadros(3)
		musica_combate = Sonido.pedida
		var captura: bool = vuelta == 0
		var antes_cuaderno := str(Partida.datos["cuaderno"].get(str(cb.rival["especie"]), "")) if cb != null else ""
		var esp := str(cb.rival["especie"]) if cb != null else ""
		var res: String = await combatir(captura)
		if captura:
			ok(res == "captura" and Partida.datos["cuaderno"].get(esp, "") == "capturada", "la alimaña de la mata se captura como cualquier otra y queda en el Cuaderno (%s: %s → capturada)" % [esp, antes_cuaderno if antes_cuaderno != "" else "sin ver"])
		Partida.curar_equipo()
		ok(not H.agitandose(M), "tras el encuentro la mata deja de moverse") if vuelta == 0 else null
	ok(seguros == 5, "pisar la mata mientras se mueve da encuentro seguro, de la zona y sin gastar el azar de la partida: 5 de 5 (%s)" % ", ".join(especies))
	ok(musica_combate == "combate_salvaje", "en ese combate toca la música de combate salvaje")
	await cuadros(3)
	ok(Sonido.pedida == "vegas", "y al acabar vuelve la de las Vegas")
	ok(int(Sonido.cuenta.get("grito", 0)) >= 5 and int(Sonido.cuenta.get("golpe", 0)) >= 1 and int(Sonido.cuenta.get("captura", 0)) >= 1, "en los combates se piden el sonido de la alimaña al aparecer (%d), el golpe (%d) y la captura (%d)" % [int(Sonido.cuenta.get("grito", 0)), int(Sonido.cuenta.get("golpe", 0)), int(Sonido.cuenta.get("captura", 0))])
	# la mata que no se pisa a tiempo no da nada seguro
	M.cargar_mapa("vegas", pie[0].x, pie[0].y, pie[1])
	H.agitar(M, mata)
	H.avanzar(M, 7.5)
	ok(not H.agitandose(M), "si no se llega a tiempo, la mata se para y pisarla es pisar hierba normal")
	# reparto: muchas tiradas por zona, de día y de noche
	var azar0: int = Partida.rng.state
	var lineas: Array = []
	var nocturna_de_dia := 0
	var prefiere := true
	var zonas_con_raras := 0
	for z in Datos.encuentros:
		if not Datos.encuentros[z] is Array:
			continue
		var normal_total := 0.0
		var normal_raras := 0.0
		var de_noche := {}
		for e in Datos.encuentros[z]:
			var id := str(e.get("id", ""))
			if not Datos.alimanas.has(id):
				continue
			if e.get("solo_noche", false):
				de_noche[id] = true
				continue
			normal_total += float(e.get("peso", 1))
			if str(Datos.alimanas[id]["rareza"]) in ["rara", "muy_rara"]:
				normal_raras += float(e.get("peso", 1))
		if normal_total <= 0.0:
			continue
		var raras := 0
		var n := 4000
		for i in n:
			var r: Dictionary = H.sortear(z)
			if r.is_empty():
				continue
			if de_noche.has(r["especie"]):
				nocturna_de_dia += 1
			if str(Datos.alimanas[r["especie"]]["rareza"]) in ["rara", "muy_rara"]:
				raras += 1
		var parte_normal := normal_raras / normal_total
		var parte_mata := float(raras) / n
		if parte_normal > 0.0 and parte_normal < 1.0:
			zonas_con_raras += 1
			# Vez y media más que en la hierba normal; donde las raras ya son mayoría y eso no cabe (los Llanos, 67 %),
			# que al menos recorra el 60 % de lo que le falta hasta el 100 %.
			if parte_mata < minf(parte_normal * 1.5, parte_normal + (1.0 - parte_normal) * 0.6):
				prefiere = false
			lineas.append("%s: raras %.0f %% normal → %.0f %% en la mata" % [z, parte_normal * 100.0, parte_mata * 100.0])
	print("REPARTO (4.000 tiradas por zona, de día)\n  " + "\n  ".join(lineas))
	ok(prefiere and zonas_con_raras >= 3, "en las %d zonas que mezclan comunes y raras, la mata saca raras bastante más a menudo que la hierba normal" % zonas_con_raras)
	ok(nocturna_de_dia == 0, "de día, la mata nunca saca una alimaña de solo de noche (0 veces en todas las tiradas)")
	Datos._noche_forzada = 1
	var nocturnas := 0
	for i in 2000:
		var r: Dictionary = H.sortear("badajoz_rio")
		for e in Datos.encuentros["badajoz_rio"]:
			if e.get("solo_noche", false) and str(e["id"]) == str(r.get("especie", "")):
				nocturnas += 1
	Datos._noche_forzada = 0
	ok(nocturnas > 0, "de noche sí puede salir la de solo de noche (%d de 2.000 en badajoz_rio)" % nocturnas)
	ok(Partida.rng.state == azar0, "todas esas tiradas no han gastado el azar de la partida (el reparto normal de encuentros no cambia)")
	# reproducible
	var series: Array = []
	for vuelta in 2:
		H.rng.seed = hash("hierba:7")
		var s: Array = []
		for i in 30:
			var r: Dictionary = H.sortear(zona)
			s.append("%s%d" % [r["especie"], r["nivel"]])
		series.append(",".join(s))
	ok(series[0] == series[1], "con la misma semilla, el sorteo sale igual")
	# el reparto normal sigue como estaba: mismo sorteo que antes con la misma semilla
	var estado: int = Partida.rng.state
	var a: Dictionary = P.sortear_encuentro(zona)
	Partida.rng.state = estado
	H.sortear(zona)
	var b: Dictionary = P.sortear_encuentro(zona)
	ok(a["especie"] == b["especie"] and a["nivel"] == b["nivel"], "un sorteo de mata en medio no cambia el encuentro normal siguiente")

# ---------------------------------------------------------------- revanchas

func _revanchas() -> void:
	print("--- REVANCHAS")
	var R = Revanchas
	# quién puede y quién no
	var pueden: Array = []
	var d := DirAccess.open("res://datos/mapas")
	for f in d.get_files():
		if f.ends_with(".json"):
			for o in Datos.mapa(f.get_basename()).get("objetos", []):
				if R.candidata(o):
					pueden.append(str(o["id"]))
	pueden.sort()
	var jefes := ["cetrera_aldonza", "revancha_aldonza", "barrigon", "barrigon_parque", "matriarca_parque", "cabecilla_furtivos", "barquero_lucio", "venado_viejo", "vaquero_cipriano", "nino_tirachinas", "campeon_del_barrio"]
	var colado: Array = []
	for j in jefes:
		if pueden.has(j):
			colado.append(j)
	ok(colado.is_empty() and pueden.size() >= 5, "dan revancha %d entrenadores (%s) y ningún jefe ni rival de misión %s" % [pueden.size(), ", ".join(pueden), str(colado)])
	# el guarda del coto de la Siberia
	M.cargar_mapa("siberia", 1, 1, "abajo")
	var g: Dictionary = cosa("guarda_coto")
	var pie: Array = junto_a(int(g["x"]), int(g["y"]))
	M.cargar_mapa("siberia", pie[0].x, pie[0].y, pie[1])
	await cuadros(2)
	Partida.poner_bandera("vencido_guarda_coto")  # trampa: se da por vencido sin jugar el combate
	print("TRAMPA: bandera vencido_guarda_coto puesta a mano")
	for dd in M.VEC:  # un paso de ida y otro de vuelta: ahí se apunta desde cuándo corre la espera
		if M.transitable(M.jx + M.VEC[dd].x, M.jy + M.VEC[dd].y) and M.objeto_en(M.jx + M.VEC[dd].x, M.jy + M.VEC[dd].y) == null and not M._en_salida.has(Vector2i(M.jx, M.jy) + M.VEC[dd]) and not M.casilla(M.jx + M.VEC[dd].x, M.jy + M.VEC[dd].y).get("encuentro", false):
			await M.paso(dd)
			break
	await pasar_textos()
	M.cargar_mapa("siberia", pie[0].x, pie[0].y, pie[1])
	ok(Partida.datos["banderas"].has("rev_guarda_coto") and not R.lista(M, g), "recién vencido no hay revancha: se apunta desde qué paso corre la espera (%s)" % str(Partida.datos["banderas"].get("rev_guarda_coto")))
	await pulsar("aceptar")
	var t = arriba()
	ok((t is Dialogo or t is MenuPausa) and t.opciones.is_empty(), "si se le habla antes de tiempo dice lo de siempre, sin preguntar")
	await pasar_textos()
	Partida.datos["pasos"] += R.pasos_de_espera() - 1
	ok(not R.lista(M, g), "a un paso de cumplirse (%d) todavía no" % (R.pasos_de_espera() - 1))
	Partida.datos["pasos"] += 1
	print("TRAMPA: sumados %d pasos a mano" % R.pasos_de_espera())
	ok(R.lista(M, g), "a los %d pasos, la revancha está lista (lleva el bocadillo)" % R.pasos_de_espera())
	ok(Arte.textura("iconos/revancha") != null and Arte.textura("iconos/revancha").get_width() <= 12, "el bocadillo es un dibujo pequeño propio (arte/iconos/revancha.txt, %d puntos de ancho)" % Arte.textura("iconos/revancha").get_width())
	# rechazar
	var banderas_antes: Dictionary = Partida.datos["banderas"].duplicate(true)
	var misiones_antes: Dictionary = Partida.datos["misiones"].duplicate(true)
	var perras_antes: int = Partida.cuantos("perras")
	await pulsar("aceptar")
	t = arriba()
	ok((t is Dialogo or t is MenuPausa) and "¿La revancha?" in str(t.paginas[0]) and t.opciones == ["Sí", "Ahora no"], "al hablarle pregunta «¿La revancha?» con Sí / Ahora no: %s" % (str(t.paginas[0]) if (t is Dialogo or t is MenuPausa) else ""))
	await elige("Ahora no")
	await pasar_textos()
	ok(combate_abierto() == null and arriba() == null and Partida.cuantos("perras") == perras_antes and R.lista(M, g) and Partida.datos["banderas"] == banderas_antes, "se puede decir que no: no hay combate, no cambia nada y la revancha sigue ofrecida")
	ok(M.transitable(pie[0].x, pie[0].y) and int(g["x"]) == int(g.get("_x0", g["x"])), "no se mueve de su sitio ni tapa el paso")
	# aceptar y ganar
	var sube_bien := true
	var subidas: Array = []
	for i in 200:
		for ind in R.equipo_de(M, g):
			var dif: int = int(ind["nivel"]) - int(g["nivel"])
			if dif < 3 or dif > 5:
				sube_bien = false
			if not subidas.has(dif):
				subidas.append(dif)
	subidas.sort()
	ok(sube_bien and subidas == [3, 4, 5], "su equipo viene de 3 a 5 niveles más alto (200 tiradas: %s)" % str(subidas))
	await pulsar("aceptar")
	await elige("Sí")
	await cuadros(4)
	var cb = combate_abierto()
	var nivel_rival: int = int(cb.rival["nivel"]) if cb != null else 0
	ok(cb != null and not cb.salvaje and nivel_rival >= int(g["nivel"]) + 3 and nivel_rival <= int(g["nivel"]) + 5, "al decir que sí hay combate de entrenador con su alimaña del nivel %d al %d (era %d)" % [int(g["nivel"]), nivel_rival, int(g["nivel"])])
	ok(Sonido.pedida == "combate_entrenador", "toca la música de combate de entrenador")
	var res: String = await combatir()
	var premio: int = R.premio(g)
	ok(res == "victoria" and Partida.cuantos("perras") == perras_antes + premio and premio > 0, "ganar la revancha da perras: %d (la primera vez pagó %d)" % [premio, int(g.get("perras", 0))])
	var cambiadas: Array = []
	for k in Partida.datos["banderas"]:
		if not banderas_antes.has(k) or typeof(banderas_antes[k]) != typeof(Partida.datos["banderas"][k]) or banderas_antes[k] != Partida.datos["banderas"][k]:
			cambiadas.append(k)
	for k in banderas_antes:
		if not Partida.datos["banderas"].has(k):
			cambiadas.append("-" + k)
	cambiadas.sort()
	ok(cambiadas == ["rev_guarda_coto", "revn_guarda_coto"] and Partida.datos["misiones"] == misiones_antes and Partida.bandera("vencido_guarda_coto"), "solo cambian sus dos apuntes propios (%s): ni banderas de misión, ni misiones, ni «vencido»" % ", ".join(cambiadas))
	ok(not R.lista(M, g), "tras ganarla, la espera vuelve a empezar")
	Partida.datos["pasos"] += R.pasos_de_espera()
	var segunda: int = int(R.equipo_de(M, g)[0]["nivel"]) - int(g["nivel"])
	ok(R.lista(M, g) and segunda >= 5 and segunda <= 7, "otros %d pasos después vuelve a ofrecerla, 2 niveles más dura (+%d)" % [R.pasos_de_espera(), segunda])
	# cambio de etapa con los datos tal como estén
	var probadas: Array = []
	var etapa_bien := true
	for id in Datos.orden_alimanas:
		var f: Dictionary = Datos.alimanas[id]
		var a := str(f.get("evoluciona_a", ""))
		var nv := int(f.get("nivel_evolucion", 0))
		if a == "" or nv < 5 or not Datos.alimanas.has(a):
			continue
		var antes: Dictionary = R.crecida(Alimana.crear(id, nv - 4), 3, false)
		var despues: Dictionary = R.crecida(Alimana.crear(id, nv - 3), 3, false)
		if antes["especie"] != id or despues["especie"] != a or int(despues["nivel"]) != nv or int(despues["vida"]) != Alimana.vida_max(despues):
			etapa_bien = false
		probadas.append("%s→%s al %d" % [id, a, nv])
	ok(etapa_bien and not probadas.is_empty(), "si al subir pasa de su nivel de cambio, viene crecida de etapa (%d casos de la tabla: %s...)" % [probadas.size(), ", ".join(probadas.slice(0, 3))])
	var con_mote: Dictionary = R.crecida({"especie": "hozon", "mote": "Tocino", "nivel": 10, "ataques": ["embestida"]}, 4, true)
	ok(con_mote["mote"] == "Tocino" and con_mote["ataques"] == ["embestida"] and con_mote["nivel"] == 14, "conserva el mote y los ataques puestos a mano en el mapa")
	# la que te ve: pregunta una vez, sin acercarse
	M.cargar_mapa("dehesa_norte", 1, 1, "abajo")
	var pa: Dictionary = cosa("pastora_dehesa")
	Partida.poner_bandera("vencido_pastora_dehesa")
	Partida.datos["banderas"]["rev_pastora_dehesa"] = int(Partida.datos["pasos"]) - R.pasos_de_espera()
	print("TRAMPA: pastora_dehesa vencida y con la espera cumplida, a mano")
	var v: Vector2i = M.VEC[str(pa.get("mira", "abajo"))]
	var desde := Vector2i(-1, -1)
	var hacia := ""
	for k in range(1, int(pa.get("vista", 5)) + 1):  # la línea en la que veía (ya no reta al verte: 15-12)
		var c: Vector2i = Vector2i(int(pa["x"]), int(pa["y"])) + v * k
		if not M.transitable(c.x, c.y):
			break
		for dd in M.VEC:
			var q: Vector2i = c - M.VEC[dd]
			if desde.x < 0 and M.VEC[dd] != v and M.VEC[dd] != -v and M.transitable(q.x, q.y) and not M.casilla(q.x, q.y).get("encuentro", false):
				desde = q
				hacia = dd
	ok(desde.x >= 0, "hay por dónde cruzarse en la línea de vista de la pastora")
	var equipo_p: Array = R.equipo_de(M, pa)
	ok(equipo_p.size() == 2 and int(equipo_p[1]["nivel"]) - 9 >= 3 and int(equipo_p[1]["nivel"]) - 9 <= 5, "el equipo entero sube: %s %d y %s %d (eran 9 y 9)" % [equipo_p[0]["especie"], equipo_p[0]["nivel"], equipo_p[1]["especie"], equipo_p[1]["nivel"]])
	# con el interruptor del creador, no llama
	M.cargar_mapa("dehesa_norte", desde.x, desde.y, hacia)
	Nube.creador = true
	Partida.datos["sin_retos"] = true
	Partida.datos["amuleto"] = true
	await M.paso(hacia)
	await cuadros(2)
	var callada: bool = arriba() == null
	Nube.creador = false
	Partida.datos.erase("sin_retos")
	Partida.datos.erase("amuleto")
	ok(callada and R.lista(M, pa), "con «los entrenadores me llaman: no» del creador, no llama (la revancha sigue ahí si se le habla)")
	M.cargar_mapa("dehesa_norte", desde.x, desde.y, hacia)
	M.paso(hacia)
	await cuadros(3)
	ok(arriba() == null and R.lista(M, pa), "desde el 15-12, al cruzar por delante ya no pregunta: solo se ve su bocadillo")
	R.al_hablar(M, pa)
	await cuadros(3)
	t = arriba()
	ok((t is Dialogo or t is MenuPausa) and "¿La revancha?" in str(t.paginas[0]) and int(pa["x"]) == int(pa.get("_x0", pa["x"])) and int(pa["y"]) == int(pa.get("_y0", pa["y"])), "al hablarle pregunta «¿La revancha?» desde su sitio")
	ok(int(Sonido.cuenta.get("revancha", 0)) >= 3, "y suena su aviso")
	await elige("Ahora no")
	await pasar_textos()
	await cuadros(2)
	var sitio := Vector2i(M.jx, M.jy)
	var libre := false
	for dd in M.VEC:
		if not libre and M.transitable(sitio.x + M.VEC[dd].x, sitio.y + M.VEC[dd].y):
			M.paso(dd)
			await cuadros(3)
			libre = Vector2i(M.jx, M.jy) != sitio and arriba() == null
	ok(libre, "tras decir que no se sigue andando y no vuelve a preguntar en esta visita")
