extends Node
## Prueba del reloj del juego (D-POKEHISPANIA-TIEMPO-POR-PASOS, 14-12):
##  1. el tiempo se mide en pasos: Tiempo.ahora, apuntar, pasados y pasar; andar una casilla es un paso;
##  2. las revanchas usan ese reloj, con sus 300 pasos y sin romper lo ya apuntado en la partida;
##  3. una secundaria que va detrás de otra espera 150 pasos: sin aviso amarillo, «vuelve luego» al hablar, y con los
##     pasos andados se ofrece; una partida de antes (sin apunte) no espera; la historia principal no espera;
##  4. al perder: texto, fundido «Un rato después…», despierta en el sitio de descanso visitado más cercano, con el
##     equipo curado, sin perder perras ni objetos, y han pasado 100 pasos; no vale un sitio sin visitar;
##  5. modo creador: «Pasar el tiempo (+100 pasos)» en el bloque Probar, con los pasos que se llevan.
## Uso: godot --headless --path . -- --prueba=res://pruebas/tiempo.gd --guardado=<copia de la partida de humo>

const Dialogo = preload("res://codigo/dialogo.gd")
const Creador = preload("res://codigo/creador.gd")

var P
var M
var fallos := 0
var dicho: Array = []

func _ready() -> void:
	P = get_parent()
	M = P.mundo
	_correr.call_deferred()

func cuadros(n: int = 3) -> void:
	for i in n:
		await get_tree().process_frame

func ok(cond: bool, que: String) -> void:
	print(("OK     " if cond else "FALLO  ") + que)
	if not cond:
		fallos += 1

func arriba() -> Variant:
	return P.pila.back() if not P.pila.is_empty() else null

## Pasa los textos que haya abiertos, apuntando lo que dicen.
func pasar_textos(tope: int = 60) -> void:
	for i in tope:
		await cuadros(3)
		var t = arriba()
		if t == null:
			if not M.bloqueado and M._fundido <= 0.0:
				return
			continue
		if t is Dialogo:
			for p in t.paginas:
				if not dicho.has(str(p)):
					dicho.append(str(p))
		P.pulsar("aceptar")

func se_dijo(trozo: String) -> bool:
	for d in dicho:
		if str(d).contains(trozo):
			return true
	return false

func mision(id: String) -> Dictionary:
	return Misiones._por_id(id)

