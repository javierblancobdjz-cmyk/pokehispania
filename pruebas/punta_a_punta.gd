extends Node
## Prueba DE PUNTA A PUNTA (D-POKEHISPANIA-PRUEBA-PUNTA-A-PUNTA, Javier 16-12): empieza una partida nueva, sin creador, y sigue
## la historia principal hasta cruzar a Alcántara, ANDANDO casilla a casilla con las vallas, cancelas, misiones y condiciones
## de verdad. No lleva escrito el recorrido: en cada momento va a donde el propio juego dice que está el paso siguiente
## (Misiones.paso_siguiente, lo mismo que enseñan el mapa y «Ahora toca»). Si algo no se puede cumplir, FALLA y dice qué misión
## es, dónde está el jugador, a dónde no llega y qué le tapa el paso. Así un tramo nuevo entra solo: basta cambiar META.
## Uso: godot --headless --path . -- --prueba=res://pruebas/punta_a_punta.gd --guardado=<fichero que NO exista> --semilla=7
##   --medir=1  en vez de forzar el nivel, juega con la experiencia y los encuentros de verdad (los combates se ganan siempre) y
##              dice con qué nivel se llega a cada mapa: de ahí sale datos/niveles.json (curva_dificultad.gd)
##   --hasta=<id de misión>  para en otra misión (por defecto, META)
## Hay que pasarla antes de CADA publicación, sobre la beta y sobre la de todos (herramientas/publicar_web.sh la pasa).
## Lo que FUERZA (no lo juega): equipo a nivel 30 (aquí se miran los pasos, no el equilibrio: eso es curva_dificultad.gd),
## encuentros de la hierba apagados menos al capturar, y 60 redes finas cuando hay que capturar.

const Dialogo = preload("res://codigo/dialogo.gd")
const Combate = preload("res://codigo/combate.gd")
const Alimana = preload("res://codigo/alimana.gd")
const META := "barquero_del_tajo"      ## última misión de la historia que se comprueba
const META_MAPA := "alcantara"         ## y mapa en el que hay que poder entrar al cumplirla
const DIRS := ["arriba", "abajo", "izquierda", "derecha"]

var P
var M
var fallos := 0
var pasos := 0
var combates := 0
var ultimos: Array = []   ## las últimas frases dichas, para contar dónde se ha quedado
var medir := false
var _visto := {}
var cortadas := {}        ## salidas a las que no se ha podido llegar en este paso de la historia: "mapa x,y" -> true

func ok(c: bool, t: String) -> void:
	print(("OK     " if c else "FALLO  ") + t)
	if not c: fallos += 1

func _ready() -> void:
	P = get_parent()
	_correr.call_deferred()

func cuadros(n: int = 1) -> void:
	for i in n: await get_tree().process_frame

func arriba():
	return P.pila.back() if not P.pila.is_empty() else null

func el_combate():
	for n in P.pila:
		if n is Combate: return n
	return null

func donde() -> String:
	return "%s %d,%d" % [M.mapa_id, M.jx, M.jy]

func _apuntar() -> void:
	var t = arriba()
	if t is Dialogo and not t.paginas.is_empty():
		var s := str(t.paginas[t.i])
		if ultimos.is_empty() or ultimos.back() != s:
			ultimos.append(s)
			if ultimos.size() > 3: ultimos.pop_front()

## Acepta todo lo que salga (textos, fichas, preguntas: siempre la primera respuesta) y gana los combates, hasta quedar libre.
func libre(captura: String = "") -> String:
	var res := ""
	for i in 9000:
		await cuadros(2)
		_apuntar()
		var c = el_combate()
		if c != null:
			res = await combatir(c, captura)
			continue
		if P.pila.is_empty():
			if not M.bloqueado and not M.moviendo and M._alerta == null: return res
			continue
		var t = arriba()
		if t is Dialogo and not t.opciones.is_empty() and t._ultima():
			t.sel = 0
			t.cerrado.emit(0)
		else:
			P.pulsar("aceptar")
	ok(false, "se queda colgado en %s con una pantalla abierta (%s) · últimas frases: %s" % [donde(), str(arriba()), str(ultimos)])
	return "colgado"

