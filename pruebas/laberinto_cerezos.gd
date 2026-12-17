extends Node
## Prueba del LABERINTO DE LOS CEREZOS (D-POKEHISPANIA-LABERINTO-CEREZOS, 14-12, solo beta):
##  1. Cabezuela tiene salida al este y lleva al laberinto, y vuelta;
##  2. las casillas nuevas: cerezo (no se pisa), copa que se pisa y hace de techo, hierba con pétalos (zona «cerezal»);
##  3. el techo de copas: debajo se va tapado y se adivina; los seis escondidos están debajo de una copa;
##  4. la tía Remedios tapa el claro hasta llevarle los cuatro panales;
##  5. la Vieja del Cerezo: uno contra uno, sin red; al ganar da su pluma, queda «vista» y se duerme;
##  6. el pasadizo: 20 cerezos lo cierran hasta ganar a la Vieja; después desaparecen y es un atajo a la entrada.
## Uso: godot --headless --path . -- --prueba=res://pruebas/laberinto_cerezos.gd --guardado=<copia de la partida de humo>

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

## ¿Se llega andando de a hasta b? (sin pisar cosas ni salidas)
func se_llega(a: Vector2i, b: Vector2i) -> bool:
	var cola: Array = [a]
	var vistas := {a: true}
	while not cola.is_empty():
		var c: Vector2i = cola.pop_front()
		if c == b:
			return true
		for v in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n: Vector2i = c + v
			if vistas.has(n) or n.x < 1 or n.y < 0 or n.x >= M.ancho or n.y >= M.alto:
				continue
			vistas[n] = true
			if n == b or M.transitable(n.x, n.y):
				cola.append(n)
	return false

func cosa(id: String) -> Dictionary:
	for o in M.mapa.get("objetos", []):
		if str(o.get("id", "")) == id:
			return o
	return {}

