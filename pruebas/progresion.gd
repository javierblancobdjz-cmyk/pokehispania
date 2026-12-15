extends Node
## Prueba de la progresión de alimañas (efectos de los ataques, quinto ataque, evoluciones, partidas antiguas).
## Uso: godot --headless --path . -- --prueba=res://pruebas/progresion.gd --guardado=<copia de la partida que deja humo.gd> --semilla=7
## Con ventana y --cap=<carpeta> deja además capturas (540x1170 --tactil=1 para el móvil en vertical).
## Lo que la prueba FUERZA A MANO: pone en el equipo las alimañas que necesita cada caso (especie, nivel, ataques y
## experiencia a un punto de subir), y lanza los combates con Principal.combatir (el mismo camino que el mapa).
## Los combates se juegan por las listas de siempre. Sus temporales van a pruebas/_tmp/ y se borran al acabar.

const Dialogo = preload("res://codigo/dialogo.gd")
const Combate = preload("res://codigo/combate.gd")
const CombateRed = preload("res://codigo/combate_red.gd")
const Alimana = preload("res://codigo/alimana.gd")
const Lab = preload("res://codigo/laboratorio.gd")
const UI = preload("res://codigo/ui.gd")

var P
var M
var fallos := 0
var vistos: Array = []       ## textos de la caja, en orden
var _apuntadas := {}
var fotos := {}              ## trozo de texto -> nombre de la captura que se saca al verlo
var foto_lista := ""         ## nombre de la captura de la lista del quinto ataque
var estados_vistos: Array = []  ## copia de c.estados cada vez que toca elegir acción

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
	print("       (captura %s)" % nombre)

func arriba():
	return P.pila.back() if not P.pila.is_empty() else null

func combate_abierto():
	for n in P.pila:
		if n is Combate:
			return n
	return null

func lineas(texto: String) -> int:
	return int(round(UI.alto_parrafo(texto, 864, 30) / UI.alto_parrafo("a", 864, 30)))

func dicho(trozo: String, desde: int = 0) -> bool:
	for k in range(desde, vistos.size()):
		if str(vistos[k]).contains(trozo):
			return true
	return false

func cuantas(trozo: String, desde: int = 0) -> int:
	var n := 0
	for k in range(desde, vistos.size()):
		if str(vistos[k]).contains(trozo):
			n += 1
	return n

func _apuntar(t) -> void:
	if t.paginas.is_empty():
		return
	var clave := "%d:%d" % [t.get_instance_id(), t.i]
	if _apuntadas.has(clave):
		return
	_apuntadas[clave] = true
	var s := str(t.paginas[t.i])
	vistos.append(s)
	for trozo in fotos.keys():
		if s.contains(trozo):
			var nombre: String = fotos[trozo]
			fotos.erase(trozo)
			await foto(nombre)

## Un combate de verdad (Principal.combatir). decide(c, lista) devuelve qué opción se elige en cada lista.
func combate(rival: Dictionary, salvaje: bool, decide: Callable, extra: Dictionary = {}) -> String:
	var out := [""]
	var f := func(): out[0] = await P.combatir(rival, salvaje, "", "casa 4,4 abajo", extra)
	f.call()
	for i in 20000:
		await cuadros(1)
		var t = arriba()
		if t == null:
			if out[0] != "":
				break
			continue
		if t is Combate:
			if t.intro != "":
				t.saltar_entrada()
			continue
		if not (t is Dialogo):
			continue
		await _apuntar(t)
		if t.auto:
			continue
		if not t.opciones.is_empty() and t._ultima():
			var c = combate_abierto()
			if c != null and str(t.opciones[0]) == "Luchar":
				estados_vistos.append(c.estados.duplicate(true))
			if t.extra.has("aprender") and foto_lista != "":
				var nombre := foto_lista
				foto_lista = ""
				await foto(nombre)
			t.sel = int(decide.call(c, t))
			P.pulsar("aceptar")
		else:
			P.pulsar("aceptar")
	await cuadros(3)
	return out[0]

## Decisión corriente: luchar con el ataque «id» (o el de más fuerza si no lo sabe).
func con_ataque(plan: Array) -> Callable:
	# plan: ataques a usar por orden; el último se repite.
	var estado := {"k": 0}
	return func(c, t) -> int:
		if str(t.opciones[0]) == "Luchar":
			return 0
		if str(t.extra.get("estilo", "")) == "ataques":
			var ids: Array = t.extra["ids"]
			var quiero: String = plan[min(estado["k"], plan.size() - 1)]
			estado["k"] += 1
			if ids.has(quiero):
				return ids.find(quiero)
			var mejor := 0
			for k in ids.size():
				if int(Datos.ataques[ids[k]]["potencia"]) > int(Datos.ataques[ids[mejor]]["potencia"]):
					mejor = k
			return mejor
		if t.extra.has("aprender"):
			return t.opciones.size() - 1   # no aprender
		return 0

func solo(especie: String, nivel: int, ataques: Array = []) -> Dictionary:
	var ind := Alimana.crear(especie, nivel)
	if not ataques.is_empty():
		ind["ataques"] = ataques.duplicate()
	Partida.datos["equipo"].clear()
	Partida.datos["equipo"].append(ind)
	return ind

func casi(a: float, b: float, margen: float) -> bool:
	return absf(a - b) <= margen

func _correr() -> void:
	await cuadros(6)
	P.pulsar("aceptar")  # Continuar
	await cuadros(6)
	M = P.mundo
	Datos._noche_forzada = 0
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://pruebas/_tmp"))
	ok(P.pila.is_empty() and not Partida.datos["equipo"].is_empty(), "partida de humo cargada (%d alimañas)" % Partida.datos["equipo"].size())
	_datos()
	_efectos_con_numeros()
	_maquina()
	_evoluciones()
	_red()
	await _efecto_en_combate()
	await _rival_y_tope()
	await _primero_y_aturde()
	await _quinto_ataque()
	await _evolucion_en_combate()
	await _partida_antigua()
	var largo := 0
	var cual := ""
	for t in vistos:
		if lineas(str(t)) > largo:
			largo = lineas(str(t))
			cual = str(t)
	ok(largo <= 3, "ningún texto de estos combates pasa de tres líneas (el más largo, %d: «%s»)" % [largo, cual.replace("\n", " / ")])
	# Temporales fuera.
	var dir := DirAccess.open("res://pruebas/_tmp")
	if dir != null:
		for f in dir.get_files():
			if f.begins_with("progresion_"):
				dir.remove(f)
	print("RESULTADO: %s (%d fallos)" % ["BIEN" if fallos == 0 else "MAL", fallos])
	get_tree().quit(0 if fallos == 0 else 1)