func combatir(c, captura: String) -> String:
	combates += 1
	if medir and not c.salvaje:
		print("RIVAL  %s «%s» de nivel %d; se llega con %s" % [M.mapa_id, str(c.rival.get("mote", "")) if str(c.rival.get("mote", "")) != "" else str(c.rival["especie"]), int(c.rival["nivel"]), str(Partida.datos["equipo"].map(func(i): return int(i["nivel"])))])
	var res := [""]
	c.terminado.connect(func(r): res[0] = r)
	var caza: bool = captura != "" and str(c.rival["especie"]) == captura
	for i in 9000:
		if res[0] != "": break
		_apuntar()
		var t = arriba()
		if medir and res[0] == "":
			if int(c.rival["vida"]) > 1: c.rival["vida"] = 1
			for ind in Partida.datos["equipo"]: ind["vida"] = Alimana.vida_max(ind)
		if t is Dialogo and not t.opciones.is_empty() and t._ultima():
			if caza:
				for ind in Partida.datos["equipo"]: Alimana.curar(ind)
			var k := 1 if caza and str(t.opciones[0]) == "Luchar" else 0
			t.sel = k
			t.cerrado.emit(k)
			await cuadros(2)
		else:
			P.pulsar("aceptar")
			await cuadros(2)
	fuerte()
	return res[0]

func fuerte() -> void:
	for ind in Partida.datos["equipo"]:
		if not medir: ind["nivel"] = maxi(30, int(ind["nivel"]))
		Alimana.curar(ind)

# ---------------------------------------------------------------- andar

## Todo lo que se alcanza andando por este mapa desde donde está el jugador: casilla -> [casilla anterior, paso].
func alcance(desde = null) -> Dictionary:
	var ini: Vector2i = desde if desde != null else Vector2i(M.jx, M.jy)
	var previo := {ini: null}
	var cola: Array = [ini]
	while not cola.is_empty():
		var p: Vector2i = cola.pop_front()
		if p != ini and M._en_salida.has(p): continue
		for d in DIRS:
			var q: Vector2i = M.destino_paso(p.x, p.y, d)
			if q.x < 0 or previo.has(q): continue
			previo[q] = [p, d]
			cola.append(q)
	return previo

func camino(previo: Dictionary, fin: Vector2i) -> Array:
	var r: Array = []
	while previo[fin] != null:
		r.push_front(previo[fin][1])
		fin = previo[fin][0]
	return r

## Anda hasta esa casilla; lo que salte por el camino se resuelve y se sigue. false si no hay camino. Si cruza a otro mapa, para.
func ir_a(x: int, y: int) -> bool:
	var mapa0: String = M.mapa_id
	for intento in 25:
		if M.mapa_id != mapa0 or (M.jx == x and M.jy == y): return true
		var previo := alcance()
		if not previo.has(Vector2i(x, y)): return false
		for d in camino(previo, Vector2i(x, y)):
			if not medir: M.sin_encuentros = 9
			if medir and not _visto.has(M.mapa_id):
				_visto[M.mapa_id] = true
				print("NIVEL  %s %s combates=%d" % [M.mapa_id, str(Partida.datos["equipo"].map(func(i): return "%s:%d" % [i["especie"], int(i["nivel"])])), combates])
			var antes := Vector2i(M.jx, M.jy)
			M.paso(d)
			pasos += 1
			await cuadros(1)
			if not P.pila.is_empty() or M.bloqueado or M._alerta != null:
				await libre()
				break
			if M.mapa_id != mapa0: return true
			if Vector2i(M.jx, M.jy) == antes: break
	return M.mapa_id != mapa0 or (M.jx == x and M.jy == y)

## Mapas a los que lleva el juego desde ese, sin contar las salidas que ya se sabe que están cortadas: distancia a «fin» de cada uno.
func distancias(fin: String) -> Dictionary:
	var entra := {}
	for id in _todos_los_mapas():
		for s in Datos.mapa(id).get("salidas", []):
			if cortadas.has("%s %d,%d" % [id, int(s["x"]), int(s["y"])]): continue
			var a := str(s.get("a", ""))
			if not entra.has(a): entra[a] = {}
			entra[a][id] = true
	var dist := {fin: 0}
	var cola: Array = [fin]
	while not cola.is_empty():
		var id = cola.pop_front()
		for de in entra.get(id, {}):
			if not dist.has(de):
				dist[de] = dist[id] + 1
				cola.append(de)
	return dist

