extends Node
## Misiones: se leen de datos/misiones.json, que sale de las fichas de la carpeta MISIONES/
## (python3 herramientas/misiones.py aplicar). Aquí no hay ninguna misión escrita: solo las reglas.
##
## Tipos: capturar (tener capturada una alimaña y volver a quien la dio), vencer (ganar un combate fijo del mapa
## y volver), hablar (ir a ver a alguien), llevar (lo mismo, con un objeto que se entrega), llegar (pisar un sitio),
## prueba (cumplir una prueba del mapa) y recoger (reunir cosas de misión del mapa y volver).
## Con «vuelve: si», en hablar y llevar hay que volver después a quien dio la misión.
## «De frente»: quien da la misión es el propio combate (vencer) o la propia prueba; entonces no hay que volver:
## empieza al topárselo y se cumple sola al ganarle o al cumplir la prueba. Con «sola: si» también se cumple sola.
## El progreso va en la partida: Partida.datos["misiones"] = {id: "activa" | "vuelta" | "hecha"}.

const NOMBRES := {"tomillo": ["ramo de tomillo", "ramos de tomillo"], "romero": ["ramo de romero", "ramos de romero"], "poleo": ["ramo de poleo", "ramos de poleo"], "cantueso": ["ramo de cantueso", "ramos de cantueso"], "bellota": ["bellota", "bellotas"], "madrono": ["madroño", "madroños"], "miel": ["tarro de miel de la Maruja", "tarros de miel de la Maruja"], "perrunilla": ["perrunilla", "perrunillas"], "red": ["red de esparto", "redes de esparto"], "red_fina": ["red fina", "redes finas"], "unguento": ["ungüento", "ungüentos"], "caldo": ["caldo de la abuela", "caldos de la abuela"], "cuerda_huida": ["cuerda de huida", "cuerdas de huida"], "perras": ["perra", "perras"]}

var _historia: Array = []
var _historia_de: Array = []
var _historia_n := -1

## Las misiones de la historia, en su orden. Las secundarias («secundaria: si» en la ficha) no están aquí: van aparte,
## no cuentan en el total ni mueven el aviso de misión ni la marca del mapa de la región.
func lista() -> Array:
	if not is_same(_historia_de, Datos.misiones) or _historia_n != Datos.misiones.size():
		_historia_de = Datos.misiones
		_historia_n = Datos.misiones.size()
		_historia = Datos.misiones.filter(func(m): return not bool(m.get("secundaria", false)))
	return _historia

## Todas: las de la historia y las secundarias. Para hablar con la gente, los avisos amarillos y el diario.
func todas() -> Array:
	return Datos.misiones

func secundarias() -> Array:
	return Datos.misiones.filter(func(m): return bool(m.get("secundaria", false)))

func estado(id: String) -> String:
	var m = Partida.datos.get("misiones", {})
	return str(m.get(id, "")) if typeof(m) == TYPE_DICTIONARY else ""

func _poner(id: String, e: String) -> void:
	if typeof(Partida.datos.get("misiones")) != TYPE_DICTIONARY:
		Partida.datos["misiones"] = {}
	Partida.datos["misiones"][id] = e

func disponible(m: Dictionary) -> bool:
	if estado(m["id"]) != "" or not Partida.bandera("inicial_elegido"):
		return false
	if str(m.get("necesita_bandera", "")) != "" and not Partida.bandera(str(m["necesita_bandera"])):
		return false  # «necesita_bandera» en la ficha: no se ofrece hasta que esa marca esté puesta
	if str(m.get("caduca_bandera", "")) != "" and Partida.bandera(str(m["caduca_bandera"])):
		return false  # «caduca_bandera» (15-12): ya no se ofrece si esa marca está puesta (la lata de Lucio, a quien ya ganó a Herminia)
	var antes := str(m.get("despues_de", ""))
	return antes == "" or (estado(antes) == "hecha" and Tiempo.pasados("mis_" + antes) >= espera_de(m))

func _por_id(id: String) -> Dictionary:
	for m in todas():
		if str(m["id"]) == id:
			return m
	return {}

## Pasos que hay que andar desde que se cumplió la anterior para que esta se ofrezca (D-POKEHISPANIA-TIEMPO-POR-PASOS).
## «espera_pasos» en la ficha; si no lo trae, 150 (datos/tiempo.json) entre dos secundarias seguidas y 0 en la historia.
func espera_de(m: Dictionary) -> int:
	if m.has("espera_pasos"):
		return int(m["espera_pasos"])
	var antes := str(m.get("despues_de", ""))
	if antes == "" or not bool(m.get("secundaria", false)) or not bool(_por_id(antes).get("secundaria", false)):
		return 0
	return Tiempo.numero("espera_secundarias", 150)

