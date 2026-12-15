extends Node
## Prueba del CUADERNO DE PALABRAS (15-12, solo beta; D-POKEHISPANIA-TAJO-ARRIBA-TEXTOS, pieza 3): diez palabras, cada
## una con quien la enseña; se apuntan al hablarle, una sola vez; el menú las lista; con las diez, Herminia da el título.
## Uso: godot --headless --path . -- --prueba=res://pruebas/palabras.gd --guardado=<copia de la partida de humo>

const MenuPausa = preload("res://codigo/menu.gd")  ## el menú de pausa: lleva «opciones» y «sel» como un diálogo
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
	return (t is Dialogo or t is MenuPausa) and not t.opciones.is_empty() and t._ultima()

func _apuntar() -> void:
	var t = arriba()
	if (t is Dialogo or t is MenuPausa) and not t.paginas.is_empty():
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


const Palabras = preload("res://codigo/palabras.gd")
const QUIEN := {"chacho": ["riberos_tajo", "pescador_riberos"], "jopo": ["riberos_tajo", "porquerillo"], "cucha": ["garrovillas", "vecina_soportales_despues"], "arrecio": ["garrovillas", "posadera_garrovillas"], "chiquinino": ["garrovillas", "nino_lagarto"], "bujero": ["jaraltajo_3", "carbonero"], "esmorecerse": ["casa_hospedera", "tia_felisa"], "farraguas": ["villarreal", "vecina_villarreal"], "chinato": ["villarreal", "eusebio_en_casa"], "repion": ["salto_gitano", "tio_juanillo"]}

func cosa_de(mapa: String, id: String) -> Dictionary:
	for o in Datos.mapa(mapa)["objetos"]:
		if str(o.get("id", "")) == id:
			return o
	return {}

func apunta(o: Dictionary) -> bool:
	var r := [false, false]
	var f := func():
		r[0] = await Palabras.al_hablar(M, o)
		r[1] = true
	f.call()
	for i in 300:
		await cuadros(2)
		_apuntar()
		if r[1]:
			break
		if not P.pila.is_empty():
			P.pulsar("aceptar")
	return r[0]

