extends Node
## Prueba del mundo vivo, fase 2 (encargo MUNDO-VIVO, solo beta): paseos cortos. Animales sueltos y gente de la calle dan
## un paso cada pocos segundos alrededor de su sitio; nadie sale de su radio, ni pisa una salida o la casilla de delante,
## ni la del jugador, ni corta un camino; se paran con el jugador al lado; al recargar el mapa vuelven a su sitio; dentro
## de las casas nadie pasea. En las pruebas el mundo vivo está parado: aquí se le da cuerda a mano.
## Uso: godot --headless --path . -- --prueba=res://pruebas/mundo_vivo_paseos.gd --guardado=<copia de la partida de humo>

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

const CUATRO := [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]

## Casillas a las que se llega andando desde la del jugador (como diccionario Vector2i -> true).
func alcance() -> Dictionary:
	var ini := Vector2i(M.jx, M.jy)
	var visto := {ini: true}
	var cola: Array = [ini]
	var k := 0
	while k < cola.size():
		var p: Vector2i = cola[k]
		k += 1
		for v in CUATRO:
			var q: Vector2i = p + v
			if q.x < 0 or q.y < 0 or q.x >= M.ancho or q.y >= M.alto or visto.has(q):
				continue
			if M.transitable(q.x, q.y):
				visto[q] = true
				cola.append(q)
	return visto

## De lo que importa, a qué se llega: las salidas y la gente y las cosas con las que se habla (por alguna casilla de al lado).
func objetivos(al: Dictionary) -> Dictionary:
	var r := {}
	for s in M.mapa.get("salidas", []):
		if al.has(Vector2i(int(s["x"]), int(s["y"]))):
			r["salida %d,%d" % [int(s["x"]), int(s["y"])]] = true
	var objetos: Array = M.mapa.get("objetos", [])
	for i in objetos.size():
		var o: Dictionary = objetos[i]
		if not (str(o.get("tipo", "")) in ["npc", "prueba", "recoger", "cartel", "objeto"]) or not M.objeto_visible(o):
			continue
		for v in CUATRO:
			if al.has(Vector2i(int(o["x"]), int(o["y"])) + v):
				r["cosa %d" % i] = true
				break
	return r