## ¿Está esta misión esperando a que pase el tiempo? (lo demás ya se cumple: solo faltan pasos)
func en_espera(m: Dictionary) -> bool:
	if estado(m["id"]) != "" or not Partida.bandera("inicial_elegido"):
		return false
	if str(m.get("necesita_bandera", "")) != "" and not Partida.bandera(str(m["necesita_bandera"])):
		return false
	var antes := str(m.get("despues_de", ""))
	return antes != "" and estado(antes) == "hecha" and Tiempo.pasados("mis_" + antes) < espera_de(m)

## Lo que dice quien da la misión mientras se recarga: «texto_espera» de la ficha o la frase genérica.
func texto_espera(m: Dictionary) -> String:
	var t := str(m.get("texto_espera", ""))
	if t != "":
		return t
	var n := _persona(str(m.get("la_da", "")))
	return Tiempo.texto("texto_espera", "{quien}: Ahora mismo no tengo nada para ti. Date una vuelta y vuelve en un rato.").replace("{quien}", n.substr(0, 1).to_upper() + n.substr(1))

## Capturar: la alimaña consta como capturada en el Cuaderno. Vencer: se ha ganado ese combate fijo.
func cumplida(m: Dictionary) -> bool:
	if m["tipo"] == "capturar":
		if str(Partida.datos["cuaderno"].get(m.get("alimana", ""), "")) != "capturada":
			return false
		if bool(m.get("suelta", false)):
			# Para marcarla y soltarla hay que traerla: no vale haberla tenido y ya no tenerla.
			for sitio in ["equipo", "caja"]:
				for ind in Partida.datos[sitio]:
					if ind["especie"] == m.get("alimana", "") and not bool(ind.get("mia", false)):
						return true  # las que ya eran del jugador al empezar la misión («mia») no cuentan ni se sueltan
			return false
		return true
	if m["tipo"] == "vencer":
		return Partida.bandera("vencido_" + str(m.get("rival", "")))
	if m["tipo"] == "prueba":
		return Partida.bandera("hecha_" + str(m.get("prueba", "")))
	if m["tipo"] == "recoger":
		# Cosas de los mapas con «tipo: recoger» (la cuenta la lleva mundo.gd: cuenta_<clase>).
		# Dos formas de pedirlas: «pide» (varias clases, historia) o «cosa» y «cuantas» (secundarias).
		if str(m.get("cosa", "")) != "":
			return int(Partida.datos["banderas"].get("cuenta_" + str(m.get("cosa", "")), 0)) >= int(m.get("cuantas", 1))
		for p in m.get("pide", []):
			if int(Partida.datos["banderas"].get("cuenta_" + str(p["clase"]), 0)) < int(p["cuantos"]):
				return false
		return true
	if m["tipo"] == "hablar":
		# Hablar con quien la da, sin vuelta: empieza y se cumple en la misma conversación (la cancela del norte).
		return str(m.get("persona", "")) == str(m.get("la_da", "")) and not bool(m.get("vuelve", false))
	return false

## Quien da la misión es el propio combate o la propia prueba del mapa.
func _de_frente(m: Dictionary) -> bool:
	var quien := str(m.get("la_da", ""))
	if quien == "":
		return false
	return (m["tipo"] == "vencer" and str(m.get("rival", "")) == quien) or (m["tipo"] == "prueba" and str(m.get("prueba", "")) == quien)

## Se cumple en cuanto se logra, sin volver a nadie.
func _sola(m: Dictionary) -> bool:
	return str(m.get("la_da", "")) == "" or bool(m.get("sola", false)) or _de_frente(m)

## Tras ganar un combate fijo o cumplir una prueba del mapa: las misiones que se cumplen solas. Devuelve si ha cumplido alguna.
func al_lograr(P) -> bool:
	var hubo := false
	for m in todas():
		# Una secundaria solo se cumple sola si su ficha lo dice («sola: si», la S8); las demás siguen volviendo a quien las dio.
		var vale: bool = bool(m.get("sola", false)) if bool(m.get("secundaria", false)) else _sola(m)
		if estado(m["id"]) == "activa" and m["tipo"] in ["vencer", "prueba"] and vale and cumplida(m):
			await completar(P, m)
			hubo = true
	return hubo

## «a | b» -> ["a", "b"]. Una pantalla que empieza por «{inicial=pincelin}» solo sale a quien eligió esa inicial.
func paginas(texto: String) -> Array:
	var r: Array = []
	for trozo in texto.split("|", false):
		var t := trozo.strip_edges()
		if t.begins_with("{inicial="):
			var fin := t.find("}")
			if fin < 0 or str(Partida.datos["banderas"].get("inicial", "")) != t.substr(9, fin - 9).strip_edges():
				continue
			t = t.substr(fin + 1).strip_edges()
		if t != "":
			r.append(t)
	return r if not r.is_empty() else ["..."]

func _persona(id: String) -> String:
	return str(Datos.personas.get(id, {}).get("nombre", id))

## «a el pastor» -> «al pastor».
func _a(id: String) -> String:
	var n := _persona(id)
	return ("al " + n.substr(3)) if n.begins_with("el ") else ("a " + n)