# ---------------------------------------------------------------- tablas

func _datos() -> void:
	ok(Datos.ataques.size() == 77, "hay 77 ataques: los 64 del 14-12, Zorrería, Salto del ratón, Hopo de lumbre, Vuelo y los nueve del 15-12 (%d)" % Datos.ataques.size())
	var viejos := ["zarpazo", "embestida", "mordisco", "cornada", "picotazo", "aleteo", "picado", "chispa", "mirada_ambar", "salto_candela", "chapuzon", "coletazo", "remolino", "hojarasca", "latigo_jara", "sol_dehesa", "hozada", "polvareda", "berrea", "acecho", "garra_sigilosa", "pedorreta", "cernido"]
	var faltan: Array = []
	for id in viejos:
		if not Datos.ataques.has(id):
			faltan.append(id)
	ok(faltan.is_empty(), "los 23 ataques de antes siguen con su id %s" % str(faltan))
	var por_efecto := {}
	var raros: Array = []
	for id in Datos.ataques:
		var e := str(Datos.ataques[id]["efecto"])
		if e == "":
			continue
		por_efecto[e] = int(por_efecto.get(e, 0)) + 1
		if not (e in Datos.EFECTOS):
			raros.append(id)
		if int(Datos.ataques[id]["potencia"]) == 0 and not Alimana.CAMBIOS.has(e):
			raros.append(id)
	ok(raros.is_empty() and por_efecto.size() == 8, "los ocho efectos están en uso y no hay ninguno desconocido: %s %s" % [str(por_efecto), str(raros)])
	ok(Datos.orden_alimanas.size() == 65 and not Datos.alimanas.has("barbazon"), "hay 65 alimañas (con Ruedón, el pavo real de Castelar,  las diez del 15-12 y las nueve formas de la revisión biológica; antes 45: (las 38, las tres del zorro y las cuatro aves de Tajo arriba) y Barbazón sigue fuera (%d)" % Datos.orden_alimanas.size())
	var sin_dibujo: Array = []
	for id in ["navajero", "gabatin", "vareton", "crotorin", "perdigon", "rastrojin", "cuchareta", "ululin"]:
		var txt := FileAccess.get_file_as_string("res://arte/alimanas/%s.txt" % id)
		var filas := 0
		var bien := true
		for l in txt.split("\n"):
			if l == "" or l.begins_with("//"):
				continue
			filas += 1
			bien = bien and l.length() == 32
		if not Datos.alimanas.has(id) or filas != 32 or not bien:
			sin_dibujo.append(id)
	ok(sin_dibujo.is_empty(), "las 8 nuevas están en la tabla y tienen dibujo de 32 x 32 %s" % str(sin_dibujo))
	var b: Dictionary = Datos.alimanas["berreon"]
	ok([b["vida"], b["ataque"], b["defensa"], b["velocidad"]] == [74, 72, 60, 64], "Berreón sube a 74/72/60/64")
	ok(int(Datos.cfg("nivel_etapa_2")) == 14 and int(Datos.cfg("nivel_etapa_3")) == 28, "config: nivel_etapa_2 = 14 y nivel_etapa_3 = 28")
	var en_campo := {}
	for zona in Datos.encuentros:
		if Datos.encuentros[zona] is Array:
			for e in Datos.encuentros[zona]:
				en_campo["%s@%s" % [e["id"], zona]] = e
	var esperadas := ["cuchareta@badajoz_rio", "crotorin@badajoz_rio", "cuchareta@vegas_rio", "crotorin@vegas_rio", "gabatin@siberia_jaras", "perdigon@siberia_jaras", "gabatin@jaral", "perdigon@jaral", "ululin@siberia_jaras", "vareton@sierra_san_pedro", "rastrojin@llanos"]
	var no_estan: Array = []
	for k in esperadas:
		if not en_campo.has(k):
			no_estan.append(k)
	var navajero_suelto := false
	for k in en_campo:
		if str(k).begins_with("navajero@"):
			navajero_suelto = true
	ok(no_estan.is_empty() and bool(en_campo["ululin@siberia_jaras"].get("solo_noche", false)) and not navajero_suelto and str(Datos.alimanas["navajero"]["salvaje"]) == "no", "las crías salen en sus zonas, Ululín solo de noche y Navajero no sale por el campo %s" % str(no_estan))
	for k in ["crotora@badajoz_rio", "charquera@badajoz_rio", "berreon@siberia_jaras", "patirroja@jaral", "granduque@siberia_jaras", "barbona@llanos", "berreon@sierra_san_pedro"]:
		if not en_campo.has(k):
			no_estan.append(k)
	ok(no_estan.is_empty(), "los adultos siguen saliendo donde salían")
	var crias_altas: Array = []
	for k in en_campo:
		var e: Dictionary = en_campo[k]
		var f: Dictionary = Datos.alimanas[e["id"]]
		if str(e["id"]) in ["cuchareta", "crotorin", "gabatin", "perdigon", "ululin", "rastrojin", "vareton"] and int(e["nivel_max"]) >= int(f["nivel_evolucion"]):
			crias_altas.append(k)
	ok(crias_altas.is_empty(), "ninguna cría salvaje sale ya pasada de su nivel de crecer %s" % str(crias_altas))

# ---------------------------------------------------------------- efectos, con números

func _prob(veces: int, f: Callable) -> float:
	var n := 0
	for i in veces:
		if f.call():
			n += 1
	return float(n) / veces

