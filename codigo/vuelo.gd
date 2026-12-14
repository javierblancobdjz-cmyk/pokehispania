extends RefCounted
## Volar (D-POKEHISPANIA-EQUIPO-PRUEBA-VUELO). Una alimaña que sabe el ataque «vuelo» (datos/ataques.csv; hoy lo
## aprenden Zancanegra, Crotora y Granduque, con sus crías) lleva al jugador, fuera de combate, a un sitio de la región
## ya visitado: Menú > Equipo > la alimaña > «Volar». Abre el mismo mapa de la región (las tuberías, pantalla_region.gd)
## con sus mismas reglas (solo sitios con mapa y ya pisados) y deja al jugador junto a su punto de curar, si el mapa
## principal del sitio tiene uno a la vista, o en su entrada (datos/region.json). Fundido a negro y un aleteo.
## No se vuela desde dentro de una casa ni desde una cueva, ni con ovejas detrás, ni a mitad de un rastro.
## Es mecánica normal para cualquier partida: no depende del perfil de creador.

const ATAQUE := "vuelo"
const PantallaRegion = preload("res://codigo/pantalla_region.gd")
const Alimana = preload("res://codigo/alimana.gd")

static func sabe_volar(ind: Dictionary) -> bool:
	return (ind.get("ataques", []) as Array).has(ATAQUE)

## Por qué no se puede volar ahora ("" = sí se puede).
static func motivo_no(M) -> String:
	if bool(M.mapa.get("oscuro", false)):
		return "Aquí dentro de la cueva no se ve el cielo. Sal fuera para volar."
	if bool(M.mapa.get("interior", false)):
		return "Bajo techo no se puede volar. Sal a la calle."
	if not M._seguidores().is_empty():
		return "Las ovejas no vuelan. Llévalas antes a su corral."
	if M._rastro_k >= 0:
		return "Vas siguiendo un rastro: si te vas ahora, lo pierdes."
	if M._fundido > 0.0:
		return "Ahora no."
	return ""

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
	Sonido.efecto("aleteo")
	print("VUELO ", Alimana.nombre(ind), " -> ", destino, " ", a)
	M._fundido_texto = "%s alza el vuelo..." % Alimana.nombre(ind)
	await _fundir(P, M, 0.0, 1.0)
	M.cargar_mapa(str(a[0]), int(a[1]), int(a[2]), str(a[3]))
	Partida.guardar_solo()
	await P.pausa(0.8)
	Sonido.efecto("aleteo")
	M._fundido_texto = ""
	await _fundir(P, M, 1.0, 0.0)
	M.bloqueado = antes
	await P.decir("%s te deja en %s." % [Alimana.nombre(ind), nombre_sitio])
	return true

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
