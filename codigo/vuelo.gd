extends RefCounted
## Volar (D-POKEHISPANIA-EQUIPO-PRUEBA-VUELO). Una alimaña que sabe el ataque «vuelo» (datos/ataques.csv; hoy lo
## aprenden Zancanegra, Crotora y Granduque, con sus crías) lleva al jugador, fuera de combate, a un sitio de la región
## ya visitado: Menú > Equipo > la alimaña > «Volar». Abre el mismo mapa de la región (las tuberías, pantalla_region.gd)
## con sus mismas reglas (solo sitios con mapa y ya pisados) y deja al jugador junto a su punto de curar, si el mapa
## principal del sitio tiene uno a la vista, o en su entrada (datos/region.json).
## Desde el 14-12 se ve echar a volar (añadido del encargo): el ave llega aleteando junto al jugador, él se sube, despegan
## en diagonal con la sombra alejándose por el suelo; un cielo con nubes que cruzan; y al llegar bajan desde arriba, la
## sombra crece, aterrizan con polvillo, el ave se va y el jugador queda mirando abajo. Unos 2,6 segundos en total.
## Dibujos del aleteo: arte/vuelo/<ave>_1.txt a _3.txt (herramientas/dibujos_vuelo.py).
## No se vuela desde dentro de una casa ni desde una cueva, ni a mitad de un rastro.
## Llevar animales detrás no impide volar (D-POKEHISPANIA-VOLAR-CON-ANIMALES, 15-12): los que se entregan en su mismo
## mapa (ovejas, pavos, cochinos) se vuelven solos a donde se encontraron; los que van de mapa en mapa («sigue_hasta»:
## Canelo, Garbanzo) vuelan contigo y aparecen detrás al aterrizar.
## Es mecánica normal para cualquier partida: no depende del perfil de creador.

const ATAQUE := "vuelo"
const PantallaRegion = preload("res://codigo/pantalla_region.gd")
const Alimana = preload("res://codigo/alimana.gd")
const UI = preload("res://codigo/ui.gd")

static func sabe_volar(ind: Dictionary) -> bool:
	return (ind.get("ataques", []) as Array).has(ATAQUE)

## Por qué no se puede volar ahora ("" = sí se puede).
static func motivo_no(M) -> String:
	if bool(M.mapa.get("oscuro", false)):
		return "Aquí dentro de la cueva no se ve el cielo. Sal fuera para volar."
	if bool(M.mapa.get("interior", false)):
		return "Bajo techo no se puede volar. Sal a la calle."
	if M._rastro_k >= 0:
		return "Vas siguiendo un rastro: si te vas ahora, lo pierdes."
	if M._fundido > 0.0:
		return "Ahora no."
	return ""

## Lo que se dice al despegar cuando se vuelven a su sitio: clase (objeto_mision) -> [si es uno, si son varios].
const SE_VUELVEN := {
	"oveja": ["La oveja se vuelve al prao. Ya irás a por ella.", "Las ovejas se vuelven al prao. Ya irás a por ellas."],
	"pavo_castelar": ["El pavo se vuelve a su sitio. Ya irás a por él.", "Los pavos se vuelven a su sitio. Ya irás a por ellos."],
	"cochino": ["El cochino se vuelve a las bellotas. Ya irás a por él.", "Los cochinos se vuelven a las bellotas. Ya irás a por ellos."],
}
const SE_VUELVEN_OTROS := ["El animal que llevabas se vuelve a su sitio.", "Los animales que llevabas se vuelven a su sitio."]

## Los que te siguen y se entregan en su mismo mapa vuelven a donde se encontraron: se quita su bandera «cogido_» y se
## descuentan de la cuenta de la misión. Lo ya entregado no sigue al jugador, así que no se toca. Devuelve las líneas.
static func soltar_los_de_aqui(M) -> Array:
	var cuantos := {}
	for o in M._seguidores():
		if str(o.get("sigue_hasta", "")) != "":
			continue
		var clase := str(o.get("objeto_mision", ""))
		Partida.datos["banderas"].erase(str(o.get("bandera", "")))
		Partida.datos["banderas"]["cuenta_" + clase] = maxi(0, M.cuenta(clase) - 1)
		cuantos[clase] = int(cuantos.get(clase, 0)) + 1
	var lineas: Array = []
	for clase in cuantos:
		lineas.append(SE_VUELVEN.get(clase, SE_VUELVEN_OTROS)[0 if cuantos[clase] == 1 else 1])
		print("VUELO se vuelven ", clase, " ", cuantos[clase])
	return lineas