## Una línea que dice qué hay que hacer: la de la ficha o, si no la trae, una hecha sola.
func resumen(m: Dictionary) -> String:
	if str(m.get("resumen", "")) != "":
		return str(m["resumen"])
	match str(m["tipo"]):
		"capturar":
			var quien := (" y vuelve a ver %s" % _a(m["la_da"])) if str(m.get("la_da", "")) != "" else ""
			return "Captura a %s%s." % [str(Datos.alimanas.get(m["alimana"], {}).get("nombre", m["alimana"])), quien]
		"vencer":
			var quien2 := (" y vuelve a ver %s" % _a(m["la_da"])) if str(m.get("la_da", "")) != "" else ""
			return "Vence %s%s." % [_a(m["rival"]), quien2]
		"hablar":
			return "Ve a hablar con %s." % _persona(m["persona"])
		"llevar":
			return "Lleva %s %s." % [m.get("objeto", "el encargo"), _a(m["persona"])]
		"llegar":
			return "Llega a %s." % str(Datos.mapa(m["lugar"]["mapa"]).get("nombre", m["lugar"]["mapa"]))
		"prueba":
			var D = load("res://codigo/diario.gd")
			var pr: Array = D.pide(m)
			if not pr.is_empty():
				return "Reúne %d de «%s» y llévaselo %s." % [pr[0][1], D.nombre_cosa(pr[0][0]), _a(m["prueba"])]
			return "Haz lo que te pide %s." % _persona(m["prueba"])
		"recoger":
			if str(m.get("cosa", "")) != "":
				return "Reúne lo que te han pedido (%d) y vuelve a ver %s." % [int(m.get("cuantas", 1)), _a(m["la_da"])]
			return "Reúne lo que te han pedido y vuelve a ver %s." % _a(m["la_da"])
	return ""

func _texto_recompensa(m: Dictionary) -> String:
	var trozos: Array = []
	for r in m.get("recompensa", []):
		var n := int(r["cuantos"])
		var id := str(r["objeto"])
		var nombre: String
		if NOMBRES.has(id):
			nombre = NOMBRES[id][0 if n == 1 else 1]
		else:
			nombre = str(Datos.objetos.get(id, {}).get("nombre", id)).to_lower()
		trozos.append("%d %s" % [n, nombre])
	if trozos.is_empty():
		return ""
	if trozos.size() == 1:
		return trozos[0]
	return ", ".join(trozos.slice(0, trozos.size() - 1)) + " y " + trozos.back()

## Partidas que empezaron una misión ANTES de que su ficha tuviera «bandera_inicio» (la S3 del campeón, 15-12): se
## les pone ahora, para que lo que esa bandera hace salir (sus alimañas en los Llanos) esté también para ellas.
## Lo llama mundo.gd al cargar un mapa. No cambia nada a quien ya la tenía.
func reponer_banderas_inicio() -> void:
	for m in todas():
		var b := str(m.get("bandera_inicio", ""))
		if b != "" and estado(str(m["id"])) != "" and not Partida.bandera(b):
			Partida.poner_bandera(b)

func _empezar(P, m: Dictionary) -> void:
	_poner(m["id"], "activa")
	if str(m.get("bandera_inicio", "")) != "":
		Partida.poner_bandera(str(m["bandera_inicio"]))  # marca que queda puesta ya al EMPEZAR (abre una puerta para poder cumplirla)
	if m["tipo"] == "capturar" and bool(m.get("suelta", false)):
		# Las que el jugador ya tenía son suyas: hay que capturar otra para la misión, y la que se suelta es esa.
		for sitio in ["equipo", "caja"]:
			for ind in Partida.datos[sitio]:
				if ind["especie"] == m.get("alimana", ""):
					ind["mia"] = true
	print("MISION activa ", m["id"])
	if str(m.get("fundido", "")) != "" and P.mundo != null:
		await P.mundo.fundido(str(m["fundido"]))  # «Al día siguiente»: la pantalla se va a negro antes de lo que se dice
	if str(m.get("texto_inicio", "")) != "":
		await P.decir(paginas(str(m["texto_inicio"])))
	if not (m["tipo"] == "hablar" and cumplida(m)):  # la que empieza y acaba en la misma charla no necesita ficha
		await load("res://codigo/ficha_mision.gd").ver(P, load("res://codigo/diario.gd").de_mision(m), "MISIÓN NUEVA · " + ("RECADO" if bool(m.get("secundaria", false)) else "HISTORIA"))
	if cumplida(m) and str(m.get("la_da", "")) == "":
		await completar(P, m)