func _efectos_con_numeros() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var a := Alimana.crear("ocelin", 20)
	var d := Alimana.crear("hozon", 20)
	var ea := Alimana.estado_nuevo()
	var ed := Alimana.estado_nuevo()
	var base: Array = Lab.rango(a, d, "zarpazo")
	ok(Alimana.mult_etapa(1) == 1.5 and Alimana.mult_etapa(2) == 2.0 and casi(Alimana.mult_etapa(-1), 0.667, 0.001) and Alimana.mult_etapa(-2) == 0.5 and Alimana.tope_etapas() == 2, "etapas: +1 x1,5 · +2 x2 · -1 x0,67 · -2 x0,5 · tope 2")

	# baja_ataque (Bufido, fuerza 0): el rival pega menos.
	var antes_rival: Array = Lab.rango(d, a, "embestida")
	var g := Alimana.golpe(a, d, "bufido", rng, ea, ed)
	var fr: Array = Alimana.aplicar_efecto("bufido", g, a, ea, ed, rng, "Ocelín", "Hozón")
	var despues_rival: Array = Lab.rango(d, a, "embestida", ed, ea)
	ok(g["danio"] == 0 and not g["fallo"] and ed["ataque"] == -1 and fr == ["¡El ataque de Hozón baja!"] and casi(float(despues_rival[1]) / antes_rival[1], 0.667, 0.06), "baja_ataque: Bufido no quita vida, deja el ataque del rival en -1 y su Embestida pasa de %d a %d de máximo (x0,67)" % [antes_rival[1], despues_rival[1]])
	# tope: la segunda vale, la tercera ya no.
	Alimana.aplicar_efecto("bufido", g, a, ea, ed, rng, "Ocelín", "Hozón")
	var tercera: Array = Alimana.aplicar_efecto("bufido", g, a, ea, ed, rng, "Ocelín", "Hozón")
	ok(ed["ataque"] == -2 and tercera == ["El ataque de Hozón ya no puede bajar más."] and casi(float(Lab.rango(d, a, "embestida", ed, ea)[1]) / antes_rival[1], 0.5, 0.06), "tope -2: la tercera bajada no baja más y lo dice (su Embestida, %d de máximo: x0,5)" % Lab.rango(d, a, "embestida", ed, ea)[1])

	# baja_defensa (Marca de territorio): yo pego más.
	ea = Alimana.estado_nuevo(); ed = Alimana.estado_nuevo()
	var p := Alimana.crear("pincelin", 20)
	fr = Alimana.aplicar_efecto("marca_territorio", {"fallo": false, "danio": 0, "eficacia": 1.0}, p, ea, ed, rng, "Pincelín", "Hozón")
	var con: Array = Lab.rango(a, d, "zarpazo", ea, ed)
	ok(ed["defensa"] == -1 and fr == ["¡La defensa de Hozón baja!"] and casi(float(con[1]) / base[1], 1.5, 0.12), "baja_defensa: defensa del rival en -1 y mi Zarpazo pasa de %d a %d de máximo (x1,5)" % [base[1], con[1]])

	# baja_precision (Croar): el rival falla más. Con un ataque de puntería 100: acierta 2 de cada 3; a -2, la mitad.
	ea = Alimana.estado_nuevo(); ed = Alimana.estado_nuevo()
	fr = Alimana.aplicar_efecto("croar", {"fallo": false, "danio": 0, "eficacia": 1.0}, a, ea, ed, rng, "Charquera", "Hozón")
	var acierta1 := _prob(4000, func(): return not Alimana.golpe(d, a, "hozada", rng, ed, ea)["fallo"])
	Alimana.aplicar_efecto("croar", {"fallo": false, "danio": 0, "eficacia": 1.0}, a, ea, ed, rng, "Charquera", "Hozón")
	var acierta2 := _prob(4000, func(): return not Alimana.golpe(d, a, "hozada", rng, ed, ea)["fallo"])
	var tercera_p: Array = Alimana.aplicar_efecto("croar", {"fallo": false, "danio": 0, "eficacia": 1.0}, a, ea, ed, rng, "Charquera", "Hozón")
	ok(fr == ["¡La puntería de Hozón baja!"] and casi(acierta1, 0.667, 0.04) and casi(acierta2, 0.5, 0.04) and ed["precision"] == -2 and tercera_p == ["La puntería de Hozón ya no puede bajar más."], "baja_precision: con puntería 100 el rival acierta el %d %% a -1 y el %d %% a -2 (tope)" % [int(round(acierta1 * 100)), int(round(acierta2 * 100))])

	# sube_ataque (Térmica) y sube_defensa (Caparazón), propias.
	ea = Alimana.estado_nuevo(); ed = Alimana.estado_nuevo()
	fr = Alimana.aplicar_efecto("termica", {"fallo": false, "danio": 0, "eficacia": 1.0}, a, ea, ed, rng, "Crotora", "Hozón")
	con = Lab.rango(a, d, "zarpazo", ea, ed)
	ok(ea["ataque"] == 1 and ed["ataque"] == 0 and fr == ["¡El ataque de Crotora sube!"] and casi(float(con[1]) / base[1], 1.5, 0.12), "sube_ataque: mi ataque en +1 y mi Zarpazo pasa de %d a %d de máximo (x1,5)" % [base[1], con[1]])
	Alimana.aplicar_efecto("termica", {"fallo": false, "danio": 0, "eficacia": 1.0}, a, ea, ed, rng, "Crotora", "Hozón")
	var tercera_s: Array = Alimana.aplicar_efecto("termica", {"fallo": false, "danio": 0, "eficacia": 1.0}, a, ea, ed, rng, "Crotora", "Hozón")
	ok(ea["ataque"] == 2 and tercera_s == ["El ataque de Crotora ya no puede subir más."] and casi(float(Lab.rango(a, d, "zarpazo", ea, ed)[1]) / base[1], 2.0, 0.15), "tope +2: la tercera subida no sube más y lo dice (Zarpazo %d de máximo: x2)" % Lab.rango(a, d, "zarpazo", ea, ed)[1])
	ea = Alimana.estado_nuevo(); ed = Alimana.estado_nuevo()
	fr = Alimana.aplicar_efecto("caparazon", {"fallo": false, "danio": 0, "eficacia": 1.0}, a, ea, ed, rng, "Galapozo", "Hozón")
	var recibe: Array = Lab.rango(d, a, "embestida", ed, ea)
	ok(ea["defensa"] == 1 and fr == ["¡La defensa de Galapozo sube!"] and casi(float(recibe[1]) / antes_rival[1], 0.667, 0.06), "sube_defensa: mi defensa en +1 y la Embestida del rival pasa de %d a %d de máximo (x0,67)" % [antes_rival[1], recibe[1]])

	# primero
	ok(Alimana.adelanta("carrera", "zarpazo") == 1 and Alimana.adelanta("zarpazo", "tobogan") == -1 and Alimana.adelanta("carrera", "madriguera") == 0 and Alimana.adelanta("zarpazo", "mordisco") == 0, "primero: Carrera va antes que Zarpazo; si lo usan las dos (o ninguna), decide la velocidad")

	# cura_mitad
	ea = Alimana.estado_nuevo(); ed = Alimana.estado_nuevo()
	var n := Alimana.crear("nutrio", 20)
	n["vida"] = 10
	fr = Alimana.aplicar_efecto("cangrejo", {"fallo": false, "danio": 23, "eficacia": 1.0}, n, ea, ed, rng, "Nutrío", "Hozón")
	var curada: int = n["vida"]
	n["vida"] = Alimana.vida_max(n) - 3
	var fr2: Array = Alimana.aplicar_efecto("cangrejo", {"fallo": false, "danio": 40, "eficacia": 1.0}, n, ea, ed, rng, "Nutrío", "Hozón")
	ok(curada == 21 and fr == ["Nutrío recupera 11 de vida."] and n["vida"] == Alimana.vida_max(n) and fr2 == ["Nutrío recupera 3 de vida."], "cura_mitad: con 23 de daño recupera 11 (de 10 a 21 de vida) y nunca pasa de su vida máxima")

	# aturde: 3 de cada 10
	var aturde := _prob(5000, func():
		var e2 := Alimana.estado_nuevo()
		Alimana.aplicar_efecto("emboscada", {"fallo": false, "danio": 30, "eficacia": 1.0}, a, Alimana.estado_nuevo(), e2, rng, "Lincandela", "Hozón")
		return e2["aturdida"])
	ok(casi(aturde, 0.3, 0.03), "aturde: Emboscada candente deja aturdido al rival el %d %% de las veces (3 de cada 10)" % int(round(aturde * 100)))
	var fallado: Array = Alimana.aplicar_efecto("bufido", {"fallo": true, "danio": 0, "eficacia": 1.0}, a, ea, ed, rng, "Ocelín", "Hozón")
	ok(fallado.is_empty() and ed["ataque"] == 0, "un ataque que falla no deja efecto")

	# Fuerza 0: nunca quita vida ni falla «por daño»; sí falla por puntería.
	var con_danio := 0
	var fallos0 := 0
	for id in Datos.ataques:
		if int(Datos.ataques[id]["potencia"]) != 0:
			continue
		for i in 200:
			var g0 := Alimana.golpe(a, d, id, rng)
			con_danio += int(g0["danio"])
			fallos0 += 1 if g0["fallo"] else 0
	var e_ciego := {"ataque": 0, "defensa": 0, "precision": -2, "aturdida": false}
	var falla_ciego := _prob(4000, func(): return Alimana.golpe(a, d, "bufido", rng, e_ciego, {})["fallo"])
	ok(con_danio == 0 and fallos0 == 0 and casi(falla_ciego, 0.5, 0.04), "fuerza 0: los ataques de solo efecto no quitan vida y con puntería 100 no fallan; con la puntería a -2 fallan el %d %%" % int(round(falla_ciego * 100)))