func _correr() -> void:
	await cuadros(5)
	P.pulsar("aceptar")  # Continuar
	await cuadros(5)
	M = P.mundo
	Datos._noche_forzada = 0
	M.sin_encuentros = 99999
	Vida.rng.seed = 20261216

	# ---------------- 1. Quién pasea y quién no (Badajoz)
	M.cargar_mapa("badajoz", 30, 64, "abajo")
	await cuadros(3)
	var objetos: Array = M.mapa.get("objetos", [])
	var casa := {}
	var por_casilla := {}
	for i in objetos.size():
		var c0 := Vector2i(int(objetos[i]["x"]), int(objetos[i]["y"]))
		casa[i] = c0
		por_casilla[c0] = int(por_casilla.get(c0, 0)) + 1
	Vida.avanzar(M, 0.0)  # crea el estado de cada uno
	var radios := {}
	var mal_fijos: Array = []
	var personas := 0
	var animales := 0
	for i in objetos.size():
		if not Vida._est.has(i):
			continue
		var o: Dictionary = objetos[i]
		if o.has("circula"):
			continue  # los coches que circulan van por su carril, no pasean (mundo vivo de los coches, 15-12)
		var r: int = Vida.radio(M, o, Vida._est[i])
		radios[i] = r
		var fijo: bool = int(o.get("vista", 0)) > 0 or str(o.get("guion", "")) != "" or str(o.get("tipo", "")) in ["prueba", "recoger"] or o.has("bloquea") or o.has("se_aparta") or int(por_casilla[casa[i]]) > 1
		if fijo and r > 0:
			mal_fijos.append(str(o.get("id", o.get("sprite", ""))))
		if r > 0 and Vida.clase(o) == "persona":
			personas += 1
			if r != 1:
				mal_fijos.append("persona con radio %d" % r)
		if o.has("nada"):
			continue  # los patos del río van por todo el agua: su prueba es badajoz_paso1.gd
		if r > 0 and Vida.clase(o) == "animal":
			animales += 1
			if r != 2:
				mal_fijos.append("animal con radio %d" % r)
	ok(personas >= 5 and animales >= 1, "en Badajoz pasean %d personas (una casilla) y %d animales (dos casillas)" % [personas, animales])
	ok(mal_fijos.is_empty(), "no pasean los que tienen vista, guion, prueba, cosas que se recogen, quien tapa un paso ni quien comparte casilla %s" % str(mal_fijos))

	# ---------------- 2. Tres minutos de paseos, mirando cada cuarto de segundo
	var al0 := alcance()
	var obj0 := objetivos(al0)
	var fuera_radio := 0
	var en_salida := 0
	var encima := 0
	var en_solido := 0
	var en_hierba := 0
	var dobles := 0
	var corto := 99.0
	var ultimo := {}
	var movidos := {}
	var lejos_max := 0
	var cortes: Array = []
	var con_paso := false
	var con_trecho := false
	var t := 0.0
	for k in 720:
		var antes: int = Vida.pasos
		var donde_antes := {}
		for i in radios:
			donde_antes[i] = Vector2i(int(objetos[i]["x"]), int(objetos[i]["y"]))
		Vida.avanzar(M, 0.25)
		t += 0.25
		var ocupadas := {}
		for i in objetos.size():
			var o: Dictionary = objetos[i]
			if o.has("nada") or o.has("circula"):
				continue  # un pato del río, o un coche que circula: lo mira la prueba de los coches
			var c := Vector2i(int(o["x"]), int(o["y"]))
			if not radios.has(i):
				if c != casa[i]:
					fuera_radio += 1
				continue
			var d: int = maxi(absi(c.x - casa[i].x), absi(c.y - casa[i].y))
			lejos_max = maxi(lejos_max, d)
			if d > int(radios[i]):
				fuera_radio += 1
			if c != donde_antes[i]:
				movidos[i] = true
				if ultimo.has(i):
					corto = minf(corto, t - float(ultimo[i]))
				ultimo[i] = t
				var pv: Dictionary = Vida.pinta(M, i, o)
				con_paso = con_paso or int(pv["paso"]) > 0
				con_trecho = con_trecho or pv["mueve"].length() > 10.0
				if absi(c.x - donde_antes[i].x) + absi(c.y - donde_antes[i].y) != 1:
					fuera_radio += 1  # de una casilla en una, nunca en diagonal ni a saltos
			if c != casa[i]:
				if M._en_salida.has(c):
					en_salida += 1
				for v in CUATRO:
					if M._en_salida.has(c + v):
						en_salida += 1
				if bool(M.casilla(c.x, c.y).get("solido", false)):
					en_solido += 1
				if bool(M.casilla(c.x, c.y).get("encuentro", false)) and not bool(M.casilla(casa[i].x, casa[i].y).get("encuentro", false)):
					en_hierba += 1
				if ocupadas.has(c) or int(por_casilla.get(c, 0)) > 0 and _hay_otra(objetos, i, c):
					dobles += 1
			if c == Vector2i(M.jx, M.jy):
				encima += 1
			ocupadas[c] = true
		if k % 80 == 79:
			var ahora := objetivos(alcance())
			for clave in obj0:
				if not ahora.has(clave):
					cortes.append(clave)
					if str(clave).begins_with("cosa "):
						var oc: Dictionary = objetos[int(str(clave).substr(5))]
						print("CORTE ", clave, " ", oc.get("tipo", ""), " ", oc.get("sprite", ""), " en ", oc["x"], ",", oc["y"], " casa ", casa[int(str(clave).substr(5))], " radio ", radios.get(int(str(clave).substr(5)), -1))
	ok(Vida.pasos > 100 and movidos.size() >= 5, "en tres minutos se han dado %d pasos y han paseado %d" % [Vida.pasos, movidos.size()])
	ok(fuera_radio == 0 and lejos_max == 2, "nadie sale de su radio ni se mueve quien no pasea; lo más lejos, dos casillas")
	ok(en_salida == 0, "nadie pisa una salida ni se para delante de una puerta")
	ok(encima == 0 and dobles == 0 and en_solido == 0, "nadie pisa la casilla del jugador, ni la de otro, ni un sitio que no se pisa")
	ok(en_hierba == 0, "la gente de la calle no se mete en la hierba alta")
	ok(cortes.is_empty(), "en ningún momento se corta el paso a una salida ni a nadie con quien se hablaba (%d sitios mirados) %s" % [obj0.size(), str(cortes.slice(0, 5))])
	ok(corto >= 2.74, "entre un paso y el siguiente del mismo pasan 3 segundos o más (medido: %.2f)" % corto)
	ok(con_paso and con_trecho, "mientras da el paso se le pinta de camino y con sus dibujos de andar")
	await foto("mundo_vivo_4_paseos")
	var reloj_antes: float = Vida.reloj
	Vida.activa = true  # un rato encendido de verdad, con su propio reloj y pintando
	await cuadros(40)
	Vida.activa = false
	ok(Vida.reloj > reloj_antes and el_combate() == null and P.pila.is_empty(), "encendido de verdad, el reloj corre solo y no salta nada raro")

	# ---------------- 3. Con el jugador al lado se quedan quietos
	var cual := -1
	var sitio := Vector2i(-1, -1)
	for i in movidos:
		var c := Vector2i(int(objetos[i]["x"]), int(objetos[i]["y"]))
		for v in CUATRO:
			if M.transitable(c.x + v.x, c.y + v.y):
				cual = i
				sitio = c + v
				break
		if cual >= 0:
			break
	M.jx = sitio.x
	M.jy = sitio.y
	var estaba := Vector2i(int(objetos[cual]["x"]), int(objetos[cual]["y"]))
	for k in 240:
		Vida.avanzar(M, 0.25)
	ok(cual >= 0 and Vector2i(int(objetos[cual]["x"]), int(objetos[cual]["y"])) == estaba, "con el jugador al lado, un minuto entero sin moverse")

	# ---------------- 4. Al recargar el mapa, cada uno en su sitio
	var descolocados := 0
	for i in objetos.size():
		if Vector2i(int(objetos[i]["x"]), int(objetos[i]["y"])) != casa[i]:
			descolocados += 1
	M.cargar_mapa("badajoz", 30, 64, "abajo")
	await cuadros(3)
	var vueltos := 0
	for i in objetos.size():
		if Vector2i(int(objetos[i]["x"]), int(objetos[i]["y"])) == casa[i]:
			vueltos += 1
	ok(descolocados > 10 and vueltos == objetos.size(), "había %d fuera de su sitio; al cargar el mapa otra vez están todos en el suyo" % descolocados)
	for k in 120:
		Vida.avanzar(M, 0.25)
	Vida.a_su_sitio(M)
	vueltos = 0
	for i in objetos.size():
		if Vector2i(int(objetos[i]["x"]), int(objetos[i]["y"])) == casa[i]:
			vueltos += 1
	ok(vueltos == objetos.size(), "y el editor de mapas los devuelve a su sitio antes de abrirse")

	# ---------------- 5. «pasea» en el mapa manda
	var uno: int = movidos.keys()[0]
	objetos[uno]["pasea"] = "no"
	Vida.al_cargar(M)
	Vida.avanzar(M, 0.0)
	var r_no: int = Vida.radio(M, objetos[uno], Vida._est[uno])
	objetos[uno]["pasea"] = "3"
	Vida.al_cargar(M)
	Vida.avanzar(M, 0.0)
	var r_3: int = Vida.radio(M, objetos[uno], Vida._est[uno])
	objetos[uno]["pasea"] = "9"
	Vida.al_cargar(M)
	Vida.avanzar(M, 0.0)
	var r_9: int = Vida.radio(M, objetos[uno], Vida._est[uno])
	objetos[uno].erase("pasea")
	ok(r_no == 0 and r_3 == 3 and r_9 == 3, "«pasea: no» lo deja quieto, «pasea: 3» le da tres casillas y más de tres no se admite")

	# ---------------- 6. Dentro de las casas nadie pasea
	M.cargar_mapa("bar_ribera", 5, 6, "arriba")
	await cuadros(3)
	var pasos_antes: int = Vida.pasos
	var giros_antes: int = Vida.giros
	for k in 240:
		Vida.avanzar(M, 0.25)
	ok(Vida.pasos == pasos_antes and Vida.giros > giros_antes, "en el bar, un minuto: nadie pasea, pero se giran y respiran")

	M.sin_encuentros = 0
	Datos._noche_forzada = -1
	print("RESULTADO: %s (%d fallos)" % ["BIEN" if fallos == 0 else "MAL", fallos])
	get_tree().quit(1 if fallos > 0 else 0)

## ¿Hay en c otra cosa a la vista, además de la número i?
func _hay_otra(objetos: Array, i: int, c: Vector2i) -> bool:
	for j in objetos.size():
		if j != i and int(objetos[j]["x"]) == c.x and int(objetos[j]["y"]) == c.y:
			return true
	return false