func completar(P, m: Dictionary) -> void:
	_poner(m["id"], "hecha")
	Tiempo.apuntar("mis_" + str(m["id"]))  # desde aquí corre la espera de la misión que venga detrás
	if str(m.get("bandera", "")) != "":
		Partida.poner_bandera(str(m["bandera"]))
	for r in m.get("recompensa", []):
		Partida.sumar(str(r["objeto"]), int(r["cuantos"]))
		if str(Datos.objetos.get(str(r["objeto"]), {}).get("clase", "")) == "calzado":
			Partida.datos["corriendo"] = true  # las zapatillas de Jorge (16-12): te las pone él, sales con ellas puestas
	if m["tipo"] == "capturar" and bool(m.get("suelta", false)):
		# Capturar para marcar y soltar: la alimaña se va, pero queda en el Cuaderno con su marca.
		Partida.soltar(str(m.get("alimana", "")))
		if str(m.get("marca", "")) != "":
			Partida.poner_marca(str(m.get("alimana", "")), str(m["marca"]))
	print("MISION hecha ", m["id"])
	var texto: Array = paginas(str(m.get("texto_fin", ""))) if str(m.get("texto_fin", "")) != "" else []
	if m.has("tramos"):
		# «segun» y «tramos» (15-12): lo que se dice y se paga depende de cuántos de ese objeto llegan (la lata de
		# perrunillas). Quien recibe se los queda todos.
		var Lata = load("res://codigo/lata.gd")
		Lata.poner_al_dia()
		var n: int = Partida.cuantos(str(m["segun"]))
		for tr in m["tramos"]:
			if n >= int(tr["desde"]):
				texto = paginas(str(tr["texto"]).replace("[n]", Lata.palabra(n)).replace("[N]", Lata.palabra(n).capitalize())) + texto
				for r in tr["premio"]:
					Partida.sumar(str(r["objeto"]), int(r["cuantos"]))
				m = m.duplicate()
				m["recompensa"] = (m.get("recompensa", []) as Array) + (tr["premio"] as Array)
				break
		Partida.datos["objetos"][str(m["segun"])] = 0
		print("MISION tramo ", m["id"], " con ", n)
	var premio := _texto_recompensa(m)
	texto.append("Misión cumplida: «%s».%s" % [m["titulo"], (" Recibes %s." % premio) if premio != "" else ""])
	await P.decir(texto)
	Partida.guardar_solo()

## Al hablar con alguien. Devuelve true si la conversación ha sido de una misión (y entonces no dice lo suyo de siempre).
func al_hablar(P, o: Dictionary) -> bool:
	var quien := str(o.get("id", ""))
	if quien == "":
		return false
	for m in todas():
		if estado(m["id"]) == "activa" and m["tipo"] in ["hablar", "llevar"] and m.get("persona", "") == quien:
			if bool(m.get("vuelve", false)):
				_poner(m["id"], "vuelta")
				print("MISION vuelta ", m["id"])
				var tp := str(m.get("texto_persona", ""))
				await P.decir(paginas(tp) if tp != "" else ["Hecho. Ahora toca volver."])
				Partida.guardar_solo()
			else:
				await completar(P, m)
				await _ofrecer(P, quien)
			return true
	for m in todas():
		if m.get("la_da", "") != quien:
			continue
		var e := estado(m["id"])
		if _de_frente(m):
			# Su combate o su prueba: la misión dice lo suyo y luego sigue el mapa (por eso no se devuelve true).
			if disponible(m):
				await _empezar(P, m)
				if cumplida(m):
					await completar(P, m)
				Partida.guardar_solo()
			elif e == "activa" and m["tipo"] == "vencer" and not cumplida(m):
				var antes := str(m.get("texto_pendiente", "")) if str(m.get("texto_pendiente", "")) != "" else str(m.get("texto_inicio", ""))
				if antes != "":
					await P.decir(paginas(antes))
			continue
		if e == "vuelta" or (e == "activa" and cumplida(m)):
			await completar(P, m)
			await _ofrecer(P, quien)
			return true
		if e == "activa":
			var t := str(m.get("texto_pendiente", ""))
			await P.decir(paginas(t) if t != "" else [resumen(m)])
			return true
	if await _ofrecer(P, quien):
		return true
	for m in todas():
		if m.get("la_da", "") == quien and not _de_frente(m) and en_espera(m):
			print("MISION espera ", m["id"], " faltan ", espera_de(m) - Tiempo.pasados("mis_" + str(m["despues_de"])))
			await P.decir(paginas(texto_espera(m)))
			return true
	return false

## Si esa persona tiene una misión que dar, la da. Devuelve si la ha dado.
func _ofrecer(P, quien: String) -> bool:
	for m in todas():
		if m.get("la_da", "") == quien and disponible(m) and not _de_frente(m):
			await _empezar(P, m)
			if cumplida(m):
				await completar(P, m)
			Partida.guardar_solo()
			return true
	return false

func _en_lugar(m: Dictionary, mapa: String, x: int, y: int) -> bool:
	var l: Dictionary = m.get("lugar", {})
	if str(l.get("mapa", "")) != mapa:
		return false
	if not l.has("x"):
		return true
	return abs(int(l["x"]) - x) <= 1 and abs(int(l["y"]) - y) <= 1

