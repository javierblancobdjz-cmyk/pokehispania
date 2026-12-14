extends Node
## Prueba del encargo D-POKEHISPANIA-ZORRO-INICIAL (14-12): el zorro (Raposín, Rabascua, Rabolumbre) como inicial de
## fuego, sus ataques nuevos, el lince que deja de ser inicial (Lincandela no capturable ni salvaje) y el combate único con
## el Viejo del Risco en la Sierra de San Pedro.
## Uso: godot --headless --path . -- --prueba=res://pruebas/zorro.gd --guardado=<copia de la partida que deja humo.gd> --semilla=7
## Con ventana y --cap=<carpeta> deja capturas (móvil: --resolution 540x1170 --tactil=1).
## Lo que la prueba FUERZA A MANO (no lo juega):
##  - para que la Profesora vuelva a ofrecer las cestas, borra la inicial de la partida y vacía el equipo (luego lo devuelve);
##  - da por hechas las misiones hasta la 28 y pone o quita a mano «vencido_barquero_lucio» (la 29: la juega alcantara.gd);
##  - la hora del aparato se fija con Datos._hora_forzada;
##  - para perder deja al equipo con 1 de vida; para ganar le sube el nivel a 50 (el equilibrio se mide con medir_jefes.gd).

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

func ficha(id: String) -> Dictionary:
	return Datos.alimanas.get(id, {})