var cortes: Array = []    ## dónde se ha encontrado el paso cerrado en este intento, y qué lo tapaba
var _mapas: Array = []
func _todos_los_mapas() -> Array:
	if _mapas.is_empty():
		for f in DirAccess.get_files_at("res://datos/mapas"):
			if f.ends_with(".json"): _mapas.append(f.get_basename())
	return _mapas

## Va andando al mapa «fin» por las salidas de verdad. Si una salida no se alcanza, la da por cortada y busca otra vuelta.
func ir_al_mapa(fin: String) -> bool:
	cortes.clear()
	for intento in 300:
		if M.mapa_id == fin: return true
		var dist := distancias(fin)
		var previo := alcance()
		var mejor: Array = []
		for s in M.mapa.get("salidas", []):
			var c := Vector2i(int(s["x"]), int(s["y"]))
			var clave := "%s %d,%d" % [M.mapa_id, c.x, c.y]
			if cortadas.has(clave) or not dist.has(str(s["a"])): continue
			if not previo.has(c):
				cortadas[clave] = true
				cortes.append("la salida de %s a %s (%d,%d): %s" % [M.mapa_id, str(s["a"]), c.x, c.y, tapones()])
				continue
			var vale: int = int(dist[str(s["a"])]) * 10000 + camino(previo, c).size()
			if mejor.is_empty() or vale < mejor[0]: mejor = [vale, c, str(s["a"])]
		if mejor.is_empty():
			if await abrirse_paso(): continue
			return false
		var de: String = M.mapa_id
		if not await ir_a(mejor[1].x, mejor[1].y) or M.mapa_id == de:
			cortadas["%s %d,%d" % [de, mejor[1].x, mejor[1].y]] = true
	return false

## ¿Se puede pisar esa casilla, o ponerse a su lado, desde donde llega «previo»?
func al_lado(previo: Dictionary, x: int, y: int) -> bool:
	for v in [Vector2i(0, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 0), Vector2i(-1, 0)]:
		if previo.has(Vector2i(x, y) + v): return true
	return false

## Sigue las huellas que haya en el mapa, de una en una y por su orden, como pide el juego (sierra de San Pedro).
func seguir_huellas() -> bool:
	var h: Array = M._huellas()
	if h.is_empty(): return false
	for o in h:
		if not M.objeto_visible(o): break
		var previo := alcance()
		var fin := Vector2i(-1, -1)
		var dist := 1 << 30
		for c in previo:
			var lejos := maxi(absi(c.x - int(o["x"])), absi(c.y - int(o["y"])))
			if lejos <= 1 and not M._en_salida.has(c) and camino(previo, c).size() < dist:
				dist = camino(previo, c).size()
				fin = c
		if fin.x < 0 or not await ir_a(fin.x, fin.y): return false
	return true

## El sitio está en este mismo mapa, pero al otro lado: se sale por una puerta y se vuelve a entrar por otra (la cueva del lince).
func rodeo(x: int, y: int) -> bool:
	var aqui: String = M.mapa_id
	var previo := alcance()
	for s in M.mapa.get("salidas", []):
		if not previo.has(Vector2i(int(s["x"]), int(s["y"]))) or str(s["a"]) == aqui: continue
		for v in Datos.mapa(str(s["a"])).get("salidas", []):
			if str(v["a"]) != aqui or not al_lado(alcance(Vector2i(int(v["ax"]), int(v["ay"]))), x, y): continue
			if not await ir_a(int(s["x"]), int(s["y"])) or M.mapa_id == aqui: return false
			if await ir_a(int(v["x"]), int(v["y"])) and M.mapa_id == aqui: return true
			return false
	return false