func _empieza_aqui(m: Dictionary, mapa: String, x: int, y: int) -> bool:
	if str(m.get("la_da", "")) != "" or not disponible(m):
		return false
	var l: Dictionary = m.get("empieza_en", {})
	if l.is_empty():
		return true
	if str(l.get("mapa", "")) != mapa:
		return false
	return not l.has("x") or (abs(int(l["x"]) - x) <= 1 and abs(int(l["y"]) - y) <= 1)

## ¿Pasa algo de misiones al pisar esta casilla? (misiones que empiezan solas, o sitios a los que había que llegar)
func algo_al_pisar(mapa: String, x: int, y: int) -> bool:
	for m in lista():
		if _empieza_aqui(m, mapa, x, y):
			return true
	for m in todas():  # las de llegar a un sitio, también las secundarias («A volar»)
		if m["tipo"] == "llegar" and estado(m["id"]) == "activa" and _en_lugar(m, mapa, x, y):
			return true
	return false

func al_pisar(P, mapa: String, x: int, y: int) -> void:
	for m in lista():
		if _empieza_aqui(m, mapa, x, y):
			await _empezar(P, m)
	for m in todas():
		if m["tipo"] == "llegar" and estado(m["id"]) == "activa" and _en_lugar(m, mapa, x, y):
			await completar(P, m)

## Señal sobre la cabeza de una persona: "!" si tiene una misión que dar o una que se le puede entregar ya.
func marca(o: Dictionary) -> String:
	var quien := str(o.get("id", ""))
	if quien == "":
		return ""
	for m in todas():
		var e := estado(m["id"])
		if e == "activa" and m["tipo"] in ["hablar", "llevar"] and m.get("persona", "") == quien:
			return "!"
		if m.get("la_da", "") == quien and (e == "vuelta" or (e == "activa" and cumplida(m)) or disponible(m)):
			return "!"
	if load("res://codigo/campo.gd").marca(quien):  # las misiones sueltas de naturalista
		return "!"
	return ""

## Lo que se lleva encima por encargo (misiones de llevar en marcha).
func encargos() -> Array:
	var r: Array = []
	for m in todas():
		if m["tipo"] == "llevar" and estado(m["id"]) == "activa" and str(m.get("objeto", "")) != "":
			r.append("%s (para %s)" % [str(m.get("objeto", "encargo")), _persona(m["persona"])])
	return r

## Parte una lista larga de títulos en páginas que caben en la caja de texto (tres líneas en el móvil vertical).
func _en_paginas(cabecera: String, titulos: Array, letras: int = 80) -> Array:
	var trozos: Array = []
	var linea := ""
	for t in titulos:
		if linea != "" and linea.length() + 2 + str(t).length() > letras:
			trozos.append(linea)
			linea = ""
		linea += (", " if linea != "" else "") + str(t)
	if linea != "":
		trozos.append(linea)
	var pags: Array = []
	for i in trozos.size():
		pags.append("%s%s: %s%s" % [cabecera, "" if trozos.size() == 1 else " · %d/%d" % [i + 1, trozos.size()], trozos[i], "." if i == trozos.size() - 1 else "…"])
	return pags

## Misiones en marcha que aún no se han mirado en el menú (globito rojo de «Mapa» y «Misiones»). En la partida,
## «misiones_vistas»: las que ya se han mirado. Una partida de antes de esto las da todas por vistas al cargar.
func sin_ver() -> Array:
	var vistas = Partida.datos.get("misiones_vistas", [])
	var r: Array = []
	for id in load("res://codigo/diario.gd").en_marcha():  # también los recados de los mapas y los de naturalista
		if not (vistas is Array and vistas.has(id)):
			r.append(id)
	return r

func marcar_vistas() -> void:
	if sin_ver().is_empty():
		return
	Partida.datos["misiones_vistas"] = load("res://codigo/diario.gd").en_marcha()
	Partida.guardar_solo()