func _correr() -> void:
	await cuadros(6)
	P.pulsar("aceptar")  # Continuar
	await cuadros(6)
	await pasar_textos(30)
	M.sin_encuentros = 99999
	Nube.creador = false
	var b: Dictionary = Partida.datos["banderas"]

	# 1. El reloj.
	Partida.datos["pasos"] = 1000
	ok(Tiempo.ahora() == 1000, "Tiempo.ahora() son los pasos de la partida (%d)" % Tiempo.ahora())
	ok(Tiempo.pasados("prueba_marca") == Tiempo.MUCHO and not Tiempo.apuntada("prueba_marca"), "lo que no está apuntado pasó hace muchísimo: lo de antes no espera")
	Tiempo.apuntar("prueba_marca")
	ok(Tiempo.pasados("prueba_marca") == 0 and int(b["prueba_marca"]) == 1000, "apuntar guarda el paso de ahora en las banderas de la partida")
	Tiempo.pasar(40)
	ok(Tiempo.ahora() == 1040 and Tiempo.pasados("prueba_marca") == 40, "pasar 40 pasos: han pasado 40")
	b.erase("prueba_marca")
	M.cargar_mapa("vegas", 19, 6, "abajo")
	M.desatascar()
	await cuadros(4)
	var p0 := Tiempo.ahora()
	var x0: int = M.jx
	var y0: int = M.jy
	for d in ["derecha", "izquierda", "abajo", "arriba"]:
		Input.action_press(d)
		for i in 40:
			await cuadros(1)
			if M.jx != x0 or M.jy != y0:
				break
		Input.action_release(d)
		for i in 120:
			await cuadros(1)
			if Tiempo.ahora() > p0:
				break
		if M.jx != x0 or M.jy != y0:
			break
	ok((M.jx != x0 or M.jy != y0) and Tiempo.ahora() > p0, "andar hace correr el reloj (%d casillas, %d pasos)" % [absi(M.jx - x0) + absi(M.jy - y0), Tiempo.ahora() - p0])
	await pasar_textos(10)

	# 2. Revanchas con el mismo reloj.
	ok(Revanchas.pasos_de_espera() == 300, "las revanchas siguen en 300 pasos")
	var rival := {}
	var mapa_rival := ""
	for id in ["vegas", "llanos"]:
		for o in Datos.mapa(id).get("objetos", []):
			if rival.is_empty() and Revanchas.candidata(o) and str(o.get("si_bandera", "")) == "":
				rival = o
				mapa_rival = id
	ok(not rival.is_empty(), "hay un entrenador que da revancha (%s, en %s)" % [str(rival.get("id", "")), mapa_rival])
	if not rival.is_empty():
		M.cargar_mapa(mapa_rival, int(rival["x"]), int(rival["y"]) + 1, "arriba")
		await cuadros(4)
		var o2 = M.objeto_en(int(rival["x"]), int(rival["y"]))
		var rid := str(rival["id"])
		b["vencido_" + rid] = true
		b["rev_" + rid] = Tiempo.ahora() - 299   # apuntado a la manera de siempre: un número de pasos
		ok(o2 != null and not Revanchas.lista(M, o2), "a 299 pasos de vencerle, todavía no")
		Tiempo.pasar(1)
		ok(o2 != null and Revanchas.lista(M, o2), "a los 300, revancha lista: lo apuntado en partidas de antes sigue valiendo")
		b.erase("vencido_" + rid)
		b.erase("rev_" + rid)

	# 3. Misiones que se recargan.
	var s6 := mision("crece_el_guadiana")
	var s7 := mision("los_ojos_del_puente")
	var s8 := mision("el_que_suelta_tortugas")
	ok(not s6.is_empty() and not s7.is_empty() and not s8.is_empty(), "están las tres de Remigio")
	ok(Misiones.espera_de(s7) == 150 and Misiones.espera_de(s8) == 150 and Misiones.espera_de(s6) == 0, "S7 y S8 esperan 150 pasos; S6, que no va detrás de ninguna, 0")
	var historia_espera := 0
	for m in Misiones.lista():
		if Misiones.espera_de(m) != 0:
			historia_espera += 1
	ok(historia_espera == 0, "en la historia principal no espera ninguna (%d misiones)" % Misiones.lista().size())
	var cadenas := 0
	for m in Misiones.secundarias():
		if Misiones.espera_de(m) > 0:
			cadenas += 1
	ok(cadenas >= 2, "secundarias que esperan a la anterior: %d" % cadenas)
	b["inicial_elegido"] = true
	for id in ["crece_el_guadiana", "los_ojos_del_puente", "el_que_suelta_tortugas"]:
		Partida.datos["misiones"].erase(id)
		b.erase("mis_" + id)
	b.erase("riada_palmas")
	# Partida de antes: S6 hecha sin apunte de cuándo.
	Misiones._poner("crece_el_guadiana", "hecha")
	ok(Misiones.disponible(s7) and not Misiones.en_espera(s7), "partida de antes (S6 cumplida sin apuntar cuándo): S7 se ofrece ya")
	# Ahora cumpliéndola de verdad.
	Partida.datos["misiones"].erase("crece_el_guadiana")
	M.cargar_mapa("badajoz", 15, 26, "arriba")
	await cuadros(4)
	var remigio = M.objeto_en(15, 25)
	ok(remigio != null and str(remigio.get("id", "")) == "remigio", "Remigio está junto a la Puerta de Palmas")
	Misiones._poner("crece_el_guadiana", "activa")
	var perras0 := int(Partida.datos["objetos"].get("perras", 0))
	Misiones.completar(P, s6)
	await pasar_textos()
	ok(Misiones.estado("crece_el_guadiana") == "hecha" and Tiempo.apuntada("mis_crece_el_guadiana") and Tiempo.pasados("mis_crece_el_guadiana") == 0, "al cumplir S6 se apunta el paso en que se cumplió")
	ok(not Misiones.disponible(s7) and Misiones.en_espera(s7), "S7 no se ofrece todavía: está esperando")
	remigio = M.objeto_en(15, 25) if M.objeto_en(15, 25) != null else M.objeto_en(6, 24)
	ok(remigio != null and Misiones.marca(remigio) == "", "Remigio no lleva el aviso amarillo mientras tanto")
	var hay_s7 := false
	for pag in Misiones.diario():
		if str(pag).contains("Los ojos del puente"):
			hay_s7 = true
	ok(not hay_s7, "el diario del Menú no enseña la que espera")
	dicho.clear()
	if remigio != null:
		var fue: bool = false
		M.bloqueado = true
		Misiones.al_hablar(P, remigio)
		await pasar_textos()
		M.bloqueado = false
		fue = se_dijo("Déjame que suelte estos galápagos")
		ok(fue, "si le hablas dice su «vuelve luego»: %s" % (str(dicho[0]).substr(0, 60) if not dicho.is_empty() else "nada"))
	ok(Misiones.estado("los_ojos_del_puente") == "", "y no la ha dado")
	Tiempo.pasar(149)
	ok(Misiones.en_espera(s7), "a 149 pasos sigue esperando")
	Tiempo.pasar(1)
	ok(Misiones.disponible(s7) and not Misiones.en_espera(s7) and remigio != null and Misiones.marca(remigio) == "!", "a los 150 se ofrece y Remigio lleva su aviso amarillo")
	dicho.clear()
	if remigio != null:
		M.bloqueado = true
		Misiones.al_hablar(P, remigio)
		await pasar_textos()
		M.bloqueado = false
	ok(Misiones.estado("los_ojos_del_puente") == "activa", "y al hablarle la da")
	# S8 detrás de S7, con su frase.
	Misiones.completar(P, s7)
	await pasar_textos()
	ok(Misiones.en_espera(s8) and Misiones.texto_espera(s8).contains("estoy molío"), "S8 espera con su propia frase")
	# La frase genérica.
	var falsa := {"id": "prueba_falsa", "la_da": "remigio", "despues_de": "los_ojos_del_puente", "secundaria": true}
	ok(Misiones.texto_espera(falsa).begins_with("Remigio, el barquero: Ahora mismo no tengo nada para ti") or Misiones.texto_espera(falsa).contains("Ahora mismo no tengo nada para ti. Date una vuelta y vuelve en un rato, chiquinino."), "sin frase propia, la genérica: %s" % Misiones.texto_espera(falsa).substr(0, 70))
	ok(Misiones.espera_de({"id": "x", "despues_de": "crece_el_guadiana", "secundaria": true, "espera_pasos": 40}) == 40, "una ficha puede poner sus propios pasos (espera_pasos)")
	Tiempo.pasar(150)
	ok(Misiones.disponible(s8), "y a los 150 pasos S8 se ofrece")

	# 4. Derrota con transición suave.
	Partida.datos["visitados"] = {"badajoz": true, "casa_campeon": true, "vegas": true}
	M.cargar_mapa("vegas", 19, 6, "abajo")
	M.desatascar()
	await cuadros(4)
	var s := Tiempo.descanso_cercano("vegas")
	ok(str(s.get("mapa", "")) == "casa_campeon", "desde las Vegas, con solo Badajoz y tu casa visitados, el descanso más cercano es tu casa (%s)" % str(s.get("mapa", "")))
	Partida.datos["visitados"]["hospital"] = true
	var s_b := Tiempo.descanso_cercano("badajoz")
	ok(str(s_b.get("mapa", "")) in ["casa_campeon", "hospital"], "desde Badajoz, uno de los suyos (%s)" % str(s_b.get("mapa", "")))
	Partida.datos["visitados"] = {"vegas": true}
	ok(Tiempo.descanso_cercano("vegas").is_empty(), "un sitio sin visitar no vale: perder no sirve para saltarse caminos")
	Partida.datos["visitados"] = {"badajoz": true, "casa_campeon": true, "vegas": true}
	for ind in Partida.datos["equipo"]:
		ind["vida"] = 0
	var perras1 := int(Partida.datos["objetos"].get("perras", 0))
	var objetos1: String = JSON.stringify(Partida.datos["objetos"])
	var pasos1 := Tiempo.ahora()
	dicho.clear()
	M.bloqueado = true
	Tiempo.desmayo(P, "")
	var negro := 0.0
	var letrero := ""
	for i in 400:
		await cuadros(2)
		if M._fundido > negro:
			negro = M._fundido
			letrero = M._fundido_texto
		var t = arriba()
		if t is Dialogo:
			for p in t.paginas:
				if not dicho.has(str(p)):
					dicho.append(str(p))
			P.pulsar("aceptar")
		elif M.mapa_id == "casa_campeon" and M._fundido <= 0.0 and dicho.size() >= 2 and arriba() == null:
			break
	M.bloqueado = false
	ok(se_dijo("Tus alimañas no pueden más…"), "primero el texto: «Tus alimañas no pueden más…»")
	ok(negro >= 0.99 and letrero == "Un rato después…", "la pantalla se va a negro con «%s»" % letrero)
	ok(M.mapa_id == "casa_campeon", "despierta en el sitio de descanso más cercano (%s)" % M.mapa_id)
	ok(M.transitable(M.jx, M.jy) and absi(M.jx - 4) + absi(M.jy - 4) == 1, "al lado de quien lo cuida (%d,%d; quien lo cuida está en 4,4)" % [M.jx, M.jy])
	var frases: Array = Tiempo.cfg.get("frases_despertar", [])
	var una := false
	for f in frases:
		if se_dijo("Mamá: " + str(f).split("|")[0].strip_edges()):
			una = true
	ok(frases.size() >= 3 and una, "y le dice una de las %d frases de despertar: %s" % [frases.size(), str(dicho[1]).substr(0, 60) if dicho.size() > 1 else "nada"])
	var curado := true
	for ind in Partida.datos["equipo"]:
		if int(ind["vida"]) < Partida.Alimana.vida_max(ind):
			curado = false
	ok(curado, "el equipo, curado")
	ok(int(Partida.datos["objetos"].get("perras", 0)) == perras1 and JSON.stringify(Partida.datos["objetos"]) == objetos1, "leve: ni una perra ni un objeto de menos")
	ok(Tiempo.ahora() == pasos1 + 100, "desmayarse hace pasar el tiempo: 100 pasos")
	ok(M._fundido <= 0.0 and M._fundido_texto == "", "y la pantalla vuelve a verse")
	# El sitio que diga el mapa sigue mandando.
	M.cargar_mapa("vegas", 19, 6, "abajo")
	dicho.clear()
	M.bloqueado = true
	Tiempo.desmayo(P, "badajoz 19,42 arriba")
	for i in 400:
		await cuadros(2)
		if arriba() is Dialogo:
			P.pulsar("aceptar")
		elif M.mapa_id == "badajoz" and M._fundido <= 0.0 and arriba() == null and i > 20:
			break
	M.bloqueado = false
	ok(M.mapa_id == "badajoz", "si el mapa o el combate dicen dónde se despierta, se respeta (%s %d,%d)" % [M.mapa_id, M.jx, M.jy])

	# 5. Modo creador.
	Nube.creador = true
	var fila := {}
	for f in Creador.filas_menu(P):
		if str(f["id"]) == "tiempo":
			fila = f
	ok(str(fila.get("bloque", "")) == "Probar" and str(fila.get("titulo", "")) == "Pasar el tiempo (+100 pasos)" and str(fila.get("ayuda", "")).contains("%d pasos" % Tiempo.ahora()), "modo creador > Probar: «%s» · %s" % [str(fila.get("titulo", "")), str(fila.get("ayuda", ""))])
	var antes := Tiempo.ahora()
	M.bloqueado = true
	Creador.menu(P)
	await cuadros(8)
	var mc = arriba()
	if mc is Dialogo:
		mc.sel = mc.opciones.find("Pasar el tiempo (+100 pasos)")
		P.pulsar("aceptar")
		await cuadros(8)
	ok(Tiempo.ahora() == antes + 100 and arriba() is Dialogo and arriba().extra.has("creador"), "al tocarlo pasan 100 pasos y el menú sigue abierto")
	for i in 10:
		if arriba() == null:
			break
		P.pulsar("atras")
		await cuadros(3)
	Nube.creador = false
	print("RESULTADO: %s (%d fallos)" % ["BIEN" if fallos == 0 else "MAL", fallos])
	get_tree().quit(0 if fallos == 0 else 1)