## Al aterrizar, los que viajan de mapa en mapa aparecen detrás: se les pone la estela en casillas libres de al lado.
static func _colocar_acompanantes(M) -> void:
	var faltan: int = M._seguidores().size()
	M._estela.clear()
	var c := Vector2i(M.jx, M.jy)
	var usadas := {c: true}
	while faltan > 0:
		var sitio = null
		for d in [Vector2i(0, -1), Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, 1)]:
			var q: Vector2i = c + d
			if not usadas.has(q) and M.transitable(q.x, q.y) and M.objeto_en(q.x, q.y) == null and not M._en_salida.has(q):
				sitio = q
				break
		if sitio == null:
			return  # sin hueco: aparecen al dar los primeros pasos
		M._estela.push_front(sitio)
		usadas[sitio] = true
		c = sitio
		faltan -= 1

## La casilla en la que se aterriza en un sitio: junto a su punto de curar o, si no tiene, su entrada.
## Devuelve [mapa, x, y, dir].
static func llegada(sitio: String) -> Array:
	var n: Dictionary = Datos.region.get("sitios", {}).get(sitio, {})
	var id_mapa := str(n.get("mapa", ""))
	var e: Dictionary = n.get("entrada", {})
	var r: Array = [id_mapa, int(e.get("x", 1)), int(e.get("y", 1)), str(e.get("dir", "abajo"))]
	var m: Dictionary = Datos.mapa(id_mapa)
	var filas: Array = m.get("filas", [])
	for o in m.get("objetos", []):
		if str(o.get("guion", "")) != "curar" or o.has("si_bandera") or o.has("si_no_bandera"):
			continue
		# La casilla de delante del que cura (abajo primero), mirándole.
		for d in [[0, 1, "arriba"], [1, 0, "izquierda"], [-1, 0, "derecha"], [0, -1, "abajo"]]:
			var x: int = int(o["x"]) + d[0]
			var y: int = int(o["y"]) + d[1]
			if y < 0 or y >= filas.size() or x < 0 or x >= str(filas[y]).length():
				continue
			if not Datos.casillas.has(str(filas[y])[x]) or Datos.casillas[str(filas[y])[x]].get("solido", false):
				continue
			var ocupada := false
			for q in m.get("objetos", []):
				if int(q["x"]) == x and int(q["y"]) == y:
					ocupada = true
			for s in m.get("salidas", []):
				if int(s["x"]) == x and int(s["y"]) == y:
					ocupada = true
			if not ocupada:
				return [id_mapa, x, y, d[2]]
	return r