# ---------------------------------------------------------------- la máquina

func _maquina() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var r := Alimana.crear("hozon", 13)
	r["ataques"] = ["embestida", "revolcadero"]
	var suyo := Alimana.estado_nuevo()
	var mio := Alimana.estado_nuevo()
	var ultimo := ""
	var seguidos := 0
	var usos := 0
	var al_tope := 0
	for i in 400:
		var id := Alimana.ataque_de_maquina(r, suyo, mio, ultimo, rng)
		if id == "revolcadero":
			usos += 1
			if ultimo == "revolcadero":
				seguidos += 1
			if suyo["defensa"] >= 2:
				al_tope += 1
			Alimana.aplicar_efecto(id, {"fallo": false, "danio": 0, "eficacia": 1.0}, r, suyo, mio, rng, "Hozón", "X")
		ultimo = id
	ok(usos == 2 and seguidos == 0 and al_tope == 0 and suyo["defensa"] == 2, "el rival usa Revolcadero hasta el tope (2 veces en 400 turnos), nunca dos turnos seguidos y nunca con la defensa ya al tope")
	# Bajadas al rival: lo mismo; y si el jugador cambia de alimaña (estado nuevo), puede volver a usarla.
	var g := Alimana.crear("granduque", 8)
	suyo = Alimana.estado_nuevo(); mio = Alimana.estado_nuevo(); ultimo = ""
	usos = 0
	for i in 300:
		var id := Alimana.ataque_de_maquina(g, suyo, mio, ultimo, rng)
		if id == "ululato":
			usos += 1
			Alimana.aplicar_efecto(id, {"fallo": false, "danio": 0, "eficacia": 1.0}, g, suyo, mio, rng, "Granduque", "X")
		ultimo = id
	ok(g["ataques"].has("ululato") and usos == 2 and mio["ataque"] == -2, "el Granduque de la cetrera (nivel 8) usa Ululato dos veces como mucho contra la misma alimaña")
	var solo_estado := Alimana.crear("hozon", 5)
	solo_estado["ataques"] = ["revolcadero"]
	ok(Alimana.ataque_de_maquina(solo_estado, {"ataque": 0, "defensa": 2, "precision": 0, "aturdida": false}, mio, "revolcadero", rng) == "revolcadero", "si solo tuviera ataques de efecto, usa uno (no se queda sin ataque)")

# ---------------------------------------------------------------- evoluciones

func _evoluciones() -> void:
	var cadenas := [["pincelin", "pardillama", 14], ["pardillama", "lincandela", 28], ["chapotin", "nutrio", 14], ["nutrio", "lutragua", 28], ["ocelin", "jaralagarto", 14], ["jaralagarto", "dragojara", 28],
		["rayon", "hozon", 14], ["hozon", "navajero", 28], ["gabatin", "vareton", 10], ["vareton", "berreon", 22], ["crotorin", "crotora", 12], ["perdigon", "patirroja", 9], ["rastrojin", "barbona", 18], ["cuchareta", "saltacola", 5], ["saltacola", "charquera", 10], ["corcinin", "corzuelo", 10], ["corzuelo", "ladracorzo", 22], ["branquilla", "salamandrin", 10], ["salamandrin", "fuegandra", 22], ["procesiona", "capullona", 8], ["capullona", "pinomota", 16], ["gusarron", "cornucapa", 12], ["cornucapa", "cornudin", 24], ["ululin", "granduque", 18]]
	var mal: Array = []
	for c in cadenas:
		var antes := Alimana.crear(c[0], c[2] - 2)
		Alimana.ganar_exp(antes, Alimana.exp_para_subir(c[2] - 2))
		var justo := Alimana.crear(c[0], c[2] - 1)
		var ev: Array = Alimana.ganar_exp(justo, Alimana.exp_para_subir(c[2] - 1))
		if antes["especie"] != c[0] or justo["especie"] != c[1] or justo["nivel"] != c[2] or not ev.any(func(e): return e["tipo"] == "etapa") or justo["vida"] != Alimana.vida_max(justo):
			mal.append(c)
	ok(mal.is_empty(), "las 24 evoluciones cambian justo a su nivel (iniciales 14 y 28; Rayón 14, Hozón 28; Gabatín 10, Varetón 22; Crotorín 12; Perdigón 9; Rastrojín 18; Ululín 18; y las cinco familias de tres formas de la revisión biológica) %s" % str(mal))
	var finales: Array = []
	for id in ["lincandela", "lutragua", "dragojara", "navajero", "berreon", "crotora", "patirroja", "barbona", "charquera", "granduque"]:
		if str(Datos.alimanas[id]["evoluciona_a"]) != "":
			finales.append(id)
	ok(finales.is_empty(), "las formas finales no cambian más")
	var c7 := Alimana.crear("cuchareta", 4)
	Alimana.ganar_exp(c7, Alimana.exp_para_subir(4))
	ok(c7["especie"] == "saltacola" and c7["ataques"] == ["chapuzon", "embestida", "lenguetazo"], "Cuchareta aprende Lengüetazo justo al hacerse Saltacola (nivel 5)")
	# Sin elegir (rivales y llamadas de siempre): el quinto echa al más antiguo, como antes.
	var gz := Alimana.crear("gazapin", 14)
	var ev2: Array = Alimana.ganar_exp(gz, Alimana.exp_para_subir(14))
	ok(gz["ataques"] == ["carrera", "escarbar", "madriguera", "mordisco"] and ev2.any(func(e): return e["tipo"] == "ataque"), "sin jugador que elija, el quinto ataque echa al más antiguo, como antes")
	ok(Alimana.crear("gazapin", 30)["ataques"].size() == 4 and Alimana.crear("hozon", 10)["ataques"] == ["embestida", "carrera", "hozada", "polvareda"], "un rival creado a un nivel lleva los cuatro últimos de su lista (Barrigón 10: Embestida, Carrera, Hozada, Polvareda)")

