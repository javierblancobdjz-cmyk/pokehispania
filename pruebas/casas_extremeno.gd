extends Node
## Prueba de las casas con puerta y gente dentro que habla en extremeño (D-POKEHISPANIA-TODOS-HASTA-ALCANTARA, 14-12).
## Uso: godot --headless --path . -- --prueba=res://pruebas/casas_extremeno.gd --guardado=<copia de la partida que deja humo.gd> --semilla=7
## Con ventana y --cap=<carpeta> [--pref=<prefijo>] deja una captura de cada interior.
## En cada una de las 11 casas nuevas: se entra ANDANDO por la puerta desde la casilla de debajo, se va andando hasta cada
## persona y se habla con ella (tienen que salir todas sus pantallas, y nadie más entra en escena), se cogen los regalos
## (una sola vez) y se sale andando por el felpudo, que deja delante de la puerta. Lo que la prueba FUERZA A MANO:
##  - se coloca delante de cada puerta con cargar_mapa (que a esa casilla se llega andando lo comprueba mapas.py);
##  - sube el equipo a nivel 30, por si algo salta por el camino.
## Además mira TODOS los mapas de fuera: no queda ninguna casa (tejado con fachada) sin puerta que lleve a un interior.

const Dialogo = preload("res://codigo/dialogo.gd")
const Combate = preload("res://codigo/combate.gd")
const PantallaRegion = preload("res://codigo/pantalla_region.gd")
const PantallaCuaderno = preload("res://codigo/pantalla_cuaderno.gd")
const Alimana = preload("res://codigo/alimana.gd")
const Creador = preload("res://codigo/creador.gd")
const UI = preload("res://codigo/ui.gd")


var P
var M
var fallos := 0
var vistos: Array = []   ## todas las pantallas de texto que han salido, en orden
var _apuntadas := {}
var pasos_dados := 0
var evitar: Array = []   ## casillas que la prueba no pisa: las que arrancan la misión 13 de la historia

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

## Pasa textos hasta que no quede nada en pantalla, haya que elegir algo o se abra un combate.
func pasar_textos() -> void:
	for i in 900:
		await cuadros(2)
		_apuntar()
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

## Lleva un combate hasta el final atacando siempre. Devuelve el resultado.
func combatir() -> String:
	var c = el_combate()
	if c == null:
		return "sin_combate"
	var res := [""]
	c.terminado.connect(func(r): res[0] = r)
	for i in 6000:
		if res[0] != "":
			break
		_apuntar()
		if con_opciones():
			await elige(0)  # Luchar, y luego el primer ataque
		else:
			P.pulsar("aceptar")
			await cuadros(2)
	for i in 900:      # lo que se dice después
		await cuadros(2)
		_apuntar()
		if P.pila.is_empty() and not M.bloqueado and not M.moviendo:
			break
		if not P.pila.is_empty():
			P.pulsar("aceptar")
	return res[0]

# ---------------------------------------------------------------- andar

## Camino de pasos hasta (x,y) por donde el juego deja. No pisa salidas (salvo que sean el destino) ni las casillas de «evitar».
func camino(x: int, y: int) -> Variant:
	var ini := Vector2i(M.jx, M.jy)
	var fin := Vector2i(x, y)
	if ini == fin:
		return []
	var previo := {ini: null}
	var cola: Array = [ini]
	while not cola.is_empty():
		var p: Vector2i = cola.pop_front()
		for d in ["arriba", "abajo", "izquierda", "derecha"]:
			var q: Vector2i = p + M.VEC[d]
			if not M.transitable(q.x, q.y) or previo.has(q):
				continue
			if q != fin and (M._en_salida.has(q) or (M.mapa_id == "caceres" and evitar.has(q))):
				continue
			previo[q] = [p, d]
			if q == fin:
				var r: Array = []
				var k: Vector2i = q
				while previo[k] != null:
					r.push_front(previo[k][1])
					k = previo[k][0]
				return r
			cola.append(q)
	return null

## Anda hasta (x,y), pasando los textos que salten. Devuelve "llega", "sin_camino" o "mapa" (ha cruzado una salida).
func ir_a(x: int, y: int) -> String:
	var c = camino(x, y)
	if c == null:
		return "sin_camino"
	var mapa0: String = M.mapa_id
	for d in c:
		M.paso(d)   # sin esperar: lo que salte lo lleva la prueba
		pasos_dados += 1
		await cuadros(1)
		if not P.pila.is_empty() or M.bloqueado:
			await pasar_textos()
		if M.mapa_id != mapa0:
			return "mapa"
	return "llega" if M.jx == x and M.jy == y else "sin_camino"