func _correr() -> void:
	await cuadros(5)
	P.pulsar("aceptar")  # Continuar
	await cuadros(5)
	M = P.mundo
	Datos._noche_forzada = 0
	M.sin_encuentros = 99999
	for b in Partida.datos["banderas"].keys():
		if str(b).begins_with("palabra_") or str(b) == "titulo_palabras":
			Partida.datos["banderas"].erase(b)
	for b in ["vencido_porquerillo", "vencido_carbonero", "lata_lucio", "pidio_una_tia_felisa"]:
		Partida.datos["banderas"].erase(b)

	# ---------------- 1. Diez palabras, cada una con quien la enseña y dicha en su frase
	var lista: Array = Palabras.lista()
	var mal: Array = []
	for p in lista:
		var id := str(p["id"])
		var o: Dictionary = cosa_de(QUIEN[id][0], QUIEN[id][1]) if QUIEN.has(id) else {}
		var frases := ""
		for k in ["texto", "texto_gana", "texto_despues"]:
			frases += " ".join(o.get(k, [])) + " "
		if o.is_empty() or str(o.get("palabra", "")) != id or not frases.to_lower().contains(str(p["palabra"]).left(5)) or str(p["significado"]) == "":
			mal.append(id)
	ok(lista.size() == 10 and mal.is_empty() and Palabras.titulo() == "Ya hablas como uno de aquí", "hay diez palabras, cada una con su significado y con un vecino que la dice %s" % str(mal))
	ok(Palabras.cuantas() == 0 and not Palabras.todas(), "al empezar el cuaderno está vacío")

	# ---------------- 2. El menú no la enseña hasta apuntar la primera
	P.abrir_menu()
	await cuadros(3)
	var antes: Array = arriba().opciones.duplicate() if con_opciones() else []
	await elige(antes.find("Cerrar"))
	await cuadros(4)
	ok(not antes.is_empty() and not antes.has("Palabras de aquí"), "sin palabras, el menú no cambia")

	# ---------------- 3. Hablando de verdad con la tía Felisa se apunta la primera
	await en("casa_hospedera", 6, 4, "arriba")
	var marca := vistos.size()
	await hablar("arriba")
	await pasar_textos()
	await cuadros(3)
	ok(Palabras.sabida("esmorecerse") and Palabras.cuantas() == 1 and dicho("Sacas el cuaderno de palabras", marca) and dicho("Palabra nueva: «esmorecerse». Quiere decir: llorar tanto que te quedas sin aire. (1 de 10)", marca), "al hablar con la tía Felisa se apunta «esmorecerse» (1 de 10)")
	marca = vistos.size()
	await hablar("arriba")
	await pasar_textos()
	ok(Palabras.cuantas() == 1 and not dicho("Palabra nueva", marca), "no se apunta dos veces")
	await cerrar_todo()

	# ---------------- 4. El porquerillo y el carbonero la enseñan al perder
	var porq := cosa_de("riberos_tajo", "porquerillo")
	ok(not await apunta(porq) and not Palabras.sabida("jopo"), "el porquerillo no enseña «jopo» hasta que pierde")
	Partida.poner_bandera("vencido_porquerillo")
	marca = vistos.size()
	ok(await apunta(porq) and Palabras.sabida("jopo") and dicho("Palabra nueva: «jopo».", marca) and dicho("(2 de 10)", marca) and not dicho("Sacas el cuaderno", marca), "al ganarle se apunta «jopo» (2 de 10)")
	Partida.poner_bandera("vencido_carbonero")

	# ---------------- 5. El menú la lista
	P.abrir_menu()
	await cuadros(3)
	var ops: Array = arriba().opciones.duplicate() if con_opciones() else []
	var k: int = ops.find("Palabras de aquí")
	ok(k >= 0 and k < ops.find("Salir al título"), "con alguna palabra, el menú trae «Palabras de aquí»")
	marca = vistos.size()
	if k >= 0:
		await elige(k)
		await pasar_textos()
		await cuadros(2)
		if con_opciones():
			await elige(arriba().opciones.find("Cerrar"))
	await cuadros(4)
	ok(dicho("Cuaderno de palabras: 2 de 10.", marca) and dicho("Jopo: lo que se le dice al gato para que se vaya.", marca) and dicho("Faltan 8.", marca), "y dentro, las apuntadas con su significado y cuántas faltan")

	# ---------------- 6. Herminia no da el título hasta tener las diez
	var herm := cosa_de("villarreal", "herminia_villarreal")
	ok(not await apunta(herm) and not Palabras.con_titulo(), "con dos palabras Herminia no da título")
	for id in QUIEN:
		await apunta(cosa_de(QUIEN[id][0], QUIEN[id][1]))
	ok(Palabras.cuantas() == 10 and Palabras.todas() and dicho("¡Ya tienes las diez palabras!", marca), "hablando con los diez vecinos se completa el cuaderno (%d)" % Palabras.cuantas())
	marca = vistos.size()
	ok(await apunta(herm) and Palabras.con_titulo() and dicho("Recibes el título «Ya hablas como uno de aquí».", marca), "con las diez, Herminia da el título")
	ok(not await apunta(herm), "y solo una vez")
	ok(str(Palabras.paginas()[0]).contains("10 de 10") and str(Palabras.paginas()[0]).contains("Título: «Ya hablas como uno de aquí»") and Palabras.paginas().size() == 11, "el cuaderno completo enseña el título y las diez")
	M.sin_encuentros = 0
	Datos._noche_forzada = -1
	print("RESULTADO: %s (%d fallos)" % ["BIEN" if fallos == 0 else "MAL", fallos])
	get_tree().quit(1 if fallos > 0 else 0)