# ---------------------------------------------------------------- combate entre amigos (solo las cuentas del anfitrión)

func _red() -> void:
	var c = CombateRed.new()   # sin meterlo en el árbol: solo se usa su cuenta de la ronda
	c.mi_equipo = [Alimana.crear("galapozo", 12)]   # lenta
	c.su_equipo = [Alimana.crear("gazapin", 12)]    # rápida
	c.mi_equipo[0]["ataques"] = ["carrera", "caparazon", "embestida"]
	var semilla: int = Partida.rng.seed
	Partida.rng.seed = 3
	var r1: Dictionary = c._resolver({"tipo": "ataque", "id": "carrera"}, {"tipo": "ataque", "id": "embestida"})
	var textos: Array = []
	for e in r1["ev"]:
		textos.append(str(e["t"]))
	var primero_yo: bool = not textos.is_empty() and textos[0].begins_with("Galapozo")
	var r2: Dictionary = c._resolver({"tipo": "ataque", "id": "caparazon"}, {"tipo": "ataque", "id": "embestida"})
	var textos2: Array = []
	for e in r2["ev"]:
		textos2.append(str(e["t"]))
	var vida_antes: int = c.su_equipo[0]["vida"]
	var r3: Dictionary = c._resolver({"tipo": "ataque", "id": "no_existe"}, {"tipo": "cambio", "i": 0})
	Partida.rng.seed = semilla
	ok(primero_yo and c.est["a"]["defensa"] == 1 and textos2.any(func(t): return str(t).contains("¡La defensa de Galapozo de")) and not textos2.any(func(t): return str(t).contains("mucho daño")) and r3.has("ev"), "combate entre amigos: el anfitrión aplica «golpea antes» y las subidas, un ataque de solo efecto no quita vida y un ataque desconocido no rompe la ronda")
	ok(c.su_equipo[0]["vida"] <= vida_antes, "(la ronda con un ataque que no existe usa el primero de la alimaña)")
	c.free()

# ---------------------------------------------------------------- combates de verdad

func _efecto_en_combate() -> void:
	var marca := vistos.size()
	estados_vistos.clear()
	var yo := solo("ocelin", 14, ["zarpazo", "hojarasca", "bufido", "jara_pringosa"])
	var claves_antes: Array = yo.keys()
	claves_antes.sort()
	fotos["¡El ataque de Hozón salvaje baja!"] = "1_efecto_en_combate"
	var res: String = await combate(Alimana.crear("hozon", 6), true, con_ataque(["bufido", "bufido", "bufido", "hojarasca"]))
	var claves: Array = yo.keys()
	claves.sort()
	var bajadas: Array = []
	for e in estados_vistos:
		bajadas.append(int(e["rival"]["ataque"]))
	ok(res == "victoria" and dicho("Ocelín usa Bufido.", marca) and cuantas("¡El ataque de Hozón salvaje baja!", marca) == 2 and dicho("El ataque de Hozón salvaje ya no puede bajar más.", marca), "en combate, Bufido baja el ataque del rival dos veces y a la tercera dice que no puede bajar más (%s)" % res)
	ok(bajadas.slice(0, 4) == [0, -1, -2, -2], "el combate lleva la cuenta: ataque del rival 0, -1, -2 y se queda en -2 (%s)" % str(bajadas))
	ok(claves == claves_antes and not JSON.stringify(Partida.datos).contains("aturdida"), "al acabar no queda nada de las subidas y bajadas en la alimaña ni en la partida")
	# Otro combate con la misma alimaña: empieza de cero.
	estados_vistos.clear()
	await combate(Alimana.crear("hozon", 4), true, con_ataque(["hojarasca"]))
	ok(not estados_vistos.is_empty() and estados_vistos[0]["rival"]["ataque"] == 0 and estados_vistos[0]["mia"]["defensa"] == 0, "el combate siguiente empieza sin subidas ni bajadas")