## Menú del equipo > «Volar». Devuelve true si ha volado (entonces el menú se cierra).
static func volar(P, ind: Dictionary) -> bool:
	var M = P.mundo
	var no := motivo_no(M)
	if no != "":
		await P.decir(no)
		return false
	var p := PantallaRegion.new()
	P.abrir(p)
	var destino: String = await p.cerrado
	P.cerrar(p)
	if destino == "":
		return false
	var a: Array = llegada(destino)
	if not Datos.mapa(str(a[0])).has("filas"):
		return false
	var nombre_sitio := str(Datos.region.get("sitios", {}).get(destino, {}).get("nombre", destino))
	var antes: bool = M.bloqueado
	M.bloqueado = true
	print("VUELO ", Alimana.nombre(ind), " -> ", destino, " ", a)
	var adios := soltar_los_de_aqui(M)
	if not adios.is_empty():
		M.queue_redraw()
		await P.decir(adios)
	fases.clear()
	var px: float = M.T / 16.0
	var asiento := Vector2(ASIENTO) * px          # dónde va sentado el jugador, dentro del dibujo del ave
	var lejos: float = maxf(M.pantalla.x, M.pantalla.y) * 1.1 + 3.0 * M.T
	M._vuelo = {"ave": dibujo_de(ind), "reloj": 0.0, "jinete": false, "sin_jugador": false, "cielo": 0.0, "sombra_k": 0.0}
	var v: Dictionary = M._vuelo

	# 1. Despegue: el ave llega aleteando, el jugador se sube y salen en diagonal hacia arriba.
	_fase("despega")
	Sonido.efecto("aleteo")
	var suelo: Vector2 = Vector2(M.jx, M.jy) * M.T
	var junto: Vector2 = suelo - asiento - Vector2(0, 2.0 * px)
	v["sombra"] = suelo + Vector2(M.T / 2.0, M.T * 0.92)
	await _animar(P, M, 0.3, func(t: float):
		v["pos"] = junto + Vector2(-1.6, -1.4) * M.T * (1.0 - _suave(t))
		v["mundo"] = true
		v["sombra_k"] = 0.4 + 0.6 * t)
	v["jinete"] = true
	v["sin_jugador"] = true
	M._estela.clear()  # quien venga detrás se sube también
	await _animar(P, M, 0.2, func(t: float):
		v["pos"] = junto + Vector2(0, -sin(t * PI) * 3.0 * px))
	await _animar(P, M, 0.5, func(t: float):
		var d: float = lejos * t * t
		v["pos"] = junto + Vector2(d, -d * 0.85)
		v["sombra"] = suelo + Vector2(M.T / 2.0 + d * 0.9, M.T * 0.92)
		v["sombra_k"] = maxf(0.0, 1.0 - t * 1.2)
		v["cielo"] = clampf((t - 0.7) / 0.3, 0.0, 1.0))

	# 2. Cielo con nubes: el ave cruza la pantalla; por debajo se cambia de mapa.
	_fase("cielo")
	v["sombra_k"] = 0.0
	v["cielo"] = 1.0
	v["mundo"] = false
	var hecho := [false]
	await _animar(P, M, 0.7, func(t: float):
		v["cruce"] = t
		if t >= 0.5 and not hecho[0]:
			hecho[0] = true
			M.cargar_mapa(str(a[0]), int(a[1]), int(a[2]), str(a[3]))
			Partida.guardar_solo())
	if not hecho[0]:
		M.cargar_mapa(str(a[0]), int(a[1]), int(a[2]), str(a[3]))
		Partida.guardar_solo()

	# 3. Aterrizaje: bajan desde arriba, la sombra crece, polvillo, el ave se va y el jugador mira abajo.
	_fase("aterriza")
	Sonido.efecto("aleteo")
	suelo = Vector2(M.jx, M.jy) * M.T
	junto = suelo - asiento - Vector2(0, 2.0 * px)
	v["mundo"] = true
	v["sombra"] = suelo + Vector2(M.T / 2.0, M.T * 0.92)
	await _animar(P, M, 0.6, func(t: float):
		var d: float = lejos * 0.8 * (1.0 - _suave(t))
		v["pos"] = junto + Vector2(-d, -d * 0.85)
		v["sombra_k"] = 0.15 + 0.85 * t
		v["cielo"] = clampf(1.0 - t / 0.3, 0.0, 1.0))
	v["jinete"] = false
	v["sin_jugador"] = false
	_colocar_acompanantes(M)
	v["cielo"] = 0.0
	M.dir = "abajo"
	M._anotar()
	M._polvo_pos = suelo
	M._polvo_t = 0.0
	_fase("polvo")
	await _animar(P, M, 0.3, func(t: float):
		var d: float = lejos * t * t
		v["pos"] = junto + Vector2(d, -d * 0.85)
		v["sombra"] = suelo + Vector2(M.T / 2.0 + d * 0.9, M.T * 0.92)
		v["sombra_k"] = maxf(0.0, 1.0 - t * 1.5))
	M._vuelo = {}
	M.queue_redraw()
	Partida.guardar_solo()
	M.bloqueado = antes
	await P.decir("%s te deja en %s." % [Alimana.nombre(ind), nombre_sitio])
	return true

## Dónde va sentado el jugador dentro del dibujo del ave (en puntos del dibujo, esquina de arriba a la izquierda).
const ASIENTO := Vector2i(17, 3)
## Fases de la última animación, en orden (lo mira pruebas/vuelo.gd).
static var fases: Array = []

static func _fase(nombre: String) -> void:
	fases.append(nombre)
	print("VUELO fase ", nombre)

static func _suave(t: float) -> float:
	return 1.0 - (1.0 - t) * (1.0 - t)

## El dibujo de aleteo del ave que lleva al jugador (sin el número): según la especie; si no hay, la cigüeña.
static func dibujo_de(ind: Dictionary) -> String:
	var especie := str(ind.get("especie", ""))
	var tabla := {"crotora": "ciguena", "crotorin": "ciguena", "zancanegra": "ciguena_negra", "granduque": "buho", "ululin": "buho"}
	return "vuelo/" + str(tabla.get(especie, "ciguena"))

static func _animar(P, M, segundos: float, paso: Callable) -> void:
	var dur: float = maxf(0.01, segundos * P.ritmo())
	var t := 0.0
	while t < dur:
		paso.call(t / dur)
		M.queue_redraw()
		await M.get_tree().process_frame
		var dt: float = M.get_process_delta_time()
		t += dt
		if not M._vuelo.is_empty():
			M._vuelo["reloj"] = float(M._vuelo.get("reloj", 0.0)) + dt
	paso.call(1.0)
	M.queue_redraw()