func _correr() -> void:
	await cuadros(5)
	P.pulsar("aceptar")  # Continuar
	await cuadros(5)
	M = P.mundo
	Datos._noche_forzada = 0

	# ---------------------------------------------------------------- A. datos del zorro
	var bien := true
	var esperado := {"raposin": ["Raposín", "Zorro rojo (cachorro)", "cría", [44, 48, 40, 58], "rabascua", 14],
		"rabascua": ["Rabascua", "Zorro rojo (joven)", "joven", [58, 64, 52, 74], "rabolumbre", 28],
		"rabolumbre": ["Rabolumbre", "Zorro rojo (adulto)", "adulto", [76, 82, 64, 96], "", 0]}
	var lista_ataques := "zarpazo:1|chispa:4|carrera:8|zorreria:11|mordisco:15|salto_raton:18|salto_candela:23|hopo_lumbre:30"
	for id in esperado:
		var f := ficha(id)
		var e: Array = esperado[id]
		if f.is_empty() or f["nombre"] != e[0] or f["nombre_comun"] != e[1] or f["etapa"] != e[2] \
				or [f["vida"], f["ataque"], f["defensa"], f["velocidad"]] != e[3] or str(f["evoluciona_a"]) != e[4] or int(f["nivel_evolucion"]) != e[5] \
				or f["tipo"] != "fuego" or f["rareza"] != "muy_rara" or str(f["salvaje"]) != "no" or not f["capturable"] \
				or f["nombre_latin"] != "Vulpes vulpes" or str(f["ataques"]) != lista_ataques or str(f["fuente"]) != "Sin contrastar":
			bien = false
			print("       ficha de %s: %s" % [id, str(f)])
	ok(bien, "las tres formas del zorro tienen la ficha del encargo: fuego, muy rara, no salvaje, capturable, Vulpes vulpes, 44/48/40/58 → 58/64/52/74 → 76/82/64/96, crece a 14 y 28, ataques de la familia y «Sin contrastar»")
	var dibujos := true
	for id in esperado:
		var t := FileAccess.get_file_as_string("res://arte/alimanas/%s.txt" % id)
		if not t.begins_with("// " + id.to_upper()) or Arte.alimana(id) == null:
			dibujos = false
	ok(dibujos, "cada forma lleva su dibujo de Javier en arte/alimanas/ (se reconoce por su primera línea)")
	var a: Dictionary = Datos.ataques
	ok(a.has("zorreria") and a["zorreria"]["nombre"] == "Zorrería" and a["zorreria"]["tipo"] == "neutro" and int(a["zorreria"]["potencia"]) == 0 and int(a["zorreria"]["precision"]) == 100 and a["zorreria"]["efecto"] == "baja_precision", "Zorrería: neutro, 0, 100, el rival falla más")
	ok(a.has("salto_raton") and a["salto_raton"]["nombre"] == "Salto del ratón" and a["salto_raton"]["tipo"] == "fuego" and int(a["salto_raton"]["potencia"]) == 65 and int(a["salto_raton"]["precision"]) == 95 and a["salto_raton"]["efecto"] == "", "Salto del ratón: fuego, 65, 95")
	ok(a.has("hopo_lumbre") and a["hopo_lumbre"]["nombre"] == "Hopo de lumbre" and a["hopo_lumbre"]["tipo"] == "fuego" and int(a["hopo_lumbre"]["potencia"]) == 90 and int(a["hopo_lumbre"]["precision"]) == 90 and a["hopo_lumbre"]["efecto"] == "baja_defensa", "Hopo de lumbre: fuego, 90, 90, baja la defensa")

	# Evoluciones a 14 y 28, con sus ataques.
	var z := Alimana.crear("raposin", 13)
	var ev: Array = Alimana.ganar_exp(z, Alimana.exp_para_subir(13))
	ok(z["especie"] == "rabascua" and z["nivel"] == 14 and ev.any(func(x): return x["tipo"] == "etapa" and x["a"] == "Rabascua"), "Raposín crece a Rabascua al llegar al 14")
	var z2 := Alimana.crear("rabascua", 27)
	Alimana.ganar_exp(z2, Alimana.exp_para_subir(27))
	ok(z2["especie"] == "rabolumbre" and z2["nivel"] == 28, "Rabascua crece a Rabolumbre al llegar al 28")
	var z3 := Alimana.crear("raposin", 10)
	Alimana.ganar_exp(z3, Alimana.exp_para_subir(10))
	ok(z3["ataques"].has("zorreria") and Alimana.crear("rabascua", 18)["ataques"].has("salto_raton") and Alimana.crear("rabolumbre", 30)["ataques"].has("hopo_lumbre"), "aprende Zorrería al 11, Salto del ratón al 18 y Hopo de lumbre al 30")
	print("       Raposín 5: %s · Rabascua 18: %s · Rabolumbre 30: %s" % [str(Alimana.crear("raposin", 5)["ataques"]), str(Alimana.crear("rabascua", 18)["ataques"]), str(Alimana.crear("rabolumbre", 30)["ataques"])])

	# ---------------------------------------------------------------- B. el lince deja de ser inicial
	var l := ficha("lincandela")
	ok(not l["capturable"] and str(l["salvaje"]) == "no" and not ficha("pincelin").is_empty() and not ficha("pardillama").is_empty(), "Lincandela: capturable=no y salvaje=no; Pincelín y Pardillama siguen existiendo")
	var en_campo := false
	for zona in Datos.encuentros:
		if Datos.encuentros[zona] is Array:
			for e in Datos.encuentros[zona]:
				if str(e.get("id", "")) in ["lincandela", "pincelin", "pardillama", "raposin", "rabascua", "rabolumbre"]:
					en_campo = true
	ok(not en_campo, "ni el lince ni el zorro salen por el campo")
	var linc := Alimana.crear("lincandela", 20)
	ok(Alimana.prob_captura(linc) == 0.0, "una Lincandela no se puede capturar con red (probabilidad 0)")
	# Partida de antes con la línea del lince: se carga entera y sigue creciendo igual.
	var vieja := {"nombre": "Antigua", "mapa": "badajoz", "x": 14, "y": 10, "dir": "abajo",
		"equipo": [{"especie": "pincelin", "mote": "", "nivel": 13, "exp": 0, "vida": 30, "ataques": ["zarpazo", "chispa", "acecho", "mirada_ambar"], "sabe_hasta": 13},
			{"especie": "pardillama", "mote": "Rayo", "nivel": 27, "exp": 0, "vida": 50, "ataques": ["acecho", "mirada_ambar", "marca_territorio", "pincel_fuego"], "sabe_hasta": 27},
			{"especie": "lincandela", "mote": "", "nivel": 35, "exp": 0, "vida": 90, "ataques": ["pincel_fuego", "salto_candela", "emboscada", "chispa"], "sabe_hasta": 35}],
		"caja": [{"especie": "lincandela", "mote": "Abuelo", "nivel": 40, "exp": 0, "vida": 10, "ataques": ["salto_candela"]}],
		"cuaderno": {"pincelin": "capturada", "lincandela": "capturada"}, "banderas": {"inicial_elegido": true, "inicial": "pincelin", "cuaderno": true},
		"misiones": {"cuaderno_dra_blanco": "hecha"}, "visitados": {"badajoz": true}, "objetos": {"red": 3, "unguento": 2, "perras": 50}}
	var guardada: Dictionary = Partida.datos.duplicate(true)
	ok(Partida.aplicar(vieja.duplicate(true)), "una partida guardada con Pincelín, Pardillama y dos Lincandelas se carga")
	var eq: Array = Partida.datos["equipo"]
	ok(eq.size() == 3 and eq[0]["especie"] == "pincelin" and eq[1]["especie"] == "pardillama" and eq[2]["especie"] == "lincandela" and Partida.datos["caja"].size() == 1 and Partida.datos["caja"][0]["mote"] == "Abuelo", "nadie se pierde: el equipo y el arca siguen con sus linces (también la Lincandela, aunque ya no sea capturable)")
	ok(Partida.cuantos("pincel_lince") == 0, "cargar una partida no regala el pincel del lince (es un recuerdo: solo se gana)")
	Alimana.ganar_exp(eq[0], Alimana.exp_para_subir(13))
	Alimana.ganar_exp(eq[1], Alimana.exp_para_subir(27))
	ok(eq[0]["especie"] == "pardillama" and eq[1]["especie"] == "lincandela" and eq[1]["mote"] == "Rayo", "y siguen creciendo igual: Pincelín a Pardillama al 14 y Pardillama a Lincandela al 28")
	Partida.datos["banderas"]["inicial"] = "pincelin"
	var con_pincel: Array = Misiones.paginas(str(_mision("la_foto")["texto_inicio"]))
	Partida.datos["banderas"]["inicial"] = "raposin"
	var con_zorro: Array = Misiones.paginas(str(_mision("la_foto")["texto_inicio"]))
	Partida.datos["banderas"]["inicial"] = "ocelin"
	var con_otro: Array = Misiones.paginas(str(_mision("la_foto")["texto_inicio"]))
	ok(str(con_pincel.back()).contains("tu Pincelín") and not str(con_pincel).contains("Raposín") and str(con_zorro.back()).contains("tu Raposín") and not str(con_zorro).contains("Pincelín") and con_otro.size() == con_zorro.size() - 1 and not str(con_otro).contains("Raposín"), "misión 27: con Pincelín habla de Pincelín, con Raposín de Raposín, con otra inicial de ninguno («%s»)" % str(con_zorro.back()))
	var sin_par := []
	for m in Misiones.todas():
		for k in m:
			if str(k).begins_with("texto") and str(m[k]).contains("{inicial=pincelin}") and not str(m[k]).contains("{inicial=raposin}"):
				sin_par.append("%s.%s" % [m["id"], k])
	ok(sin_par.is_empty(), "toda pantalla {inicial=pincelin} tiene su versión {inicial=raposin} %s" % str(sin_par))
	Partida.aplicar(guardada)

	# ---------------------------------------------------------------- C. la Profesora Encina ofrece Raposín
	var cestas := []
	for o in Datos.mapa("laboratorio")["objetos"]:
		if str(o.get("guion", "")) == "inicial":
			cestas.append(str(o["especie"]))
	ok(cestas == ["raposin", "chapotin", "ocelin"], "las tres cestas del laboratorio: %s (ya no hay Pincelín)" % str(cestas))
	var equipo_antes: Array = Partida.datos["equipo"].duplicate(true)
	var banderas_antes: Dictionary = Partida.datos["banderas"].duplicate(true)
	var misiones_antes: Dictionary = Partida.datos["misiones"].duplicate(true)
	var objetos_antes: Dictionary = Partida.datos["objetos"].duplicate(true)
	Partida.datos["equipo"].clear()
	Partida.datos["banderas"].erase("inicial_elegido")
	Partida.datos["banderas"].erase("inicial")
	Partida.datos["misiones"].erase("cuaderno_dra_blanco")
	M.cargar_mapa("laboratorio", 3, 2, "derecha")  # junto a la Profesora (4,2), mirándola
	var marca := vistos.size()
	M.dir = "derecha"
	P.pulsar("aceptar")
	await cuadros(4)
	_apuntar()
	await pasar_textos("un zorro, una nutria", "1_encina_ofrece")
	ok(dicho("un zorro, una nutria y un lagarto ocelado", marca), "la Profesora Encina presenta las cestas: un zorro, una nutria y un lagarto")
	M.cargar_mapa("laboratorio", 3, 4, "arriba")
	marca = vistos.size()
	M.dir = "arriba"
	P.pulsar("aceptar")
	for i in 60:
		await cuadros(2)
		_apuntar()
		if con_opciones():
			break
		P.pulsar("aceptar")
	ok(dicho("En la cesta hay una cría: Raposín. Zorro rojo (cachorro), alimaña de tipo fuego.", marca) and con_opciones() and str(arriba().paginas.back()).contains("Raposín"), "la cesta de la izquierda ofrece a Raposín: «%s»" % (str(vistos.back()) if not vistos.is_empty() else ""))
	await foto("2_cesta_raposin")
	await elige(0)  # Sí
	await pasar_textos()
	var eq2: Array = Partida.datos["equipo"]
	ok(eq2.size() == 1 and eq2[0]["especie"] == "raposin" and int(eq2[0]["nivel"]) == int(Datos.cfg("nivel_inicial", 5)) and str(Partida.datos["banderas"].get("inicial", "")) == "raposin" and dicho("¡Raposín se viene contigo!", marca), "Raposín entra en el equipo y la partida apunta «inicial = raposin»")
	# Foto de las tres formas en el equipo
	if Partida.args.has("cap"):
		Partida.datos["equipo"] = [Alimana.crear("raposin", 5), Alimana.crear("rabascua", 18), Alimana.crear("rabolumbre", 30)]
		var fin := [false]
		var f := func(): await P.ver_equipo("ver", 0); fin[0] = true
		f.call()
		await cuadros(6)
		await foto("4_tres_formas_equipo")
		P.pulsar("cancelar")
		await cuadros(4)
	Partida.datos["equipo"] = equipo_antes
	Partida.datos["banderas"] = banderas_antes
	Partida.datos["misiones"] = misiones_antes
	Partida.datos["objetos"] = objetos_antes
	for ind in Partida.datos["equipo"]:
		Alimana.curar(ind)

	# ---------------------------------------------------------------- D. el Viejo del Risco
	for h in [5, 6, 7, 8, 9, 12, 17, 18, 19, 20, 21, 23]:
		Datos._hora_forzada = h
		var esp: bool = h in [6, 7, 8, 18, 19, 20]
		if Datos.es_crepusculo() != esp:
			ok(false, "a las %d el crepúsculo da %s" % [h, str(Datos.es_crepusculo())])
	ok(true, "amanecer de 6 a 9 y atardecer de 18 a 21 (datos/config.json, «crepusculo»)")
	for m in Misiones.lista():
		Partida.datos["misiones"][str(m["id"])] = "hecha"
		if str(m.get("bandera", "")) != "":
			Partida.datos["banderas"][str(m["bandera"])] = true
	Partida.datos["banderas"].erase("vencido_barquero_lucio")
	Partida.datos["banderas"].erase("vencido_viejo_risco")
	Partida.datos["misiones"].erase("barquero_del_tajo")
	for s in ["alburquerque", "sierra_san_pedro", "alcantara", "dehesa_norte"]:
		Partida.datos["visitados"][s] = true
	Partida.datos["cuaderno"].erase("lincandela")
	Datos._hora_forzada = 7
	M.cargar_mapa("sierra_san_pedro", 1, 10, "derecha")
	var o = M.objeto_en(2, 10)
	ok(o == null, "antes de ganar al barquero (misión 29) no hay nada en el risco, ni al amanecer")
	Partida.datos["banderas"]["vencido_barquero_lucio"] = true
	Partida.datos["misiones"]["barquero_del_tajo"] = "hecha"
	Datos._hora_forzada = 13
	o = M.objeto_en(2, 10)
	ok(o != null and str(o.get("tipo", "")) == "invisible" and str(o.get("guion", "")) != "combate", "tras la 29, a mediodía el risco está vacío: solo huellas y pelos")
	marca = vistos.size()
	await hablar("derecha")
	ok(dicho("Alguien sube aquí a otear al amanecer y al atardecer.", marca) and el_combate() == null, "y al mirarlo se dice que sube alguien al amanecer y al atardecer, sin combate")
	Datos._hora_forzada = 19
	o = M.objeto_en(2, 10)
	ok(o != null and str(o.get("id", "")) == "viejo_risco" and str(o.get("guion", "")) == "combate", "al atardecer está el Viejo del Risco en el risco junto al paso escondido (2,10; la jara del paso en 3,12)")
	ok(not Revanchas.candidata(o), "el Viejo del Risco no da revancha")
	M.queue_redraw()
	await foto("5_risco_lince")
	# Perder: vuelve otra tarde
	var niveles: Array = []
	for ind in Partida.datos["equipo"]:
		niveles.append(int(ind["nivel"]))
		ind["vida"] = 1
	var redes0: int = Partida.cuantos("red") + Partida.cuantos("red_fina")
	if redes0 == 0:
		Partida.datos["objetos"]["red"] = 3
		redes0 = 3
	marca = vistos.size()
	M.dir = "derecha"
	P.pulsar("aceptar")
	await pasar_textos()
	var c = el_combate()
	ok(c != null and not c.salvaje and c.rival["especie"] == "lincandela" and c.rival["mote"] == "Viejo del Risco" and c.rival["ataques"] == ["mirada_ambar", "marca_territorio", "pincel_fuego", "salto_candela"] and c.reserva.is_empty() and str(c.rival.get("entrada", "")) == "jefe", "combate uno contra uno con el Viejo del Risco: Lincandela con Mirada ámbar, Marca de territorio, Pinceles de fuego y Salto candela (%s)" % (str(c.rival) if c != null else "sin combate"))
	var nivel_lince: int = int(c.rival["nivel"]) if c != null else 0
	var res: String = await combatir([1, 4], {"Al lince no se le captura": "6_aviso_red"})
	ok(dicho("Al lince no se le captura: se le deja vivir.", marca) and Partida.cuantos("red") + Partida.cuantos("red_fina") == redes0, "la red no se lanza: «Al lince no se le captura: se le deja vivir.» (no se gasta ninguna red)")
	ok(dicho("No puedes dejar este combate a medias.", marca), "y tampoco se puede huir")
	ok(res == "derrota" and not Partida.bandera("vencido_viejo_risco") and dicho("volverá otra tarde", marca) and M.mapa_id == "alburquerque", "si pierdes despiertas en Alburquerque y el Viejo volverá otra tarde (%s, %s)" % [res, M.mapa_id])
	ok(str(Partida.datos["cuaderno"].get("lincandela", "")) == "vista", "aunque pierdas, queda «visto» en el Cuaderno")
	M.cargar_mapa("sierra_san_pedro", 1, 10, "derecha")
	o = M.objeto_en(2, 10)
	ok(o != null and str(o.get("id", "")) == "viejo_risco", "otra tarde vuelve a estar en el risco")
	# Ganar: se va al monte para siempre
	for ind in Partida.datos["equipo"]:
		ind["nivel"] = 50
		Alimana.curar(ind)
	marca = vistos.size()
	P.pulsar("aceptar")
	await pasar_textos()
	res = await combatir([], {"Al lince no se le tiene": "7_cierre_dra_blanco", "se va al monte": "7a_se_va"})
	ok(res == "victoria" and Partida.bandera("vencido_viejo_risco"), "ganando, queda «vencido_viejo_risco» (%s)" % res)
	ok(dicho("te mira un largo rato con sus ojos ámbar", marca) and dicho("se da la vuelta, salta entre las jaras y se va al monte", marca), "al ganar te mira, se da la vuelta y se va al monte")
	ok(Partida.cuantos("pincel_lince") == 1 and dicho("Te llevas un recuerdo: pincel del lince.", marca), "te llevas el recuerdo: el pincel del lince")
	ok(dicho("Dra. Blanco: Al lince no se le tiene: se le deja vivir.", marca), "y la Dra. Blanco cierra: al lince no se le tiene, se le deja vivir")
	ok(str(Partida.datos["cuaderno"].get("lincandela", "")) == "vista", "en el Cuaderno queda como «visto» (no capturado)")
	var cap_eq := false
	for ind in Partida.datos["equipo"] + Partida.datos["caja"]:
		if ind["especie"] == "lincandela" and str(ind.get("mote", "")) == "Viejo del Risco":
			cap_eq = true
	ok(not cap_eq, "el Viejo del Risco no entra en el equipo ni en el arca")
	for h in [7, 13, 19]:
		Datos._hora_forzada = h
		o = M.objeto_en(2, 10)
		if o == null or str(o.get("guion", "")) == "combate":
			ok(false, "a las %d, tras ganarle, el risco sigue con el combate" % h)
	marca = vistos.size()
	Datos._hora_forzada = 19
	M.cargar_mapa("sierra_san_pedro", 1, 10, "derecha")
	await hablar("derecha")
	ok(el_combate() == null and dicho("El Viejo se fue al monte", marca), "ganado, no vuelve: al amanecer y al atardecer el risco está vacío")
	# La mochila enseña el recuerdo
	marca = vistos.size()
	var fm := func(): await P.ver_mochila()
	fm.call()
	await pasar_textos()
	ok(dicho("Pincel del lince. Un mechón negro de la oreja del Viejo del Risco", marca), "la Mochila enseña el pincel del lince")
	ok(not Partida.especiales().has("pincel_lince"), "el pincel no es una herramienta del atajo")
	print("       (nivel del Viejo del Risco: %d)" % nivel_lince)
	for i in Partida.datos["equipo"].size():
		Partida.datos["equipo"][i]["nivel"] = niveles[i] if i < niveles.size() else Partida.datos["equipo"][i]["nivel"]
	Datos._hora_forzada = -1

	print("RESULTADO: %s (%d fallos)" % ["BIEN" if fallos == 0 else "MAL", fallos])
	get_tree().quit(0 if fallos == 0 else 1)

func _mision(id: String) -> Dictionary:
	for m in Misiones.todas():
		if m["id"] == id:
			return m
	return {}