func _rival_y_tope() -> void:
	var marca := vistos.size()
	estados_vistos.clear()
	solo("galapozo", 30, ["caparazon", "mordisco"])
	var rival := Alimana.crear("hozon", 5)
	rival["ataques"] = ["revolcadero", "embestida"]
	var plan: Array = []
	for i in 14:
		plan.append("caparazon")
	plan.append("mordisco")
	var res: String = await combate(rival, false, con_ataque(plan))
	var seguidas := false
	var antes_rev := false
	for k in range(marca, vistos.size()):
		var s := str(vistos[k])
		if s.begins_with("Hozón usa "):
			var es := s.contains("Revolcadero")
			seguidas = seguidas or (es and antes_rev)
			antes_rev = es
	var usos := cuantas("Hozón usa Revolcadero.", marca)
	ok(res == "victoria" and usos >= 1 and usos <= 2 and not seguidas and cuantas("Hozón usa Embestida.", marca) >= 12, "en 15 turnos el rival usa Revolcadero %d veces (tope 2), nunca seguidas, y el resto ataca (%d Embestidas)" % [usos, cuantas("Hozón usa Embestida.", marca)])
	ok(cuantas("¡La defensa de Galapozo sube!", marca) == 2 and dicho("La defensa de Galapozo ya no puede subir más.", marca), "mi Caparazón sube la defensa dos veces y a la tercera dice que ya no puede subir más")
	var tope_ok := true
	for e in estados_vistos:
		for lado in ["mia", "rival"]:
			for q in ["ataque", "defensa", "precision"]:
				tope_ok = tope_ok and absi(int(e[lado][q])) <= 2
	ok(tope_ok, "ninguna subida ni bajada pasa de ±2 en todo el combate")
	# Al cambiar de alimaña, las de la que se va se borran.
	estados_vistos.clear()
	solo("galapozo", 30, ["caparazon", "mordisco"])
	Partida.datos["equipo"].append(Alimana.crear("orejarroja", 30))
	var paso := {"k": 0}
	var decide := func(c, t) -> int:
		if str(t.opciones[0]) == "Luchar":
			paso["k"] += 1
			return 3 if paso["k"] == 2 else 0
		if str(t.extra.get("estilo", "")) == "ataques":
			var ids: Array = t.extra["ids"]
			return ids.find("caparazon") if paso["k"] == 1 else ids.find("mordisco")
		return 0
	var rival2 := Alimana.crear("hozon", 5)
	rival2["ataques"] = ["embestida"]
	var hecho := [false]
	var f := func(): await combate(rival2, false, decide); hecho[0] = true
	f.call()
	for i in 4000:
		await cuadros(1)
		var t = arriba()
		if t != null and t.get("modo") != null:   # pantalla del equipo: se elige la segunda
			t.sel = 1
			P.pulsar("aceptar")
		if hecho[0]:
			break
	ok(estados_vistos.size() >= 3 and estados_vistos[1]["mia"]["defensa"] == 1 and estados_vistos[2]["mia"]["defensa"] == 0, "al cambiar de alimaña se borran las subidas de la que se va (defensa +1 y, tras el cambio, 0)")

func _primero_y_aturde() -> void:
	# Mi Galapozo (lento) con Carrera contra una Uñiblanca (rápida): mi golpe sale antes.
	var marca := vistos.size()
	solo("galapozo", 20, ["carrera"])
	var rival := Alimana.crear("uniblanca", 20)
	rival["ataques"] = ["picotazo"]
	rival["vida"] = 400   # aguanta varias rondas (solo en esta prueba)
	var rondas := {"k": 0}
	var decide := func(c, t) -> int:
		if str(t.opciones[0]) == "Luchar":
			rondas["k"] += 1
			if rondas["k"] > 3:
				c.rival["vida"] = 1
		return 0
	await combate(rival, false, decide)
	var orden: Array = []
	for k in range(marca, vistos.size()):
		var s := str(vistos[k])
		if s.contains(" usa "):
			orden.append("yo" if s.begins_with("Galapozo") else "rival")
	ok(Alimana.valor(Alimana.crear("galapozo", 20), "velocidad") < Alimana.valor(Alimana.crear("uniblanca", 20), "velocidad") and orden.slice(0, 6) == ["yo", "rival", "yo", "rival", "yo", "rival"] and dicho("¡Galapozo se adelanta!", marca), "primero: mi Galapozo, más lento, golpea antes con Carrera en todas las rondas y el combate lo avisa")
	# Sin Carrera, la rápida va antes (como siempre).
	marca = vistos.size()
	solo("galapozo", 20, ["embestida"])
	var rival2 := Alimana.crear("uniblanca", 20)
	rival2["ataques"] = ["picotazo"]
	rival2["vida"] = 1
	await combate(rival2, false, con_ataque(["embestida"]))
	var primera := ""
	for k in range(marca, vistos.size()):
		if str(vistos[k]).contains(" usa ") and primera == "":
			primera = str(vistos[k])
	ok(primera.begins_with("Uñiblanca"), "sin ataque que golpee antes, va primero la más rápida («%s»)" % primera)
	# Aturde: con la probabilidad puesta a 1 (solo aquí), el rival pierde su turno.
	marca = vistos.size()
	var guardada = Datos.config["efectos"]["prob_aturde"]
	Datos.config["efectos"]["prob_aturde"] = 1.0
	var yo := solo("rabonegro", 30, ["mata_viboras"])
	var rival3 := Alimana.crear("galapozo", 12)
	rival3["ataques"] = ["embestida"]
	rival3["vida"] = 400
	var vueltas := {"k": 0}
	var decide3 := func(c, t) -> int:
		if str(t.opciones[0]) == "Luchar":
			vueltas["k"] += 1
			if vueltas["k"] > 3:
				c.rival["vida"] = 1
		return 0
	var res: String = await combate(rival3, false, decide3)
	Datos.config["efectos"]["prob_aturde"] = guardada
	var aciertos := cuantas("¡Galapozo queda aturdida!", marca)
	# Solo ataca en las rondas en que mi golpe falló (puntería 90): cada vez que quedó aturdido, perdió el turno.
	var pierde := cuantas("Galapozo está aturdida y pierde el turno.", marca)
	var ataca := cuantas("Galapozo usa Embestida.", marca)
	ok(res == "victoria" and aciertos >= 1 and pierde >= 1 and pierde >= aciertos - 1 and ataca <= cuantas("¡Falla!", marca) and yo["vida"] > 0, "aturde: el rival aturdido pierde el turno y lo dice (%d veces aturdido, %d turnos perdidos, %d ataques suyos tras fallar yo)" % [aciertos, pierde, ataca])
	# Cura en combate
	marca = vistos.size()
	var nut := solo("nutrio", 25, ["cangrejo"])
	nut["vida"] = 20
	var rival4 := Alimana.crear("hozon", 10)
	rival4["ataques"] = ["embestida"]
	rival4["vida"] = 400
	var v := {"k": 0, "vida": []}
	var decide4 := func(c, t) -> int:
		if str(t.opciones[0]) == "Luchar":
			v["k"] += 1
			if v["k"] > 1:
				c.rival["vida"] = 1
		return 0
	await combate(rival4, false, decide4)
	ok(dicho("Nutrío recupera ", marca), "cura_mitad en combate: «%s»" % str(vistos.filter(func(t): return str(t).contains("recupera")).back()))

