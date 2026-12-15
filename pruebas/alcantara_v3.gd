extends Node
## Prueba de ALCÁNTARA con mapas mejores (15-12, solo beta; D-POKEHISPANIA-MAPAS-MEJORES-ALCANTARA, maqueta v3 de Javier):
## el mapa crece a 30x22; plaza con soportales, terraza, fuente, rollo, mercadillo e iglesia en la que se entra; huerta con
## valla fina (se une sola) y cancela; puente romano de 3 de ancho con el Arco de Trajano (se pasa por debajo) y el templete;
## el guardia civil y el camionero, y «El café de las once» al ganar al barquero, que espera al otro lado, en los Riberos.
## Uso: godot --headless --path . -- --prueba=res://pruebas/alcantara_v3.gd --guardado=<copia de la partida de humo> [--cap=carpeta]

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


func camino_libre(x0: int, y0: int, x1: int, y1: int) -> bool:
	# ¿Se llega andando de una casilla a otra? (sin saltar bancales)
	var vistas := {Vector2i(x0, y0): true}
	var cola: Array = [Vector2i(x0, y0)]
	while not cola.is_empty():
		var q: Vector2i = cola.pop_front()
		if q == Vector2i(x1, y1):
			return true
		for v: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n: Vector2i = q + v
			if not vistas.has(n) and M.letra(n.x, n.y) != "" and M.transitable(n.x, n.y):
				vistas[n] = true
				cola.append(n)
	return false