func _correr() -> void:
	await cuadros(5)
	P.pulsar("aceptar")  # Continuar
	await cuadros(5)
	M = P.mundo
	Datos._noche_forzada = 0
	M.sin_encuentros = 99999
	for b in ["vencido_vieja_cerezo", "visto_laberinto_cerezos", "cuenta_panal"]:
		Partida.datos["banderas"].erase(b)
	Partida.datos["objetos"].erase("pluma_vieja_cerezo")
	Partida.datos["cuaderno"].erase("granduque")
	for s in ["cabezuela", "jerte", "valle_jerte"]:
		Partida.datos["visitados"][s] = true

	# ---------------- 1. La salida de Cabezuela
	M.cargar_mapa("cabezuela", 29, 15, "derecha")
	await cuadros(3)
	ok(M.transitable(30, 14) and M.transitable(30, 15) and M.transitable(30, 16) and M.transitable(31, 15), "Cabezuela tiene abierta la salida al este, tres casillas de ancho")
	for i in 3:
		M.mover("derecha")
		for k in 40:
			await cuadros(1)
			if not M.moviendo:
				break
		if M.mapa_id != "cabezuela":
			break
	await pasar_textos()
	await cuadros(4)
	ok(M.mapa_id == "laberinto_cerezos_1" and M.jx == 1 and M.jy == 8, "por ahí se llega al nivel 1 del Laberinto de los cerezos (%s %d,%d)" % [M.mapa_id, M.jx, M.jy])
	ok(dicho("El cerezal se cierra a tu alrededor") and Partida.bandera("visto_laberinto_cerezos"), "y la primera vez se dice que el cerezal se cierra alrededor")
	var vuelta: Array = M.mapa["salidas"].filter(func(s): return str(s["a"]) == "cabezuela" and int(s["ax"]) == 30 and int(s["ay"]) == 15)
	ok(vuelta.size() == 1, "y del nivel 1 se vuelve a Cabezuela por el mismo sitio")
	M.cargar_mapa("laberinto_cerezos", 1, 15, "derecha")  # el nivel 5, el de Farolona (los de antes: cerezal_niveles.gd)
	await cuadros(3)
	ok(M.ancho == 42 and M.alto == 33 and (Datos.region["sitios"]["jerte"]["mapas"] as Array).has("laberinto_cerezos"), "el mapa mide 42x33 y está en el Valle del Jerte")
	var sal: Dictionary = {}
	for s in M.mapa.get("salidas", []):
		if int(s["x"]) == 0 and int(s["y"]) == 15:
			sal = s
	ok(str(sal.get("a", "")) == "laberinto_cerezos_4" and int(sal.get("ax", 0)) == 37 and int(sal.get("ay", 0)) == 11, "y del nivel 5 se vuelve al 4")

	# ---------------- 2. Las casillas nuevas
	var cz: Dictionary = Datos.casillas["Ć"]
	var cp: Dictionary = Datos.casillas["ć"]
	var hp: Dictionary = Datos.casillas["č"]
	ok(cz["solido"] and cz["alto"] and Arte.textura("casillas/cerezo") != null and Arte.textura("casillas/cerezo").get_width() == 34 and Arte.textura("casillas/cerezo").get_height() == 30, "el cerezo en flor no se pisa y es el dibujo de Javier (34x30)")
	var usados := {}
	for y in range(1, 32):
		for x in range(1, 41):
			if M.letra(x, y) == "Ć":
				usados[M._textura_alta(cz, x, y)] = true
	ok(usados.size() == 3 and Arte.textura("casillas/cerezo_b") != null and Arte.textura("casillas/cerezo_c") != null, "se mezclan los tres dibujos de cerezo (%d)" % usados.size())
	ok(not cp.get("solido", false) and cp.get("techo", false) and M.transitable(24, 2) == false and M.letra(23, 2) == "ć", "la copa de cerezo se pisa y hace de techo")
	ok(hp.get("encuentro", false) and str(M.mapa.get("encuentros", {}).get("č", "")) == "cerezal" and Datos.encuentros.has("cerezal") and Datos.encuentros["cerezal"].size() == 5 and Arte.textura("casillas/hierba_petalos_mueve1") != null and Arte.textura("casillas/hierba_petalos_mueve2") != null, "la hierba con pétalos saca alimañas de la zona nueva «cerezal» y tiene sus dos dibujos de moverse")
	for e in Datos.encuentros["cerezal"]:
		if not Datos.alimanas.has(str(e["id"])):
			ok(false, "la especie %s del cerezal existe" % e["id"])
	ok(Arte.textura("casillas/cerezo_abuelo") != null and Arte.textura("casillas/cerezo_abuelo").get_width() == 88 and Arte.textura("casillas/colmena_corcho") != null and Arte.textura("casillas/hierba_petalos") != null and Arte.textura("casillas/copa_cerezo") != null, "están los dibujos: Cerezo Abuelo (88 de ancho), colmena de corcho, hierba con pétalos y copa")

	# ---------------- 3. El techo de copas
	ok(M.mapa_con_techo() and not M.bajo_techo(), "el mapa tiene techo; en la entrada, a cielo abierto, no se va tapado")
	M.cargar_mapa("laberinto_cerezos", 9, 20, "abajo")
	await cuadros(3)
	ok(M.letra(9, 20) == "ć" and M.bajo_techo(), "debajo de una copa se va tapado (se pinta al jugador medio transparente)")
	var piezas: Array = M.piezas_techo(4, 16, 16, 24)
	var copas := 0
	var vecinos := 0
	var encima := false
	for pz in piezas:
		if pz["copa"]:
			copas += 1
			if (pz["r"] as Rect2).encloses(Rect2(Vector2(9, 20) * M.T, Vector2(M.T, M.T)).grow(-M.T * 0.2)) and int(pz["x"]) == 9 and int(pz["y"]) == 20:
				encima = true
		else:
			vecinos += 1
	ok(copas >= 10 and vecinos >= 4 and encima, "el techo es seguido: %d copas y la copa de %d cerezos vecinos, y la de encima tapa la casilla entera" % [copas, vecinos])
	await foto("lab_2_bajo_el_techo")
	var escondidos := 0
	for id in ["cuadrillero_flor", "cuadrillera_ambrunes", "mozo_ramas", "nino_escondite", "injertadora", "capataz_flor"]:
		var o := cosa(id)
		if not o.is_empty() and M.hay_techo(int(o["x"]), int(o["y"])) and str(o.get("guion", "")) == "combate":
			escondidos += 1
	ok(escondidos == 6, "los seis entrenadores escondidos están debajo de una copa (%d de 6)" % escondidos)
	M.cargar_mapa("laberinto_cerezos", 5, 16, "abajo")
	await cuadros(3)
	await foto("lab_1_entrada")

	# ---------------- 4. La tía Remedios y los cuatro panales
	var colmenas := 0
	for nv in [1, 2, 3, 4]:
		for o in Datos.mapa("laberinto_cerezos_%d" % nv).get("objetos", []):
			if str(o.get("tipo", "")) == "recoger" and str(o.get("objeto_mision", "")) == "panal":
				colmenas += 1
	var tia := cosa("tia_remedios")
	ok(colmenas == 4 and str(tia.get("pide", "")) == "panal x4" and int(tia["x"]) == 28 and int(tia["y"]) == 14, "hay cuatro panales, uno en cada nivel de antes, y la tía Remedios pide cuatro panales")
	ok(not se_llega(Vector2i(30, 14), Vector2i(22, 17)), "sin los panales no se entra al claro del Cerezo Abuelo")
	ok(se_llega(Vector2i(2, 15), Vector2i(29, 14)), "pero sí se llega andando desde la entrada hasta la tía Remedios")
	for o in M.mapa.get("objetos", []):
		if str(o.get("tipo", "")) == "recoger" and str(o.get("objeto_mision", "")) == "panal":
			if not se_llega(Vector2i(2, 15), Vector2i(int(o["x"]), int(o["y"]))):
				ok(false, "se llega a la colmena de %d,%d" % [o["x"], o["y"]])
	Partida.datos["banderas"]["cuenta_panal"] = 4
	M.cargar_mapa("laberinto_cerezos", 29, 14, "izquierda")
	await cuadros(3)
	var marca := vistos.size()
	await hablar("izquierda")
	await cuadros(6)
	ok(dicho("¡Cuatro panales!", marca) and se_llega(Vector2i(29, 14), Vector2i(22, 17)), "con los cuatro panales se aparta y deja pasar al claro")

	# ---------------- 5. El pasadizo cerrado
	var tapan := 0
	for o in M.mapa.get("objetos", []):
		if str(o.get("tipo", "")) == "paso_oculto" and str(o.get("pide", "")) == "vencido_vieja_cerezo" and str(o.get("sprite", "")) == "casillas/cerezo" and M.objeto_visible(o) and int(o["x"]) >= 7 and int(o["x"]) <= 16 and int(o["y"]) in [17, 18]:
			tapan += 1
	ok(tapan == 20, "20 cerezos tapan el pasadizo (x7-16, filas 17 y 18): %d" % tapan)
	var cerradas := 0
	for x in range(7, 17):
		for y in [17, 18]:
			if not M.transitable(x, y):
				cerradas += 1
	ok(cerradas == 20 and M.transitable(17, 17) and M.transitable(6, 17), "antes del jefe por ahí no se pasa: las 20 casillas están cerradas")
	M.cargar_mapa("laberinto_cerezos", 17, 17, "izquierda")
	await cuadros(3)
	await foto("lab_4_pasadizo_cerrado")
	marca = vistos.size()
	await hablar("izquierda")
	ok(dicho("Un cerezo más, de los muchos", marca), "y al mirarlo parece un cerezo más")

	# ---------------- 6. La Vieja del Cerezo
	M.cargar_mapa("laberinto_cerezos", 22, 17, "arriba")
	await cuadros(3)
	var v = M.objeto_en(22, 16)
	ok(v != null and str(v.get("id", "")) == "vieja_cerezo" and str(v.get("especie", "")) == "granduque" and str(v.get("entrada", "")) == "jefe", "la Vieja del Cerezo está en el claro, al pie del Cerezo Abuelo")
	await foto("lab_3_claro")
	var niveles: Array = []
	for ind in Partida.datos["equipo"]:
		niveles.append(int(ind["nivel"]))
		ind["nivel"] = 60
		Alimana.curar(ind)
	if Partida.cuantos("red") + Partida.cuantos("red_fina") == 0:
		Partida.datos["objetos"]["red"] = 3
	var redes0: int = Partida.cuantos("red") + Partida.cuantos("red_fina")
	marca = vistos.size()
	P.pulsar("aceptar")
	await pasar_textos()
	var c = el_combate()
	ok(c != null and not c.salvaje and c.rival["especie"] == "granduque" and c.rival["mote"] == "Farolona" and c.rival["ataques"] == ["ululato", "vuelo_silencioso", "garra_sigilosa", "presa_nocturna"], "combate con Farolona, el búho real de la Vieja del Cerezo, con sus cuatro ataques")
	var nivel_vieja: int = int(c.rival["nivel"]) if c != null else 0
	var res: String = await combatir([1])
	ok(dicho("A Farolona no se la captura", marca) and Partida.cuantos("red") + Partida.cuantos("red_fina") == redes0, "la red no se lanza: no se la captura")
	ok(res == "victoria" and Partida.bandera("vencido_vieja_cerezo"), "ganando queda «vencido_vieja_cerezo» (%s)" % res)
	ok(Partida.cuantos("pluma_vieja_cerezo") == 1 and str(Datos.objetos["pluma_vieja_cerezo"]["clase"]) == "recuerdo", "te llevas el recuerdo: la pluma de la Vieja del Cerezo")
	ok(str(Partida.datos["cuaderno"].get("granduque", "")) in ["vista", "capturada"], "en el Cuaderno queda vista")
	var seis := ["Farolona se posa en lo alto", "que el pasadizo ya es tuyo", "los cerezos viejos crujen...", "...y se apartan, uno tras otro", "Se ha abierto la vereda", "Atajo abierto: del claro a la salida. Has conseguido: Pluma de la Vieja del Cerezo."]
	ok(seis.all(func(t): return dicho(t, marca)), "y la escena cuenta en seis cartelitos cómo se abre la vereda")
	var Dial = load("res://codigo/dialogo.gd")
	ok(Dial.quien("Una voz desde lo alto del árbol: «Anda»") == "Una voz desde lo alto del árbol" and Dial.quien("Atajo abierto: del claro") == "", "la voz lleva su nombre en la pestaña; «Atajo abierto» no es nadie")
	ok(M.fantasmas.is_empty() and M.mira_a == null and not M.sin_escena and not M.bloqueado, "al acabar, la cámara vuelve y se puede andar")
	var en_equipo := false
	for ind in Partida.datos["equipo"] + Partida.datos["caja"]:
		if str(ind.get("mote", "")) == "la Vieja del Cerezo":
			en_equipo = true
	ok(not en_equipo, "la Vieja no entra en el equipo ni en el arca")
	await cuadros(4)
	v = M.objeto_en(22, 16)
	ok(v != null and str(v.get("tipo", "")) == "invisible", "después queda dormida en el hueco: ya no hay combate")
	marca = vistos.size()
	M.jx = 22
	M.jy = 17
	await hablar("arriba")
	ok(el_combate() == null and dicho("duerme Farolona", marca), "y al mirar el hueco se dice que duerme")

	# ---------------- 7. El pasadizo abierto
	var quedan := 0
	for o in M.mapa.get("objetos", []):
		if str(o.get("tipo", "")) == "paso_oculto" and M.objeto_visible(o):
			quedan += 1
	var abiertas := 0
	for x in range(7, 17):
		for y in [17, 18]:
			if M.transitable(x, y):
				abiertas += 1
	ok(quedan == 0 and abiertas == 20, "al ganar desaparecen los 20 cerezos a la vez y las 20 casillas se pisan")
	Partida.datos["banderas"].erase("cuenta_panal")   # aunque la tía Remedios cerrase otra vez el claro, se sale por el pasadizo
	ok(se_llega(Vector2i(17, 17), Vector2i(2, 15)), "y el pasadizo es un atajo del claro a la entrada")
	M.cargar_mapa("laberinto_cerezos", 17, 17, "izquierda")
	await cuadros(3)
	await foto("lab_5_pasadizo_abierto")
	print("       (nivel de la Vieja del Cerezo: %d)" % nivel_vieja)
	for i in Partida.datos["equipo"].size():
		if i < niveles.size():
			Partida.datos["equipo"][i]["nivel"] = niveles[i]
	M.sin_encuentros = 0
	Datos._noche_forzada = -1
	print("RESULTADO: %s (%d fallos)" % ["BIEN" if fallos == 0 else "MAL", fallos])
	get_tree().quit(1 if fallos > 0 else 0)