var _tocadas := {}
## Atascado: habla o choca, una vez por paso de la historia, con lo que se alcanza y tapa (entrenadores, pruebas, cosas que se cogen).
func abrirse_paso() -> bool:
	var previo := alcance()
	for o in M.mapa.get("objetos", []):
		if not M.objeto_visible(o): continue
		if not (str(o.get("guion", "")) == "combate" or str(o.get("tipo", "")) in ["prueba", "recoger", "objeto"]): continue
		var clave := "%s %s,%s" % [M.mapa_id, o["x"], o["y"]]
		if _tocadas.has(clave): continue
		_tocadas[clave] = true
		if await tocar(int(o["x"]), int(o["y"])):
			cortadas.clear()
			return true
	return false

## Qué tapa el paso: las cosas que no se pisan pegadas a lo que se alcanza (vallas, cancelas, gente en medio).
func tapones() -> String:
	var r: Array = []
	var previo := alcance()
	for o in M.mapa.get("objetos", []):
		if not M.objeto_visible(o) or M.transitable(int(o["x"]), int(o["y"])): continue
		for v in [Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 0), Vector2i(-1, 0)]:
			var c := Vector2i(int(o["x"]), int(o["y"]))
			if previo.has(c + v) and (M._en_salida.has(c) or (not previo.has(c - v) and M.letra(c.x - v.x, c.y - v.y) != "" and not bool(M.casilla(c.x - v.x, c.y - v.y).get("solido", false)))):
				r.append("%s en %d,%d%s" % [str(o.get("id", o.get("nombre", o.get("sprite", o["tipo"])))), c.x, c.y, (" (se va con «%s»)" % o["si_no_bandera"]) if o.has("si_no_bandera") else ""])
				break
	return "nada puesto en medio: es el propio mapa" if r.is_empty() else ", ".join(r.slice(0, 6))

## Se pone al lado de (x,y) (o al otro lado de un mostrador) y le habla; si no hay nadie que pararse a hablar, la pisa.
func tocar(x: int, y: int) -> bool:
	if M.transitable(x, y): return await ir_a(x, y)
	var mapa0: String = M.mapa_id
	for intento in 6:
		var previo := alcance()
		var mejor: Array = []
		for d in DIRS:
			var v: Vector2i = M.VEC[d]
			var c := Vector2i(x, y) - v
			if previo.has(c) and not M._en_salida.has(c):
				var n := camino(previo, c).size()
				if mejor.is_empty() or n < mejor[0]: mejor = [n, c, d]
		if mejor.is_empty(): return false
		if not await ir_a(mejor[1].x, mejor[1].y): return false
		if M.mapa_id != mapa0: return true
		if Vector2i(M.jx, M.jy) != mejor[1]: continue
		var o = M.objeto_en(x, y)
		if o == null: return true   # se ha ido mientras se llegaba (la historia ha avanzado)
		var red: String = str(o.get("especie", "")) if str(o.get("captura", "")) == "si" else ""   # a Barrigón hay que cogerlo con la red
		if red != "":
			Partida.datos["objetos"]["red"] = 0
			Partida.datos["objetos"]["red_fina"] = 60
		M.dir = mejor[2]
		await cuadros(1)
		P.pulsar("aceptar")
		await libre(red)
		return true
	return false

## Busca en esa hierba hasta capturar la especie.
func cazar(especie: String, letra: String) -> bool:
	var r: bool = await _cazar(especie, letra)
	Datos._noche_forzada = -1
	return r