## Choca contra lo que haya hacia d (o da el paso, si no hay nada) y pasa los textos.
func tocar(d: String) -> void:
	M.paso(d)
	pasos_dados += 1
	await cuadros(1)
	await pasar_textos()

## Va a (x,y), se gira hacia d y pulsa «Hablar · Ver».
func ir_y_hablar(x: int, y: int, d: String) -> String:
	var r: String = await ir_a(x, y)
	if r != "llega":
		return r
	M.mover(d)   # delante hay alguien: solo se gira
	await cuadros(1)
	P.pulsar("aceptar")
	await pasar_textos()
	return "llega"

func aqui(mapa: String, x: int, y: int) -> bool:
	return M.mapa_id == mapa and M.jx == x and M.jy == y

func donde() -> String:
	return "%s %d,%d" % [M.mapa_id, M.jx, M.jy]

func cosa(id: String) -> Dictionary:
	for o in M.mapa.get("objetos", []):
		if str(o.get("id", "")) == id and M.objeto_visible(o):
			return o
	return {}

func _textos_de(v) -> Array:
	if v is Array:
		return v
	var r: Array = []
	for t in str(v).split("|"):
		if t.strip_edges() != "":
			r.append(t.strip_edges())
	return r

## Entra andando por la puerta (px,py) de Cáceres, desde la casilla de debajo. Comprueba mapa, rótulo y sitio de la región.

func cuantos(id: String) -> int:
	return Partida.cuantos(id)

const NUEVAS := [
	["casa_corchero", "alburquerque", 15, 3], ["casa_cuesta", "alburquerque", 12, 7], ["casa_sabina", "alburquerque", 25, 16], ["casa_pastores", "alburquerque", 2, 16],
	["casa_cantero", "alcantara", 6, 10], ["casa_benita", "alcantara", 22, 10], ["casa_nicasio", "alcantara", 25, 15], ["casa_lucrecia", "alcantara", 4, 17],
	["casa_marcial", "merida", 22, 20], ["casa_maestra", "merida", 34, 12], ["cortijo", "dehesa_norte", 3, 14]]
## Castúo ligero (fichas de personajes, 14-12): nada de las formas fuertes que Javier quitó. Giros sueltos sí valen
## («sentao», «chacho», «cucha», «chiquinino», «criatura», «poquino»).
const PROHIBIDAS := [" er ", "Er ", " der ", " ar ", " pa ", "Pa ", " mu ", "Mu ", "ondi", "jac", "jiz", "jic", "eht", "aht", "iht", "oht", "dicin", "dicim", "Mia tú", "mia tú", "mejol", "comel", "cogel", " vel ", "decí ", "probá", "dende", "naide", "asina", "asín", "agüel", "Agüel", " to ", "toas", " tos "]

func captura(nombre: String) -> void:
	if not Partida.args.has("cap") or DisplayServer.get_name() == "headless":
		return
	await cuadros(4)
	get_viewport().get_texture().get_image().save_png(str(Partida.args["cap"]).path_join(str(Partida.args.get("pref", "")) + nombre + ".png"))