## El diario en texto seguido (para las pruebas y para quien quiera leerlo del tirón). Lo que se ve en el menú lo arma
## codigo/diario.gd y lo pinta codigo/hoja_misiones.gd.
func diario() -> Array:
	var activas: Array = []
	var hechas: Array = []
	for m in lista():
		match estado(m["id"]):
			"activa", "vuelta": activas.append(m)
			"hecha": hechas.append(str(m["titulo"]))
	var pags: Array = []
	if activas.is_empty():
		pags.append("No tienes ninguna misión en marcha. Habla con la gente: quien tiene algo que pedirte lleva un aviso amarillo sobre la cabeza.")
	for i in activas.size():
		var que := resumen(activas[i])
		if estado(activas[i]["id"]) == "vuelta":
			que = "Hecho lo difícil: vuelve a ver %s." % _a(activas[i]["la_da"])
		pags.append("En marcha (%d de %d): «%s». %s" % [i + 1, activas.size(), activas[i]["titulo"], que])
	# Las secundarias, aparte y delante de la lista de cumplidas (que sigue siendo la última página, solo de la historia).
	var sec_marcha: Array = []
	var sec_hechas: Array = []
	for m in secundarias():
		match estado(m["id"]):
			"activa", "vuelta": sec_marcha.append(m)
			"hecha": sec_hechas.append(str(m["titulo"]))
	for i in sec_marcha.size():
		var que2 := resumen(sec_marcha[i])
		if estado(sec_marcha[i]["id"]) == "vuelta":
			que2 = "Hecho lo difícil: vuelve a ver %s." % _a(sec_marcha[i]["la_da"])
		pags.append("Secundaria en marcha (%d de %d): «%s». %s" % [i + 1, sec_marcha.size(), sec_marcha[i]["titulo"], que2])
	pags.append_array(load("res://codigo/campo.gd").diario())  # las de naturalista
	pags.append_array(load("res://codigo/guardianes.gd").diario())  # los cuatro guardianes
	if not sec_hechas.is_empty():
		pags.append_array(_en_paginas("Secundarias cumplidas (%d de %d)" % [sec_hechas.size(), secundarias().size()], sec_hechas))
	if not hechas.is_empty():
		pags.append_array(_en_paginas("Cumplidas (%d de %d)" % [hechas.size(), lista().size()], hechas))
	return pags

## Las líneas que las misiones cumplidas han dejado en el Cuaderno de campo («apunte:» en la ficha).
func apuntes() -> Array:
	var r: Array = []
	for m in todas():
		if estado(m["id"]) == "hecha" and str(m.get("apunte", "")) != "":
			r.append(str(m["apunte"]))
	return r

# ---------------------------------------------------------------- dónde está el siguiente paso (flecha y mapa de la región)

## Misión «de paso»: nadie depende de ella y no abre nada (el perro del cazador). Las demás forman el camino del juego.
func _de_paso(m: Dictionary) -> bool:
	if str(m.get("bandera", "")) != "":
		return false
	for o in lista():
		if str(o.get("despues_de", "")) == str(m["id"]):
			return false
	return true

## Dónde está esa persona AHORA. El mismo id puede estar en dos mapas (Ulpiano, en los Llanos y en el Salto del Gitano): la
## ficha de Datos.personas solo guarda uno, y señalaba un sitio al que aún no se llega (16-12, PRUEBA-PUNTA-A-PUNTA). Se
## queda con el más cercano andando en el que de verdad está con las marcas de la partida.
var _sitios := {}      ## id -> [[mapa, cosa], ...]
var _sitios_de = null
func _de_persona(id: String) -> Dictionary:
	if not is_same(_sitios_de, Datos.personas):
		_sitios_de = Datos.personas
		_sitios = {}
		for par in _todos_los_mapas():
			for o in Datos.mapa(par).get("objetos", []):
				var de := str(o.get("id", ""))
				if Datos.personas.has(de):
					if not _sitios.has(de):
						_sitios[de] = []
					_sitios[de].append([par, o])
	var mapas := {}
	for s in _sitios.get(id, []):
		mapas[s[0]] = true
	if mapas.size() > 1:
		var cerca := {}
		var k := 0
		for par in _mapas_desde(str(Partida.datos.get("mapa", ""))):
			cerca[par[0]] = k
			k += 1
		var mejor := {}
		var orden := 1 << 30
		for s in _sitios[id]:
			var o: Dictionary = s[1]
			if (o.has("si_bandera") and not Partida.bandera(str(o["si_bandera"]))) or (o.has("si_no_bandera") and Partida.bandera(str(o["si_no_bandera"]))):
				continue
			if int(cerca.get(s[0], 1 << 29)) < orden:
				orden = int(cerca.get(s[0], 1 << 29))
				mejor = {"mapa": str(s[0]), "x": int(o["x"]), "y": int(o["y"])}
		if not mejor.is_empty():
			return mejor
	var p: Dictionary = Datos.personas.get(id, {})
	if not p.has("mapa"):
		return {}
	return {"mapa": str(p["mapa"]), "x": int(p["x"]), "y": int(p["y"])}

func _todos_los_mapas() -> Array:
	var r: Array = []
	for f in DirAccess.get_files_at("res://datos/mapas"):
		if f.ends_with(".json"):
			r.append(f.get_basename())
	return r

func _de_lugar(l: Dictionary) -> Dictionary:
	if str(l.get("mapa", "")) == "":
		return {}
	var d := {"mapa": str(l["mapa"])}
	if l.has("x") and l.has("y"):
		d["x"] = int(l["x"])
		d["y"] = int(l["y"])
	return d

