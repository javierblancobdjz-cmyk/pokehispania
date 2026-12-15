extends Node
## Prueba del HERBARIO y el JARDÍN de Encina (15-12, solo beta; D-POKEHISPANIA-GUIA-HERBARIO, parte 2).
## Uso: godot --headless --path . -- --prueba=res://pruebas/herbario.gd --guardado=<copia de la partida de humo>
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


const Herbario = preload("res://codigo/herbario.gd")
const Estudio = preload("res://codigo/estudio.gd")
const PantallaCuaderno = preload("res://codigo/pantalla_cuaderno.gd")

func _busca(sprites: Array) -> Vector3i:
	# Una casilla del mapa con ese dibujo y un sitio pisable al lado: (x del jugador, y del jugador, dirección 0..3)
	var dirs := [["arriba", Vector2i(0, 1)], ["abajo", Vector2i(0, -1)], ["izquierda", Vector2i(1, 0)], ["derecha", Vector2i(-1, 0)]]
	for y in M.mapa["filas"].size():
		for x in str(M.mapa["filas"][y]).length():
			if sprites.has(str(M.casilla(x, y).get("sprite", ""))):
				for k in dirs.size():
					var p: Vector2i = Vector2i(x, y) + dirs[k][1]
					if M.transitable(p.x, p.y) and M.objeto_en(p.x, p.y) == null and M.objeto_en(x, y) == null:
						return Vector3i(p.x, p.y, k)
	return Vector3i(-1, -1, 0)