func _quinto_ataque() -> void:
	# Gazapín a un punto del nivel 15, con cuatro ataques: al subir quiere aprender Mordisco.
	var prepara := func() -> Dictionary:
		var g := solo("gazapin", 14)
		g["exp"] = Alimana.exp_para_subir(14) - 1
		return g
	var rival := func() -> Dictionary:
		var r := Alimana.crear("cuchareta", 2)
		r["vida"] = 1
		return r
	# a) olvidar uno (el segundo)
	var marca := vistos.size()
	var g: Dictionary = prepara.call()
	ok(g["ataques"] == ["embestida", "carrera", "escarbar", "madriguera"], "Gazapín de nivel 14 sabe cuatro ataques")
	var vista := {"ops": [], "pregunta": "", "extra": {}}
	var decide := func(c, t) -> int:
		if str(t.opciones[0]) == "Luchar":
			return 0
		if t.extra.has("aprender"):
			vista["ops"] = t.opciones.duplicate()
			vista["pregunta"] = str(t.paginas[0])
			vista["extra"] = t.extra
			return 1
		return 0
	foto_lista = "2_elegir_quinto_ataque"
	var res: String = await combate(rival.call(), true, decide)
	ok(res == "victoria" and g["nivel"] == 15 and dicho("¡Gazapín quiere aprender Mordisco!\nNeutro · fuerza 50.", marca) and dicho("Pero ya sabe cuatro ataques.", marca), "al subir al 15 con cuatro ataques, el juego avisa de que quiere aprender Mordisco y dice qué es")
	ok(vista["ops"].size() == 5 and str(vista["ops"][4]) == "No aprender Mordisco" and str(vista["ops"][1]).begins_with("Carrera") and vista["pregunta"] == "¿Qué ataque olvida Gazapín?" and vista["extra"]["olvidar"] == ["embestida", "carrera", "escarbar", "madriguera"], "deja elegir entre sus cuatro ataques y «No aprender Mordisco»: %s" % str(vista["ops"]))
	ok(g["ataques"] == ["embestida", "mordisco", "escarbar", "madriguera"] and dicho("Gazapín olvida Carrera y aprende Mordisco.", marca), "al elegir Carrera, la olvida y Mordisco ocupa su sitio: %s" % str(g["ataques"]))
	var cabe := true
	for o in vista["ops"]:
		cabe = cabe and UI.ancho_texto(str(o), 28) <= 418.0
	ok(cabe and vista["ops"].size() <= Dialogo.FILAS_REJILLA * 2, "las cinco opciones caben en la caja de texto de siempre (dos columnas de 448) y en el panel del móvil")
	# b) no aprender
	marca = vistos.size()
	g = prepara.call()
	var confirma := {"visto": false}
	var decide_no := func(c, t) -> int:
		if str(t.opciones[0]) == "Luchar":
			return 0
		if t.extra.has("aprender"):
			return 4
		if t.extra.has("confirma"):
			confirma["visto"] = true
			return 0
		return 0
	await combate(rival.call(), true, decide_no)
	ok(confirma["visto"] and g["ataques"] == ["embestida", "carrera", "escarbar", "madriguera"] and dicho("Gazapín no aprende Mordisco.", marca), "al elegir «No aprender» (y confirmarlo) se queda con sus cuatro ataques")
	# c) arrepentirse: «No aprender», «No, vuelvo a elegir», y olvidar el primero
	marca = vistos.size()
	g = prepara.call()
	var veces := {"k": 0}
	var decide_c := func(c, t) -> int:
		if str(t.opciones[0]) == "Luchar":
			return 0
		if t.extra.has("aprender"):
			veces["k"] += 1
			return 4 if veces["k"] == 1 else 0
		if t.extra.has("confirma"):
			return 1
		return 0
	await combate(rival.call(), true, decide_c)
	ok(veces["k"] == 2 and g["ataques"] == ["mordisco", "carrera", "escarbar", "madriguera"], "si se arrepiente de no aprender, vuelve a la lista y puede olvidar otro: %s" % str(g["ataques"]))
	# d) con hueco, aprende sin preguntar (como siempre)
	marca = vistos.size()
	var gal := solo("galapozo", 11)
	gal["exp"] = Alimana.exp_para_subir(11) - 1
	var preguntado := {"si": false}
	var decide_d := func(c, t) -> int:
		if t.extra.has("aprender"):
			preguntado["si"] = true
		return 0
	await combate(rival.call(), true, decide_d)
	ok(not preguntado["si"] and gal["ataques"] == ["embestida", "chapuzon", "caparazon", "mordisco"] and dicho("¡Galapozo aprende Mordisco!", marca), "con menos de cuatro ataques aprende el nuevo sin preguntar")

func _evolucion_en_combate() -> void:
	var marca := vistos.size()
	var c := solo("cuchareta", 4)
	c["exp"] = Alimana.exp_para_subir(4) - 1
	Partida.poner_bandera("cuaderno")
	var rival := Alimana.crear("gabatin", 3)
	fotos["¡Ha salido Gabatín!"] = "5_nueva_en_combate"
	fotos["Ahora es Saltacola."] = "3_evolucion_nueva"
	var bajo := {"hecho": false}
	var decide := func(cc, t) -> int:
		if str(t.opciones[0]) == "Luchar" and not bajo["hecho"]:
			bajo["hecho"] = true
			cc.rival["vida"] = 1
		return 0
	var res: String = await combate(rival, true, decide)
	ok(res == "victoria" and c["especie"] == "saltacola" and dicho("¡Cuchareta ha crecido!", marca) and dicho("Ahora es Saltacola.", marca) and dicho("¡Cuchareta aprende Lengüetazo!", marca) and str(Partida.datos["cuaderno"].get("saltacola", "")) == "capturada", "una Cuchareta que llega al 5 en combate crece a Saltacola, aprende Lengüetazo y queda en el Cuaderno")
	# Inicial al 14, con el quinto ataque por medio: primero se pregunta (con su nombre de entonces) y después crece.
	marca = vistos.size()
	var p := solo("pincelin", 14, ["zarpazo", "chispa", "acecho", "mirada_ambar"])
	p["especie"] = "pincelin"
	p["exp"] = Alimana.exp_para_subir(14) - 1
	p["sabe_hasta"] = 14
	# (un Pincelín de nivel 14 que no ha crecido: así queda una partida guardada con los niveles de antes)
	var r2 := Alimana.crear("cuchareta", 2)
	r2["vida"] = 1
	var decide2 := func(cc, t) -> int:
		if t.extra.has("aprender"):
			return 0
		return 0
	await combate(r2, true, decide2)
	var k_pregunta := -1
	var k_crece := -1
	for k in range(marca, vistos.size()):
		if str(vistos[k]).begins_with("¡Pincelín quiere aprender Marca de territorio!"):
			k_pregunta = k
		if str(vistos[k]) == "¡Pincelín ha crecido!":
			k_crece = k
	ok(p["especie"] == "pardillama" and p["nivel"] == 15 and k_pregunta >= 0 and k_crece > k_pregunta and p["ataques"] == ["marca_territorio", "chispa", "acecho", "mirada_ambar"], "un Pincelín guardado en el 14 crece a Pardillama al subir al 15, y el ataque nuevo se pregunta antes con su nombre de entonces")