## Los mapas a los que se llega andando desde uno, por orden de cercanía: [[id, primer mapa por el que se pasa], ...].
func _mapas_desde(origen: String) -> Array:
	var vistos := {origen: ""}
	var cola: Array = [origen]
	var r: Array = [[origen, ""]]
	while not cola.is_empty():
		var id: String = cola.pop_front()
		for s in Datos.mapa(id).get("salidas", []):
			var a := str(s.get("a", ""))
			if a.begins_with("cerezal_"):
				if id == origen and origen.begins_with("cerezal_") and int(a.trim_prefix("cerezal_")) < int(origen.trim_prefix("cerezal_")) and not vistos.has("laberinto_cerezos"):
					vistos["laberinto_cerezos"] = a  # niveles sin fin: se sale hacia atrás, sin recorrerlos todos
					cola.append("laberinto_cerezos")
					r.append(["laberinto_cerezos", a])
				continue
			if a == "" or vistos.has(a):
				continue
			vistos[a] = a if id == origen else vistos[id]
			cola.append(a)
			r.append([a, vistos[a]])
	return r

## El mapa más cercano en cuya hierba alta sale esa alimaña, y la letra de esa hierba.
func _donde_vive(especie: String, origen: String) -> Dictionary:
	for par in _mapas_desde(origen):
		var enc: Dictionary = Datos.mapa(par[0]).get("encuentros", {})
		for letra in enc:
			for e in Datos.encuentros.get(enc[letra], []):
				if str(e.get("id", "")) == especie:
					return {"mapa": str(par[0]), "letra": str(letra)}
	return {}

func _paso_de(m: Dictionary, e: String, origen: String) -> Dictionary:
	var quien := str(m.get("la_da", ""))
	match str(m["tipo"]):
		"hablar", "llevar":
			return _de_persona(quien if e == "vuelta" else str(m.get("persona", "")))
		"capturar":
			if cumplida(m):
				return _de_persona(quien)
			return _donde_vive(str(m.get("alimana", "")), origen)
		"vencer":
			return _de_persona(quien if cumplida(m) else str(m.get("rival", "")))
		"llegar":
			return _de_lugar(m.get("lugar", {}))
		"prueba":
			if not cumplida(m):
				# Lo que pide la prueba y falta por recoger; cuando ya se lleva todo, la propia prueba.
				var pr: Dictionary = _cosa_de(str(m.get("prueba", "")), "prueba")
				var trozos := str(pr.get("pide", "")).split(" x")
				if trozos.size() == 2 and int(Partida.datos["banderas"].get("cuenta_" + trozos[0].strip_edges(), 0)) < int(trozos[1]):
					var falta := _de_recoger([trozos[0].strip_edges()], origen)
					if not falta.is_empty():
						return falta
			return _de_persona(quien if cumplida(m) else str(m.get("prueba", "")))
		"recoger":
			if cumplida(m):
				return _de_persona(quien)
			var clases: Array = []
			for p in m.get("pide", []):
				if int(Partida.datos["banderas"].get("cuenta_" + str(p["clase"]), 0)) < int(p["cuantos"]):
					clases.append(str(p["clase"]))
			return _de_recoger(clases, origen)
	return {}

## La cosa de los mapas con ese id y ese tipo ({} si no hay).
func _cosa_de(id: String, tipo: String) -> Dictionary:
	var p: Dictionary = Datos.personas.get(id, {})
	for o in Datos.mapa(str(p.get("mapa", ""))).get("objetos", []):
		if str(o.get("id", "")) == id and str(o.get("tipo", "")) == tipo:
			return o
	return {}

## La cosa de esas clases que falta por recoger, en el mapa más cercano. Si la que falta no ha salido todavía porque
## se le cae a un rival al ganarle («si_bandera: vencido_<rival>»), señala a ese rival.
func _de_recoger(clases: Array, origen: String) -> Dictionary:
	var rival := {}
	for par in _mapas_desde(origen):
		for o in Datos.mapa(par[0]).get("objetos", []):
			if str(o.get("tipo", "")) != "recoger" or not clases.has(str(o.get("objeto_mision", ""))) or Partida.bandera(str(o.get("bandera", ""))):
				continue
			var hace_falta := str(o.get("si_bandera", ""))
			if hace_falta == "" or Partida.bandera(hace_falta):
				return {"mapa": str(par[0]), "x": int(o["x"]), "y": int(o["y"])}
			if hace_falta.begins_with("vencido_") and rival.is_empty():
				rival = _de_persona(hace_falta.substr(8))
	return rival

## Dónde está el siguiente paso: {"mision": ficha, "mapa": id, y si se sabe "x", "y" (o "letra": hierba donde buscar)}.
## Primero las misiones del camino del juego (la que está en marcha; si no hay, la siguiente que se puede empezar)
## y después las de paso. {} si no hay nada que señalar.
func paso_siguiente(origen: String = "") -> Dictionary:
	if origen == "":
		origen = str(Partida.datos.get("mapa", ""))
	for de_paso in [false, true]:
		for en_marcha in [true, false]:
			for m in lista():
				if _de_paso(m) != de_paso:
					continue
				var d := {}
				var e := estado(m["id"])
				if en_marcha and (e == "activa" or e == "vuelta"):
					d = _paso_de(m, e, origen)
				elif not en_marcha and disponible(m):
					if str(m.get("la_da", "")) != "":
						d = _de_persona(str(m["la_da"]))
					elif (m.get("empieza_en", {}) as Dictionary).is_empty():
						d = _paso_de(m, "activa", origen)  # empieza sola al dar un paso: se señala ya su sitio (el castillo)
					else:
						d = _de_lugar(m.get("empieza_en", {}))
				if not d.is_empty():
					d["mision"] = m
					return d
	return {}