func _correr() -> void:
	await cuadros(5)
	P.pulsar("aceptar")  # Continuar
	await cuadros(5)
	M = P.mundo
	M.sin_encuentros = 99999
	Datos._noche_forzada = 0
	Partida.poner_bandera("cuaderno")
	var B: Dictionary = Partida.datos["banderas"]
	for k in B.keys():
		if str(k).begins_with("planta_") or str(k) in ["camara", "jardin_presentado", "premio_herbario_25", "maceta_poleo", "botanica_encina", "llave_invernadero"]:
			B.erase(k)
	Partida.datos.erase("maceta_dia")
	var NOM := ["arriba", "abajo", "izquierda", "derecha"]

	# ---------------- 1. Los datos
	var mal: Array = []
	var ps: Array = Herbario.plantas()
	for p in ps:
		if Arte.textura(str(p["dibujo"])) == null:
			mal.append(str(p["id"]) + " sin dibujo")
		if not str(p["etiqueta"]) in ["coge", "apuntada", "protegida", "venenosa"]:
			mal.append(str(p["id"]) + " etiqueta")
		for ob in p["objetos"]:
			if not Datos.objetos.has(ob):
				mal.append(str(p["id"]) + " objeto")
		if (p["casillas"] as Array).is_empty() and (p["objetos"] as Array).is_empty() and not str(p["etiqueta"]) in ["protegida", "venenosa"]:
			mal.append(str(p["id"]) + " no se puede apuntar")
	var c0: Dictionary = Herbario.cuenta()
	ok(mal.is_empty() and ps.size() == 12 and int(c0["apuntadas"]) == 0 and int(c0["total"]) == 12, "el herbario trae 12 plantas con dibujo y manera de apuntarlas; una partida de antes lo empieza vacío %s" % str(mal))

	# ---------------- 2. Mirar una encina la apunta (una vez)
	await en("dehesa_norte", 10, 10, "abajo")
	var s: Vector3i = _busca(["casillas/encina"])
	await en("dehesa_norte", s.x, s.y, NOM[s.z])
	var marca: int = await habla(NOM[s.z])
	var una: bool = Herbario.apuntada("encina") and dicho("Apuntas en el herbario: Encina.", marca)
	marca = await habla(NOM[s.z])
	ok(s.x >= 0 and una and not dicho("Apuntas en el herbario", marca), "mirar una encina la apunta en el herbario, y solo la primera vez")

	# ---------------- 3. Las que se cogen se apuntan al cogerlas
	Partida.sumar("romero", 1)
	Partida.sumar("unguento", 1)
	ok(Herbario.apuntada("romero") and not Herbario.apuntada("tomillo") and int(Herbario.cuenta()["apuntadas"]) == 2 and Herbario.etiqueta(Herbario.planta("romero")) == "SE COGE" and Herbario.etiqueta(Herbario.planta("tomillo")) == "SIN VER", "al coger romero queda apuntado (SE COGE); lo que no es planta no apunta nada")

	# ---------------- 4. La orquídea protegida: se mira; arrancarla no se puede; con cámara, foto
	await en("sierra_san_pedro", 28, 2, "derecha")
	var orq = M.objeto_en(29, 2)
	M.dir = "derecha"
	await cuadros(1)
	marca = vistos.size()
	P.pulsar("aceptar")
	await pasar_textos()
	var ops: Array = arriba().opciones.duplicate() if con_opciones() else []
	await elige(ops.find("Arrancarla"))
	await pasar_textos()
	await cerrar_todo()
	var sin_camara: bool = ops == ["Arrancarla", "Dejarla estar"] and Herbario.apuntada("orquidea") and dicho("Profesora Encina: Espera, espera. Esa no.", marca) and M.objeto_en(29, 2) != null and not Herbario.en_foto("orquidea")
	Partida.poner_bandera("camara")
	M.dir = "derecha"
	await cuadros(1)
	P.pulsar("aceptar")
	await pasar_textos()
	var ops2: Array = arriba().opciones.duplicate() if con_opciones() else []
	await foto("1_orquidea")
	await elige(ops2.find("Hacerle una foto"))
	await pasar_textos()
	await cerrar_todo()
	ok(orq != null and sin_camara and ops2.has("Hacerle una foto") and Herbario.en_foto("orquidea") and Herbario.etiqueta(Herbario.planta("orquidea")) == "PROTEGIDA · FOTO" and int(Herbario.cuenta()["fotos"]) == 1, "la orquídea del claro se apunta al mirarla; si se intenta arrancar sale la Profesora Encina y la planta sigue; con la cámara se fotografía")

	# ---------------- 5. La dedalera: solo se mira
	await en("garganta_infiernos", 23, 9, "derecha")
	marca = await habla("derecha")
	ok(Herbario.apuntada("dedalera") and dicho("Es venenosa: solo se mira.", marca) and not con_opciones() and Herbario.etiqueta(Herbario.planta("dedalera")) == "VENENOSA · SOLO MIRAR", "la dedalera de la Garganta es venenosa: se mira, se apunta y no ofrece nada más")

	# ---------------- 6. El jardín: se entra por el laboratorio; huecos de rayas y plantas apuntadas
	await en("laboratorio", 10, 5, "derecha")
	await andar("derecha", 1)
	await cuadros(6)
	await cerrar_todo()
	var en_jardin: bool = M.mapa_id == "jardin_encina"
	var llenos := 0
	var vacios := 0
	for o in M.mapa["objetos"]:
		if not M.objeto_visible(o):
			continue
		if str(o.get("sprite", "")) == "casillas/hueco_rayas":
			vacios += 1
		elif str(o.get("si_bandera", "")).begins_with("planta_"):
			llenos += 1
	await foto("2_jardin")
	ok(en_jardin and llenos == 4 and vacios == 8, "por la puerta de la derecha del laboratorio se entra al jardín: 4 plantas apuntadas con su dibujo y 8 huecos de rayas (%d y %d)" % [llenos, vacios])
	await en("jardin_encina", 2, 4, "arriba")
	var bellotas: int = Partida.cuantos("bellota")
	marca = await habla("arriba")
	ok(dicho("Cada planta que apuntas tiene aquí su sitio. Nada se arranca del campo: esto son sus fichas.", marca) and Partida.bandera("premio_herbario_25") and Partida.cuantos("bellota") == bellotas + 5 and not Partida.bandera("maceta_poleo"), "la Profesora Encina presenta el jardín la primera vez y, con el 25 %, da cinco bellotas")
	for p in ps:
		Herbario.apuntar(str(p["id"]))
	marca = await habla("arriba")
	ok(Herbario.porcentaje() == 100.0 and Partida.bandera("maceta_poleo") and Partida.bandera("botanica_encina") and Partida.bandera("llave_invernadero") and Estudio.titulo() == "Botánica de la Encina" and not dicho("Cada planta que apuntas", marca), "con el herbario entero: la maceta de poleo, el título «Botánica de la Encina» y la llave del invernadero")
	await en("jardin_encina", 2, 7, "abajo")
	var poleo: int = Partida.cuantos("poleo")
	await habla("abajo")
	await habla("abajo")
	ok(Partida.cuantos("poleo") == poleo + 1, "la maceta de poleo da una mata al día, no más")
	await en("jardin_encina", 11, 2, "arriba")
	var abierta: bool = M.objeto_en(11, 1) == null or not M.objeto_visible(M.objeto_en(11, 1))
	await andar("arriba", 2)
	await cuadros(6)
	await cerrar_todo()
	await foto("3_invernadero")
	ok(abierta and M.mapa_id == "invernadero", "con la llave, la puerta del invernadero queda libre y se entra")

	# ---------------- 7. El Cuaderno: la fila «Herbario» y su lista
	var cua := PantallaCuaderno.new()
	P.abrir(cua)
	await cuadros(2)
	while cua.sel > cua._fila_herbario():
		cua.entrada("arriba")
	await cuadros(2)
	var en_fila: bool = cua._en_herbario() and not cua.herb
	cua.entrada("aceptar")
	cua.entrada("abajo")
	cua.entrada("abajo")
	await cuadros(2)
	await foto("4_herbario")
	var dentro: bool = cua.herb and cua.sel_h == 2
	cua.entrada("cancelar")
	await cuadros(2)
	ok(en_fila and dentro and not cua.herb and P.pila.has(cua), "en el Cuaderno, la fila «Herbario» abre la lista de plantas con Aceptar, y Volver sale del herbario sin cerrar el Cuaderno")
	P.cerrar(cua)
	print("RESULTADO: %s (%d fallos)" % ["BIEN" if fallos == 0 else "MAL", fallos])
	get_tree().quit(1 if fallos > 0 else 0)