## Lo pinta Mundo._draw al final, ya en píxeles de pantalla (sin el acercamiento del mapa): cielo, nubes, sombra, jinete y ave.
static func pintar(M, cam: Vector2) -> void:
	var v: Dictionary = M._vuelo
	if v.is_empty():
		return
	var k: float = M.scale.x                      # píxeles de pantalla por unidad del mapa
	var vista: Vector2 = M.pantalla * M.scale
	var alto_visto: float = (M.pantalla.y - M.tapa) * M.scale.y
	var punto: float = M.T / 16.0 * k             # un punto de dibujo, en píxeles
	var cielo: float = float(v.get("cielo", 0.0))
	var reloj: float = float(v.get("reloj", 0.0))
	if cielo > 0.0:
		M.draw_rect(Rect2(Vector2.ZERO, vista), Color(Color("8fc7e8"), cielo))
		M.draw_rect(Rect2(0, alto_visto * 0.62, vista.x, vista.y), Color(Color("c0d8e0"), cielo * 0.55))
		# Nubes: bloques blancos que pasan hacia atrás, cada una a su altura y a su paso.
		for n in 5:
			var ancho_n: float = punto * (22.0 + 9.0 * (n % 3))
			var paso_n: float = fposmod(float(v.get("cruce", 0.0)) * vista.x * (0.9 + 0.25 * n) + n * vista.x * 0.37, vista.x + ancho_n * 2.0)
			var pn := Vector2(vista.x + ancho_n - paso_n, alto_visto * (0.08 + 0.17 * n) + (n % 2) * punto * 6.0)
			pn = (pn / punto).round() * punto
			var blanco := Color(Color("f7efd9"), cielo)
			M.draw_rect(Rect2(pn, Vector2(ancho_n, punto * 5.0)), blanco)
			M.draw_rect(Rect2(pn + Vector2(punto * 4.0, -punto * 3.0), Vector2(ancho_n * 0.55, punto * 4.0)), blanco)
			M.draw_rect(Rect2(pn + Vector2(-punto * 3.0, punto * 2.0), Vector2(ancho_n * 0.5, punto * 3.0)), blanco)
	var cuadro: int = [1, 2, 3, 2][int(reloj / 0.075) % 4]
	var tex: Texture2D = Arte.textura("%s_%d" % [str(v.get("ave", "vuelo/ciguena")), cuadro])
	var pos: Vector2
	if bool(v.get("mundo", true)):
		pos = (Vector2(v.get("pos", Vector2.ZERO)) - cam) * k
		var sk: float = float(v.get("sombra_k", 0.0))
		if sk > 0.02:
			# Sombra en el suelo: una elipse a escalones, más pequeña cuanto más alto va el ave.
			var cs: Vector2 = (Vector2(v.get("sombra", Vector2.ZERO)) - cam) * k
			var negro := Color(0.05, 0.08, 0.1, 0.32)
			for banda in [[1.0, 1.0], [0.7, 2.0], [0.35, 3.0]]:
				var w: float = roundf(13.0 * sk * banda[0]) * punto
				var h: float = minf(banda[1], maxf(1.0, roundf(3.0 * sk))) * punto
				M.draw_rect(Rect2(cs - Vector2(w, h / 2.0), Vector2(w * 2.0, h)), negro)
	else:
		# En el cielo: cruza de izquierda a derecha, con un vaivén.
		var c: float = float(v.get("cruce", 0.0))
		pos = Vector2(lerpf(-52.0 * punto, vista.x + 4.0 * punto, c), alto_visto * 0.36 + sin(c * TAU) * punto * 5.0)
	pos = (pos / punto).round() * punto
	if bool(v.get("jinete", false)):
		var tj: Texture2D = Arte.textura("personas/jugador_lado")
		if tj != null:
			var sube: float = punto if cuadro == 1 else 0.0
			UI.sprite(M, tj, pos + Vector2(ASIENTO) * punto + Vector2(0, -sube), punto, true)
	if tex != null:
		M.draw_texture_rect(tex, Rect2(pos, tex.get_size() * punto), false)

static func _fundir(P, M, desde: float, hasta: float) -> void:
	var dur: float = 0.6 * P.ritmo()
	var t := 0.0
	while t < dur:
		M._fundido = lerpf(desde, hasta, t / dur)
		M.queue_redraw()
		await M.get_tree().process_frame
		t += M.get_process_delta_time()
	M._fundido = hasta
	M.queue_redraw()