## La línea «Ahora toca» (D-POKEHISPANIA-AHORA-TOCA, 16-12): qué y dónde, de la misión PRINCIPAL en marcha («toca:» en su ficha).
## Sin ninguna abierta, «explora» y la principal más cercana que se puede empezar. Las secundarias no salen nunca.
func ahora_toca(origen: String = "") -> Dictionary:
	var p := paso_siguiente(origen)
	if p.is_empty():
		return {"que": "explora", "donde": ""}
	if not ["activa", "vuelta"].has(estado(p["mision"]["id"])):
		# Antes que la siguiente por empezar, la de paso que ya está en marcha (el perro del cazador).
		for otra in lista():
			if ["activa", "vuelta"].has(estado(otra["id"])):
				var d := _paso_de(otra, estado(otra["id"]), origen if origen != "" else str(Partida.datos.get("mapa", "")))
				if not d.is_empty():
					d["mision"] = otra
					p = d
					break
	var m: Dictionary = p["mision"]
	var e := estado(m["id"])
	var donde: String = load("res://codigo/diario.gd").pueblo(str(p["mapa"]))
	if e == "vuelta" or (e == "activa" and str(m.get("la_da", "")) != "" and str(m["tipo"]) != "llegar" and str(m["tipo"]) != "hablar" and str(m["tipo"]) != "llevar" and cumplida(m)):
		return {"que": "vuelve a ver " + _a(str(m["la_da"])), "donde": donde}
	if e == "activa":
		var par := str(m.get("toca", m["titulo"])).split("|")  # «qué | dónde»; sin dónde, el del siguiente paso
		return {"que": par[0].strip_edges(), "donde": par[1].strip_edges() if par.size() > 1 else donde}
	if str(m.get("la_da", "")) != "":
		return {"que": "explora y habla con " + _persona(str(m["la_da"])), "donde": donde}
	return {"que": "explora por " + donde, "donde": donde}

func linea_ahora_toca(origen: String = "") -> String:
	var t := ahora_toca(origen)
	return "Ahora toca: " + str(t["que"]) + (", " + str(t["donde"]) if str(t["donde"]) != "" and not str(t["que"]).contains(str(t["donde"])) else "")

## Dentro de un laberinto (region.json, «laberintos») la flecha no dice por dónde se sigue hacia dentro: eso es el acertijo.
func _es_acertijo(mapa: String, destino: String) -> bool:
	for l in Datos.region.get("laberintos", []):
		var salas: Array = l.get("salas", [])
		if salas.has(mapa) and (salas.has(destino) or (l.get("fondo", []) as Array).has(destino)):
			return true
	return false

## Hacia dónde tiene que apuntar la flecha desde la casilla x,y de ese mapa:
## {"x", "y", "clase": "meta" (persona o casilla del propio mapa), "zona" (hierba donde buscar) o "salida" (la que lleva allí)}.
func guia(mapa: String, x: int, y: int) -> Dictionary:
	var p := paso_siguiente(mapa)
	if p.is_empty():
		return {}
	var destino := str(p["mapa"])
	if destino == mapa:
		if p.has("x"):
			return {"x": int(p["x"]), "y": int(p["y"]), "clase": "meta"}
		if p.has("letra"):
			var filas: Array = Datos.mapa(mapa).get("filas", [])
			var mejor := {}
			var dist := 1 << 30
			for fy in filas.size():
				var fila := str(filas[fy])
				for fx in fila.length():
					if fila[fx] == str(p["letra"]) and abs(fx - x) + abs(fy - y) < dist:
						dist = abs(fx - x) + abs(fy - y)
						mejor = {"x": fx, "y": fy, "clase": "zona"}
			return mejor if dist > 0 else {}
		return {}
	if _es_acertijo(mapa, destino):
		return {}
	var por := ""
	for par in _mapas_desde(mapa):
		if par[0] == destino:
			por = str(par[1])
	if por == "":
		return {}
	var salida := {}
	var cerca := 1 << 30
	for s in Datos.mapa(mapa).get("salidas", []):
		if str(s.get("a", "")) == por and abs(int(s["x"]) - x) + abs(int(s["y"]) - y) < cerca:
			cerca = abs(int(s["x"]) - x) + abs(int(s["y"]) - y)
			salida = {"x": int(s["x"]), "y": int(s["y"]), "clase": "salida"}
	return salida