func _cazar(especie: String, letra: String) -> bool:
	# Las que solo salen de noche (los rayones del parque): se hace de noche, que es cuando las encontraría el jugador.
	var zona := str(M.mapa.get("encuentros", {}).get(letra, ""))
	var suyas: Array = Datos.encuentros.get(zona, []).filter(func(e): return str(e["id"]) == especie)
	if not suyas.is_empty() and suyas.all(func(e): return bool(e.get("solo_noche", false))):
		print("AVISO  %s solo sale de noche en %s: la prueba hace de noche" % [especie, M.mapa_id])
		Datos._noche_forzada = 1
	for vuelta in 400:
		var previo := alcance()
		var fin := Vector2i(-1, -1)
		var dist := 1 << 30
		for c in previo:
			if M.letra(c.x, c.y) == letra and c != Vector2i(M.jx, M.jy) and (M.letra(c.x + 1, c.y) == letra or M.letra(c.x - 1, c.y) == letra):
				var n := camino(previo, c).size()
				if n < dist:
					dist = n
					fin = c
		if fin.x < 0: return false
		Partida.datos["objetos"]["red"] = 0
		Partida.datos["objetos"]["red_fina"] = 60
		if M.letra(M.jx, M.jy) != letra:
			if not await ir_a(fin.x, fin.y): return false
		for n in 40:
			var dirs := DIRS.filter(func(d):
				var q: Vector2i = M.destino_paso(M.jx, M.jy, d)
				return q.x >= 0 and M.letra(q.x, q.y) == letra)
			if dirs.is_empty(): break
			M.sin_encuentros = 0
			M.paso(dirs[n % dirs.size()])
			pasos += 1
			await cuadros(1)
			if not P.pila.is_empty() or M.bloqueado:
				if await libre(especie) == "captura": return true
				if str(Partida.datos["cuaderno"].get(especie, "")) == "capturada" and _tengo(especie): return true
	return false

func _tengo(especie: String) -> bool:
	return (Partida.datos["equipo"] + Partida.datos["caja"]).any(func(i): return i["especie"] == especie)

## La guía puede equivocarse de sitio si una persona está en dos mapas: se prueba con los demás antes de dar el fallo.
func en_otro_sitio(d: Dictionary) -> bool:
	if not d.has("x"): return false
	var ids: Array = []
	for o in Datos.mapa(str(d["mapa"])).get("objetos", []):
		if int(o["x"]) == int(d["x"]) and int(o["y"]) == int(d["y"]) and o.has("id"): ids.append(str(o["id"]))
	for id in _todos_los_mapas():
		if id == str(d["mapa"]): continue
		for o in Datos.mapa(id).get("objetos", []):
			if ids.has(str(o.get("id", ""))) and M.objeto_visible(o):
				cortadas.clear()
				if await ir_al_mapa(id) and await tocar(int(o["x"]), int(o["y"])): return true
	return false

# ---------------------------------------------------------------- la historia

func _hechas() -> int:
	return Misiones.lista().filter(func(m): return Misiones.estado(m["id"]) == "hecha").size()

## Una huella del punto de la historia: si tras un intento no ha cambiado, ese intento no ha servido.
func huella() -> String:
	var d := Misiones.paso_siguiente(M.mapa_id)
	return "%s|%s|%s|%s" % [str(Partida.datos["misiones"]), str(d.get("mapa", "")), str(d.get("x", d.get("letra", ""))), str(Partida.datos["banderas"].size())]