func _correr() -> void:
	await cuadros(5)
	P.pulsar("aceptar")  # Continuar
	await cuadros(5)
	M = P.mundo
	Datos._noche_forzada = 0
	M.sin_encuentros = 99999
	Vida.cfg["pasea_persona"] = 0
	Vida.cfg["pasea_animal"] = 0
	var B: Dictionary = Partida.datos["banderas"]
	for b in ["vencido_barquero_lucio", "hablado_guardia_puente"]:
		B.erase(b)
	for b in B.keys():
		if str(b).begins_with("cogido_riberos_tajo_6_18") or str(b).begins_with("cogido_santa_maria"):
			B.erase(b)
	# ---- 1. El mapa: 30x22, salidas y casas
	await en("alcantara", 13, 19, "arriba")
	var m: Dictionary = Datos.mapa("alcantara")
	ok(M.ancho == 30 and M.alto == 22 and str(m.get("rotulo", "")) == "ALCÁNTARA", "Alcántara mide 30x22 (crece 4 filas) y sigue llamándose igual")
	var sal := {}
	for s in m["salidas"]:
		sal["%d,%d" % [int(s["x"]), int(s["y"])]] = str(s["a"])
	ok(sal.get("12,21") == "sierra_san_pedro" and sal.get("13,21") == "sierra_san_pedro" and sal.get("14,21") == "sierra_san_pedro" and sal.get("13,0") == "riberos_tajo" and sal.get("14,0") == "riberos_tajo" and sal.get("15,0") == "riberos_tajo", "salidas de tres casillas de ancho: al sur la sierra, al norte (pasado el puente) los Riberos")
	ok(sal.get("6,10") == "casa_cantero" and sal.get("22,10") == "casa_benita" and sal.get("25,15") == "casa_nicasio" and sal.get("4,17") == "casa_lucrecia" and sal.get("19,15") == "santa_maria_almocovar", "las cuatro casas de siempre y la iglesia tienen puerta con interior")
	var puertas_bien := true
	for c in [[6, 10, "casa_cantero"], [22, 10, "casa_benita"], [25, 15, "casa_nicasio"], [4, 17, "casa_lucrecia"], [19, 15, "santa_maria_almocovar"]]:
		if not camino_libre(13, 19, int(c[0]), int(c[1]) + 1):
			puertas_bien = false
			print("       no se llega a la puerta de ", c[2])
		var vuelve := false
		for s in Datos.mapa(str(c[2]))["salidas"]:
			if str(s["a"]) == "alcantara" and int(s["ax"]) == int(c[0]) and int(s["ay"]) == int(c[1]) + 1:
				vuelve = true
		if not vuelve:
			puertas_bien = false
			print("       no vuelve delante de su puerta: ", c[2])
	ok(puertas_bien, "a las cinco puertas se llega andando desde la entrada, y al salir se queda delante de cada una")
	ok(m["objetos"].all(func(o): return str(o.get("guion", "")) != "combate" and not o.has("vista")), "en Alcántara nadie pelea ni reta al verte")
	await foto("1_entrada_sur")
	# ---- 2. El puente: tres de ancho, con el arco en medio y el templete
	var puente := true
	for y in range(2, 7):
		for x in range(13, 16):
			if not M.casilla(x, y).get("puente", false):
				puente = false
	ok(puente and M.letra(12, 4) == "~" and M.letra(16, 4) == "~" and M.letra(12, 2) == "%" and M.letra(12, 6) == "%", "el puente romano tiene 3 casillas de ancho, cruza el Tajo y arranca de cortados en las dos orillas")
	var arco = M.objeto_en(13, 4)
	ok(arco != null and str(arco.get("sprite", "")) == "casillas/arco_trajano" and not M.transitable(13, 4) and not M.transitable(15, 4) and M.transitable(14, 4), "el Arco de Trajano está en medio del puente: sus pies tapan los lados y se pasa por el centro")
	ok(camino_libre(14, 8, 14, 1), "se cruza andando de la cabecera a la otra orilla, por debajo del arco")
	await en("alcantara", 14, 5, "arriba")
	await foto("2_puente_arco")
	await en("alcantara", 14, 4, "arriba")
	await foto("3_bajo_el_arco")
	var marca := vistos.size()
	await en("alcantara", 14, 5, "arriba")
	M.dir = "derecha"
	await en("alcantara", 15, 5, "arriba")
	await hablar("arriba")
	await pasar_textos()
	ok(dicho("El Arco de Trajano, en medio del puente.", marca), "al mirar el pie del arco se lee lo del emperador")
	var tem = M.objeto_en(17, 7)
	ok(tem != null and str(tem.get("sprite", "")) == "casillas/templete" and not M.transitable(18, 7) and str(tem.get("texto", [""])[0]).contains("Cayo Julio Lácer"), "el templete romano está en la cabecera y cuenta lo de Cayo Julio Lácer")
	# ---- 3. El guardia civil, la señal y el camión que espera
	await en("alcantara", 14, 8, "arriba")
	await foto("4_cabecera_guardia_camion")
	var g = M.objeto_en(15, 7)
	ok(g != null and str(g.get("id", "")) == "guardia_puente" and M.objeto_en(12, 7) != null and str(M.objeto_en(12, 7).get("sprite", "")) == "casillas/senal_camiones" and M.transitable(13, 7) and M.transitable(14, 7), "en la cabecera están el guardia civil y la señal de prohibido camiones; el paso queda libre")
	ok(M.objeto_en(9, 9) != null and str(M.objeto_en(9, 9).get("sprite", "")) == "casillas/camion" and not M.transitable(9, 9) and not M.transitable(10, 9) and not M.transitable(11, 9) and M.objeto_en(12, 9) != null and str(M.objeto_en(12, 9).get("id", "")) == "camionero_alcantara", "el camión (tres casillas, sólido) espera aparcado con su camionero al lado")
	await en("alcantara", 15, 8, "arriba")
	marca = vistos.size()
	await hablar("arriba")
	await pasar_textos()
	ok(dicho("Guardia: Por el puente no pasan camiones. Tiene casi dos mil años y no está para cargas.", marca) and el_combate() == null, "el guardia dice que por el puente no pasan camiones, y no pelea")
	await en("alcantara", 13, 9, "izquierda")
	marca = vistos.size()
	await hablar("izquierda")
	await pasar_textos()
	ok(dicho("Camionero: Yo espero. El guardia se va a las once a tomar café a la plaza.", marca), "el camionero espera a que el guardia se vaya al café")
	await en("alcantara", 15, 8, "arriba")
	marca = vistos.size()
	await hablar("arriba")
	await pasar_textos()
	ok(dicho("Guardia: ¿El del camión? Ya sé que espera.", marca) and dicho("A ver quién se cansa antes.", marca), "la segunda vez el guardia cuenta que llevan así tres años")
	# ---- 4. La plaza: soportales, terraza, fuente, rollo, mercadillo, iglesia y gente
	await en("alcantara", 14, 17, "arriba")
	await foto("5_plaza")
	ok(M.letra(8, 14) == "I" and M.letra(8, 15) == "µ" and M.letra(14, 15) == "F" and M.letra(10, 16) == "¿" and M.letra(12, 14) == "¡" and M.letra(16, 14) == "¡" and M.letra(12, 15) == "ñ" and M.letra(16, 15) == "ñ" and M.letra(10, 17) == "Đ" and M.letra(16, 17) == "Đ" and M.letra(13, 14) == "ç", "la plaza tiene soportales con terraza, fuente sobre empedrado, rollo, dos farolas, dos naranjos y dos puestos de mercadillo")
	var solidos := true
	for c in [[8, 15], [14, 15], [10, 16], [12, 14], [12, 15], [10, 17], [16, 17], [19, 17], [21, 13]]:
		if M.transitable(int(c[0]), int(c[1])):
			solidos = false
	ok(solidos and not M.texto_mirar(10, 17).is_empty() and not M.texto_mirar(14, 15).is_empty(), "todo lo que parece sólido en la plaza no se pisa, y los puestos y la fuente se pueden mirar")
	ok(M.letra(21, 13) == "N" and M.letra(19, 15) == "đ" and M.letra(18, 15) == "6", "la iglesia tiene portada de granito y torre con nido de cigüeña")
	var gente := {}
	for o in m["objetos"]:
		if str(o.get("tipo", "")) == "npc" and M.objeto_visible(o):
			gente[str(o.get("id", ""))] = Vector2i(int(o["x"]), int(o["y"]))
	ok(gente.get("hospedera_alcantara") == Vector2i(18, 17) and gente.has("campanero_alcantara") and gente.has("abuelo_plaza_alcantara") and gente.has("frutera_alcantara") and gente.has("nino_alcantara") and gente.has("turista_alcantara"), "la hospedera pasa a la plaza, y están el campanero, el abuelo, la frutera, el niño y el turista (%d personas)" % gente.size())
	var llega_a_todos := true
	for id in gente:
		var q: Vector2i = gente[id]
		var al_lado := false
		for v: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			if camino_libre(13, 19, q.x + v.x, q.y + v.y):
				al_lado = true
		if not al_lado:
			llega_a_todos = false
			print("       no se llega a ", id)
	ok(llega_a_todos, "a todos se llega andando para hablarles")
	Partida.datos["equipo"][0]["vida"] = 1
	await en("alcantara", 18, 16, "abajo")
	await hablar("abajo")
	await pasar_textos()
	await cerrar_todo()
	ok(int(Partida.datos["equipo"][0]["vida"]) == Alimana.vida_max(Partida.datos["equipo"][0]) and M.al_perder_del_mapa() == "alcantara 18,16 abajo", "la hospedera cura, y quien pierde despierta delante de ella")
	# ---- 5. La huerta: valla fina que se une sola, y cancela
	await en("alcantara", 22, 19, "izquierda")
	await foto("6_huerta_valla_fina")
	var vallas := 0
	for y in range(M.alto):
		for x in range(M.ancho):
			if M.casilla(x, y).get("valla_fina", false):
				vallas += 1
				if M.transitable(x, y):
					solidos = false
	ok(vallas == 14 and solidos and M.letra(19, 18) == "ċ" and M.letra(18, 19) == "h" and not M.texto_mirar(19, 18).is_empty() and Arte.textura("casillas/valla_fina_izq") != null and Arte.textura("casillas/valla_fina_abajo") != null, "la huerta está cercada con valla fina (%d postes, ninguno se pisa) y tiene su cancela, que se mira" % vallas)
	# ---- 6. La iglesia por dentro
	await en("alcantara", 19, 16, "arriba")
	await andar("arriba")
	await cuadros(30)
	ok(M.mapa_id == "santa_maria_almocovar" and bool(M.mapa.get("interior", false)) and str(M.mapa.get("rotulo", "")) == "IGLESIA", "por la portada se entra en Santa María de Almocóvar (%s)" % donde())
	await foto("7_iglesia_dentro")
	marca = vistos.size()
	await en("santa_maria_almocovar", 4, 2, "arriba")
	await hablar("arriba")
	await pasar_textos()
	ok(dicho("Sacristana: Santa María de Almocóvar, del siglo XIII.", marca), "la sacristana cuenta lo de la iglesia")
	var ung: int = Partida.cuantos("unguento")
	await en("santa_maria_almocovar", 8, 2, "arriba")
	await andar("arriba")
	await pasar_textos()
	await cerrar_todo()
	ok(Partida.cuantos("unguento") == ung + 1, "y detrás de la columna hay un ungüento que se coge una vez (+%d)" % (Partida.cuantos("unguento") - ung))
	await en("santa_maria_almocovar", 4, 7, "abajo")
	await andar("abajo")
	await cuadros(30)
	ok(aqui("alcantara", 19, 16), "se sale delante de la portada (%s)" % donde())
	# ---- 7. El barquero, al otro lado del puente, sigue tapando el camino
	await en("riberos_tajo", 4, 22, "arriba")
	await foto("8_riberos_barquero")
	var lucio = M.objeto_en(4, 21)
	ok(lucio != null and str(lucio.get("id", "")) == "barquero_lucio" and str(lucio.get("guion", "")) == "combate" and str(lucio.get("entrada", "")) == "jefe" and str(lucio.get("especie", "")) == "chapotin" and int(lucio.get("nivel", 0)) == 11 and str(lucio.get("equipo", "")) != "", "el tío Lucio espera nada más cruzar el puente, con su combate de jefe de siempre (Chapotín 11 y dos más)")
	ok(not camino_libre(4, 22, 4, 19) and M.objeto_en(7, 18) == null and M.objeto_en(10, 18) == null, "tapa el camino con la barca y el cesto; el camión aún no ha cruzado")
	# ---- 8. «El café de las once»: ganado el barquero, el guardia está en la terraza y el camión, en los Riberos
	Partida.poner_bandera("vencido_barquero_lucio")
	await en("riberos_tajo", 4, 22, "arriba")
	ok(camino_libre(4, 22, 4, 19) and M.objeto_en(7, 18) != null and str(M.objeto_en(7, 18).get("sprite", "")) == "casillas/camion" and not M.transitable(8, 18) and not M.transitable(9, 18) and M.objeto_en(10, 18) != null and str(M.objeto_en(10, 18).get("id", "")) == "camionero_riberos", "ganado el barquero el camino queda libre, y el camión y el camionero están ya de este lado")
	await en("riberos_tajo", 10, 19, "arriba")
	await foto("9_riberos_camion")
	marca = vistos.size()
	await hablar("arriba")
	await pasar_textos()
	ok(dicho("Camionero: Cinco minutos por el puente.", marca), "el camionero cuenta que por fin cruzó")
	var caldos: int = Partida.cuantos("caldo")
	await en("riberos_tajo", 5, 18, "derecha")
	await andar("derecha")
	await pasar_textos()
	await cerrar_todo()
	ok(Partida.cuantos("caldo") == caldos + 1 and M.objeto_en(6, 18) == null, "junto al camión hay un termo de caldo, que se coge una sola vez (+%d)" % (Partida.cuantos("caldo") - caldos))
	await en("alcantara", 9, 16, "arriba")
	await foto("10_cafe_de_las_once")
	ok(M.objeto_en(15, 7) == null and M.objeto_en(9, 9) == null and M.objeto_en(12, 9) == null and M.transitable(9, 9) and M.transitable(10, 9) and M.transitable(11, 9), "en Alcántara ya no están ni el guardia en el puente ni el camión, y por donde aparcaba se pasa")
	marca = vistos.size()
	await hablar("arriba")
	await pasar_textos()
	ok(M.objeto_en(9, 15) != null and str(M.objeto_en(9, 15).get("id", "")) == "guardia_terraza" and dicho("Guardia: ¿Que ha pasado el camión? Pues yo no lo he visto.", marca), "el guardia está sentado en la terraza y no ha visto nada")
	B.erase("vencido_barquero_lucio")
	M.sin_encuentros = 0
	Datos._noche_forzada = -1
	print("RESULTADO: %s (%d fallos)" % ["BIEN" if fallos == 0 else "MAL", fallos])
	get_tree().quit(1 if fallos > 0 else 0)