func _partida_antigua() -> void:
	# Una partida como las de antes del cambio: ataques de la tabla vieja, sin «sabe_hasta», especies cuya evolución cambia.
	var vieja := {
		"version": 1, "nombre": "Viajero", "mapa": "vegas", "x": 9, "y": 3, "dir": "abajo",
		"equipo": [
			{"especie": "pincelin", "mote": "", "nivel": 15, "exp": 684, "vida": 40, "ataques": ["zarpazo", "chispa", "mirada_ambar"]},
			{"especie": "hozon", "mote": "Gordo", "nivel": 21, "exp": 0, "vida": 50, "ataques": ["embestida", "hozada", "polvareda", "cornada"]},
			{"especie": "rayon", "mote": "", "nivel": 12, "exp": 0, "vida": 30, "ataques": ["embestida", "hozada", "polvareda"]},
			{"especie": "patirroja", "mote": "", "nivel": 9, "exp": 0, "vida": 30, "ataques": ["picotazo", "hozada"]},
			{"especie": "berreon", "mote": "", "nivel": 8, "exp": 0, "vida": 65, "ataques": ["embestida", "hojarasca"]},
			{"especie": "pardillama", "mote": "", "nivel": 30, "exp": 0, "vida": 90, "ataques": ["chispa", "mirada_ambar", "mordisco"]},
		],
		"caja": [{"especie": "bueyerita", "mote": "", "nivel": 16, "exp": 0, "vida": 40, "ataques": ["picotazo", "aleteo", "hozada"]}],
		"cuaderno": {"pincelin": "capturada"}, "banderas": {"inicial_elegido": true, "cuaderno": true}, "misiones": {"cuaderno_dra_blanco": "hecha"},
		"visitados": {"badajoz": true}, "objetos": {"red": 3, "unguento": 2, "perras": 40}, "atajo": "", "corriendo": false, "guia": true, "pasos": 100,
	}
	var ruta := "res://pruebas/_tmp/progresion_antigua.json"
	var f := FileAccess.open(ruta, FileAccess.WRITE)
	f.store_string(JSON.stringify(vieja, "\t"))
	f.close()
	var ruta_real: String = Partida.ruta_guardado
	Partida.ruta_guardado = ProjectSettings.globalize_path(ruta)
	var cargada: bool = Partida.cargar()
	var eq: Array = Partida.datos["equipo"]
	ok(cargada and eq.size() == 6 and Partida.datos["caja"].size() == 1, "una partida guardada antes del cambio se carga entera (6 en el equipo y 1 en el arca)")
	ok(eq[1]["ataques"] == ["embestida", "hozada", "polvareda", "cornada"] and eq[3]["ataques"] == ["picotazo", "hozada"] and Partida.datos["caja"][0]["ataques"] == ["picotazo", "aleteo", "hozada"] and eq[1]["mote"] == "Gordo", "conservan sus ataques de antes aunque su especie ya no los aprenda (Hozón con Cornada, Patirroja y Bueyerita con Hozada)")
	ok(eq[0]["especie"] == "pincelin" and eq[5]["especie"] == "pardillama" and eq[1]["especie"] == "hozon" and eq[3]["especie"] == "patirroja", "nadie cambia de especie al cargar (Pincelín 15, Pardillama 30, Hozón 21 y Patirroja 9 siguen siéndolo)")
	ok(eq[4]["vida"] == 65 and Alimana.vida_max(eq[4]) == 76, "el Berreón guardado tiene ahora más vida máxima (76) y conserva la que tenía (65)")
	# Combate con la partida antigua: el Pincelín de nivel 15 sube al 16.
	var marca := vistos.size()
	var r := Alimana.crear("cuchareta", 2)
	r["vida"] = 1
	var ofrecidos: Array = []
	var decide := func(c, t) -> int:
		if t.extra.has("aprender"):
			ofrecidos.append(str(t.extra["aprender"]))
			return 0
		return 0
	eq[0]["exp"] = Alimana.exp_para_subir(15) - 1
	var res: String = await combate(r, true, decide)
	ok(res == "victoria" and eq[0]["nivel"] == 16 and eq[0]["especie"] == "pardillama", "combate con la partida antigua: gana, y el Pincelín que estaba en el 15 crece a Pardillama al subir al 16 (%s)" % res)
	ok(dicho("aprende Acecho!", marca) and ofrecidos == ["marca_territorio"] and eq[0]["ataques"].has("acecho") and eq[0]["ataques"].has("marca_territorio"), "y repasa los ataques nuevos de niveles que ya había pasado: aprende Acecho (hueco libre) y le ofrecen Marca de territorio %s" % str(eq[0]["ataques"]))
	# El Hozón de nivel 21 no crece hasta el 28; un Hozón que ya pasaba del 28 crece al subir un nivel.
	var h: Dictionary = eq[1]
	Alimana.ganar_exp(h, Alimana.exp_para_subir(21))
	var viejo := {"especie": "hozon", "mote": "", "nivel": 31, "exp": 0, "vida": 100, "ataques": ["embestida", "hozada", "polvareda", "cornada"]}
	viejo = Partida.sanear(viejo)
	Alimana.ganar_exp(viejo, Alimana.exp_para_subir(31))
	ok(h["especie"] == "hozon" and h["nivel"] == 22 and viejo["especie"] == "navajero" and viejo["nivel"] == 32, "un Hozón guardado sigue siendo Hozón hasta el 28; uno que ya pasaba del 28 se hace Navajero al subir un nivel")
	var pard: Dictionary = eq[5]
	Alimana.ganar_exp(pard, Alimana.exp_para_subir(30))
	ok(pard["especie"] == "lincandela" and pard["nivel"] == 31, "una Pardillama guardada en el 30 (antes crecía al 32) crece a Lincandela al subir al 31")
	# Guardar y volver a cargar con el formato nuevo.
	ok(Partida.guardar() and Partida.cargar() and int(Partida.datos["equipo"][0]["sabe_hasta"]) == 16 and Partida.datos["equipo"][0]["ataques"].has("marca_territorio") and int(Partida.datos["caja"][0]["sabe_hasta"]) == 0, "se guarda y se vuelve a cargar: lo aprendido queda, y lo que no ha subido de nivel sigue pendiente de repasar")
	var d2 := Partida.datos.duplicate(true)
	ok(not JSON.stringify(d2).contains("aturdida") and not JSON.stringify(d2).contains("\"precision\""), "en el guardado no hay rastro de subidas ni bajadas de combate")
	Partida.ruta_guardado = ruta_real