func _correr() -> void:
	seed(int(Partida.args.get("semilla", "7")))
	medir = str(Partida.args.get("medir", "")) == "1"
	await cuadros(5)
	P.pulsar("aceptar")  # Partida nueva
	M = P.mundo
	await cuadros(10)
	await libre()
	Nube.creador = false
	ok(Partida.datos["equipo"].is_empty() and Partida.cuantos("perras") >= 0 and M.visible, "empieza una partida nueva, sin alimañas, en %s" % donde())
	# La inicial: aún no hay misión que señale el laboratorio; se va por las calles y se coge una de las cestas.
	if not await ir_al_mapa("laboratorio"):
		ok(false, "de tu casa no se llega andando al laboratorio; se queda en %s; tapa el paso: %s" % [donde(), " · ".join(cortes.slice(0, 8))])
		return _fin()
	for o in M.mapa["objetos"]:
		if str(o.get("guion", "")) == "inicial":
			await tocar(int(o["x"]), int(o["y"]))
			break
	ok(not Partida.datos["equipo"].is_empty() and Partida.bandera("inicial_elegido"), "se coge la alimaña inicial")
	if Partida.datos["equipo"].is_empty(): return _fin()
	fuerte()
	var hasta := str(Partida.args.get("hasta", META))
	ok(not Misiones._por_id(hasta).is_empty(), "la misión de llegada existe (%s)" % hasta)
	var sin_avance := 0
	var antes := ""
	var apuntadas := {}
	for vuelta in 600:
		for m in Misiones.lista():
			if Misiones.estado(m["id"]) == "hecha" and not apuntadas.has(m["id"]):
				apuntadas[m["id"]] = true
				ok(true, "cumplida «%s» (%s, %d pasos, %d combates)" % [m["titulo"], donde(), pasos, combates])
		if Misiones.estado(hasta) == "hecha": break
		var h := huella()
		sin_avance = sin_avance + 1 if h == antes else 0
		antes = h
		if sin_avance == 0:
			cortadas.clear()
			_tocadas.clear()
		var d: Dictionary = Misiones.paso_siguiente(M.mapa_id)
		if d.is_empty():
			ok(false, "la historia se queda SIN PASO SIGUIENTE antes de «%s», con %d cumplidas; en marcha: %s" % [hasta, _hechas(), str(Misiones.lista().filter(func(m): return Misiones.estado(m["id"]) in ["activa", "vuelta"]).map(func(m): return m["id"]))])
			return _fin()
		var que := "«%s» (%s)" % [d["mision"]["titulo"], d["mision"]["id"]]
		if sin_avance >= 4:
			ok(false, "ATASCO en %s: se llega a %s %s pero no pasa nada; está en %s; últimas frases: %s" % [que, d["mapa"], str(d.get("x", "")) + "," + str(d.get("y", "")), donde(), str(ultimos)])
			return _fin()
		if M.mapa_id != str(d["mapa"]):
			if not await ir_al_mapa(str(d["mapa"])):
				if await en_otro_sitio(d):
					print("AVISO  la guía señala %s para %s y allí no se llega; quien hace falta está también en %s: la misión se puede hacer, pero el juego manda al sitio equivocado" % [d["mapa"], que, M.mapa_id])
					continue
				ok(false, "NO SE LLEGA a %s para %s: se queda en %s; tapa el paso: %s" % [d["mapa"], que, donde(), " · ".join(cortes.slice(0, 8)) if not cortes.is_empty() else tapones()])
				return _fin()
			if huella() != h: continue
		if d.has("letra"):
			if not await cazar(str(d["mision"].get("alimana", "")), str(d["letra"])):
				ok(false, "no se puede capturar %s en la hierba «%s» de %s para %s" % [d["mision"].get("alimana", ""), d["letra"], d["mapa"], que])
				return _fin()
		elif d.has("x"):
			var x := int(d["x"])
			var y := int(d["y"])
			if not al_lado(alcance(), x, y):
				if not M._huellas().is_empty(): await seguir_huellas()
				if M.mapa_id == str(d["mapa"]) and not al_lado(alcance(), x, y): await rodeo(x, y)
			if str(d["mision"]["tipo"]) == "llegar" and Misiones.estado(d["mision"]["id"]) == "activa" and not M.transitable(x, y):
				for v in [Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 0), Vector2i(-1, 0)]:   # vale con estar a una casilla
					if alcance().has(Vector2i(x, y) + v):
						await ir_a(x + v.x, y + v.y)
						break
			elif not await tocar(x, y):
				if M.mapa_id == str(d["mapa"]) and not await abrirse_paso():
					ok(false, "NO SE LLEGA a %s %d,%d para %s: se queda en %s; tapa el paso: %s" % [d["mapa"], int(d["x"]), int(d["y"]), que, donde(), tapones()])
					return _fin()
	ok(Misiones.estado(hasta) == "hecha", "la historia se cumple entera hasta «%s»" % Misiones._por_id(hasta).get("titulo", hasta))
	if hasta == META:
		cortadas.clear()
		_tocadas.clear()
		ok(await ir_al_mapa(META_MAPA), "y se entra andando en %s (%s)" % [META_MAPA, donde()])
	_fin()

func _fin() -> void:
	print("       %d pasos andados, %d combates, %d misiones de la historia cumplidas" % [pasos, combates, _hechas()])
	print("RESULTADO: %s (%d fallos)" % ["BIEN" if fallos == 0 else "MAL", fallos])
	get_tree().quit(1 if fallos > 0 else 0)