func mapa_de(id: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://datos/mapas/%s.json" % id))

## Casilla libre junto a (x,y) a la que se llega andando, y hacia dónde mirar desde ella. [] si no hay.
func junto_a(x: int, y: int) -> Array:
	for par in [[0, 1, "arriba"], [0, -1, "abajo"], [-1, 0, "derecha"], [1, 0, "izquierda"]]:
		var q := Vector2i(x + par[0], y + par[1])
		if q == Vector2i(M.jx, M.jy) or (M.transitable(q.x, q.y) and not M._en_salida.has(q) and camino(q.x, q.y) != null):
			return [q.x, q.y, par[2]]
	return []

func _correr() -> void:
	await cuadros(5)
	P.pulsar("aceptar")  # Continuar
	await cuadros(5)
	M = P.mundo
	Datos._noche_forzada = 0
	for ind in Partida.datos["equipo"]:
		ind["nivel"] = 30
		Alimana.curar(ind)

	# ---- 1. En ningún mapa de fuera queda una casa sin puerta
	var region: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://datos/region.json"))
	var sin_puerta: Array = []
	var puertas_mal: Array = []
	var n_casas := 0
	var dir := DirAccess.open("res://datos/mapas")
	var ids: Array = []
	for f in dir.get_files():
		if f.ends_with(".json"):
			ids.append(f.get_basename())
	ids.sort()
	for id in ids:
		var m: Dictionary = mapa_de(id)
		if bool(m.get("interior", false)):
			continue
		var filas: Array = m["filas"]
		var vista := {}
		for y in filas.size():
			for x in str(filas[y]).length():
				if not "T#PW".contains(str(filas[y])[x]) or vista.has(Vector2i(x, y)):
					continue
				var grupo: Array = [Vector2i(x, y)]
				vista[Vector2i(x, y)] = true
				var k := 0
				while k < grupo.size():
					var c: Vector2i = grupo[k]
					k += 1
					for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
						var q: Vector2i = c + d
						if q.y >= 0 and q.y < filas.size() and q.x >= 0 and q.x < str(filas[q.y]).length() and not vista.has(q) and "T#PW".contains(str(filas[q.y])[q.x]):
							vista[q] = true
							grupo.append(q)
				var tejado := 0
				var fachada := 0
				var puertas: Array = []
				for c in grupo:
					var l: String = str(filas[c.y])[c.x]
					if l == "T":
						tejado += 1
					elif l == "P":
						puertas.append(c)
					else:
						fachada += 1
				if tejado < 4 or fachada + puertas.size() < 2:
					continue    # un campanario o un tejadillo suelto no es una casa
				n_casas += 1
				if puertas.is_empty():
					sin_puerta.append("%s %d,%d" % [id, x, y])
				for c in puertas:
					var lleva := ""
					for s in m["salidas"]:
						if int(s["x"]) == c.x and int(s["y"]) == c.y:
							lleva = str(s["a"])
					if lleva == "" or not bool(mapa_de(lleva).get("interior", false)):
						puertas_mal.append("%s %d,%d" % [id, c.x, c.y])
	ok(sin_puerta.is_empty() and puertas_mal.is_empty() and n_casas >= 19, "las %d casas de los mapas de fuera tienen puerta, y cada puerta lleva a un interior (sin puerta: %s; puerta que no lleva a un interior: %s)" % [n_casas, str(sin_puerta), str(puertas_mal)])

	# ---- 2. Las 11 casas nuevas, una a una
	var personas := 0
	var frases := 0
	var regalos := 0
	for casa in NUEVAS:
		var id: String = casa[0]
		var fuera: String = casa[1]
		var px: int = casa[2]
		var py: int = casa[3]
		var datos: Dictionary = mapa_de(id)
		M.cargar_mapa(fuera, px, py + 1, "abajo")
		await cuadros(3)
		await pasar_textos()
		var puerta: bool = "P34".contains(M.letra(px, py)) and aqui(fuera, px, py + 1)
		await tocar("arriba")
		var reg := PantallaRegion.new()
		P.abrir(reg)
		await cuadros(2)
		var sitio: String = reg.sitio_actual()
		P.cerrar(reg)
		await cuadros(2)
		ok(puerta and aqui(id, 4, 6) and str(M.mapa.get("rotulo", "")) != "" and M.rotulo_t > 0.0 and bool(M.mapa.get("interior", false)) and sitio == str(datos["region"]) and (region["sitios"][sitio]["mapas"] as Array).has(id),
			"%s: se entra andando por la puerta %d,%d de %s; sale el rótulo «%s» y el mapa de la región sigue en «%s» (%s)" % [id, px, py, fuera, str(M.mapa.get("rotulo", "")), sitio, donde()])
		await captura(id)
		var gente := 0
		for o in datos["objetos"]:
			var tipo: String = str(o.get("tipo", ""))
			var ox := int(o["x"])
			var oy := int(o["y"])
			if tipo == "npc":
				gente += 1
				personas += 1
				var sitio_p: Array = junto_a(ox, oy)
				var marca := vistos.size()
				var n_cosas: int = (M.mapa["objetos"] as Array).size()
				var r := "sin_camino"
				if not sitio_p.is_empty():
					r = await ir_y_hablar(sitio_p[0], sitio_p[1], sitio_p[2])
				var pags: Array = _textos_de(o.get("texto", ""))
				var todas := r == "llega" and pags.size() >= 1 and pags.size() <= 3 and vistos.size() - marca == pags.size()
				var con_rasgo := 0
				for pag in pags:
					if not dicho(str(pag), marca):
						todas = false
					var tiene := true
					for mala in PROHIBIDAS:
						if (" " + str(pag) + " ").contains(mala):
							tiene = false
					if tiene:
						con_rasgo += 1
					if str(pag).length() > 190:
						todas = false
				frases += pags.size()
				var quieta: bool = M.objeto_en(ox, oy) != null and (M.mapa["objetos"] as Array).size() == n_cosas
				ok(todas and con_rasgo == pags.size() and quieta and P.pila.is_empty() and not M.bloqueado, "%s: se llega andando hasta %s y dice sus %d pantallas, todas en castúo ligero (sin las formas fuertes), sin que entre nadie más (%s)" % [id, str(o.get("nombre", "")), pags.size(), r])
			elif tipo == "objeto":
				regalos += 1
				var que: String = str(o["objeto"])
				var antes: int = cuantos(que)
				var sitio_o: Array = junto_a(ox, oy)
				var marca2 := vistos.size()
				var r2 := "sin_camino"
				if not sitio_o.is_empty():
					r2 = await ir_a(sitio_o[0], sitio_o[1])
					await tocar(sitio_o[2])
				var dado: int = cuantos(que) - antes
				await tocar(sitio_o[2] if not sitio_o.is_empty() else "arriba")   # ya no está: se pisa la casilla y no da nada más
				ok(r2 == "llega" and dado == int(o.get("cantidad", 1)) and dicho(str(_textos_de(o["texto"])[0]), marca2) and cuantos(que) - antes == dado and M.objeto_en(ox, oy) == null,
					"%s: el regalo (%s) se coge una sola vez, con su texto (+%d)" % [id, que, dado])
			elif tipo == "cosa" or tipo == "invisible":
				var sitio_c: Array = junto_a(ox, oy)
				var marca3 := vistos.size()
				var r3 := "sin_camino"
				if not sitio_c.is_empty():
					r3 = await ir_y_hablar(sitio_c[0], sitio_c[1], sitio_c[2])
				ok(r3 == "llega" and dicho(str(_textos_de(o["texto"])[0]), marca3) and not M.transitable(ox, oy), "%s: lo de %d,%d se mira («%s…») y no se pisa" % [id, ox, oy, str(_textos_de(o["texto"])[0]).left(40)])
		var r4: String = await ir_a(4 if M.jx <= 4 else 5, 7)
		ok(gente >= 1 and gente <= 2 and r4 == "mapa" and aqui(fuera, px, py + 1) and M.dir == "abajo", "%s: %d persona(s) dentro; se sale andando por el felpudo y se queda delante de la puerta (%s)" % [id, gente, donde()])
	ok(personas >= 11 and regalos == 3, "en total: %d personas, %d pantallas de texto y %d regalos en las 11 casas nuevas" % [personas, frases, regalos])

	# ---- 3. Los regalos no vuelven al entrar otra vez, y la cortijera ya no dice que el cortijo está cerrado
	M.cargar_mapa("casa_sabina", 4, 6, "arriba")
	await cuadros(3)
	ok(M.objeto_en(8, 5) == null, "al volver a casa de la tía Sabina el tarro ya no está")
	M.cargar_mapa("dehesa_norte", 6, 16, "arriba")
	await cuadros(3)
	var marca4 := vistos.size()
	P.pulsar("aceptar")
	await pasar_textos()
	ok(dicho("está abierto", marca4) and not dicho("cerrado", marca4), "la cortijera dice que el cortijo está abierto")

	# ---- 4. Una partida guardada donde ahora hay una casa (Alcántara 21,9, con el mapa rehecho el 15-12) no se queda atrapada al continuar
	var antes_mis: String = JSON.stringify(Partida.datos["misiones"])
	M.cargar_mapa("alcantara", 21, 9, "abajo")
	var movido: bool = M.desatascar()
	ok(movido and M.mapa_id == "alcantara" and M.transitable(M.jx, M.jy) and camino(22, 11) != null and JSON.stringify(Partida.datos["misiones"]) == antes_mis, "partida guardada en Alcántara 21,9 (ahora pared): al continuar aparece al lado, en %s, y puede andar; las misiones, intactas" % donde())
	M.cargar_mapa("alcantara", 5, 12, "abajo")
	ok(not M.desatascar() and aqui("alcantara", 5, 12), "una partida guardada en un sitio normal se queda donde estaba")

	print("       (pasos andados: %d)" % pasos_dados)
	print("RESULTADO: %s (%d fallos)" % ["BIEN" if fallos == 0 else "MAL", fallos])
	get_tree().quit()
