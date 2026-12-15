extends RefCounted
## ASCENSORES (15-12, solo beta; D-POKEHISPANIA-ASCENSOR). Javier: «Hay que mejorar la experiencia del ascensor».
## Antes el felpudo del ascensor te llevaba a una planta fija sin avisar (en los almacenes, de la calle a la cuarta y
## de cualquier otra a la calle). Ahora, al pisarlo: timbre, un cuadro «¿A qué planta?» con todas las plantas y lo que
## hay en cada una (la tuya marcada), se cierran las puertas, el viaje dura un poco más cuantas más plantas, timbre de
## llegada y el rótulo de la planta. «Quedarme aquí» (o cancelar) te deja delante de la puerta.
## Los datos: datos/ascensores.json. Lo llama codigo/mundo.gd en _al_llegar(), antes de mirar las salidas.

const QUEDARSE := "Quedarme aquí"
static var _datos := {}

static func datos() -> Dictionary:
	if _datos.is_empty():
		var f := FileAccess.open("res://datos/ascensores.json", FileAccess.READ)
		if f != null:
			var d = JSON.parse_string(f.get_as_text())
			if d is Dictionary:
				_datos = d
	return _datos

## El ascensor de esa casilla de ese mapa: {id, nombre, plantas, planta (índice de la de ahora)} o {} si no hay.
static func de(mapa_id: String, x: int, y: int) -> Dictionary:
	var d := datos()
	for id in d:
		if str(id).begins_with("_"):
			continue
		var plantas: Array = d[id].get("plantas", [])
		for i in plantas.size():
			if str(plantas[i].get("mapa", "")) != mapa_id:
				continue
			for f in plantas[i].get("felpudos", []):
				if int(f[0]) == x and int(f[1]) == y:
					return {"id": id, "nombre": str(d[id].get("nombre", "")), "plantas": plantas, "planta": i}
	return {}

## Dónde se sale en la planta «a» viniendo de la planta «desde» (índices).
static func llegada(plantas: Array, a: int, desde: int) -> Vector2i:
	var p: Dictionary = plantas[a]
	var c: Array = p.get("llega", [])
	if a > desde and p.has("llega_subiendo"):
		c = p["llega_subiendo"]
	elif a < desde and p.has("llega_bajando"):
		c = p["llega_bajando"]
	elif c.is_empty():
		c = p.get("llega_subiendo", p.get("llega_bajando", [0, 0]))
	return Vector2i(int(c[0]), int(c[1]))

## Las opciones del cuadro, de la planta más alta a la más baja y, al final, quedarse. «planta» = la de ahora.
static func opciones(a: Dictionary) -> Array:
	var ops: Array = []
	var plantas: Array = a["plantas"]
	for i in range(plantas.size() - 1, -1, -1):
		ops.append(str(plantas[i].get("rotulo", "")) + ("  (estás aquí)" if i == int(a["planta"]) else ""))
	ops.append(QUEDARSE)
	return ops

## Lo que tarda el viaje (segundos a ritmo normal): más cuantas más plantas, con tope.
static func duracion(plantas_de_viaje: int) -> float:
	return minf(0.35 + 0.22 * float(plantas_de_viaje), 1.3)

## Si el jugador acaba de pisar el felpudo de un ascensor, lo atiende entero y devuelve true.
static func al_pisar(M) -> bool:
	var a := de(str(M.mapa_id), int(M.jx), int(M.jy))
	if a.is_empty():
		return false
	var P = M.principal
	var plantas: Array = a["plantas"]
	var ahora := int(a["planta"])
	M.bloqueado = true
	Sonido.efecto("ascensor_timbre")
	var ops := opciones(a)
	var k: int = await P.elegir("%s. Ascensor: ¿a qué planta?" % str(a["nombre"]), ops, true, plantas.size() - 1 - ahora)
	var destino := plantas.size() - 1 - k if k >= 0 and k < plantas.size() else ahora
	var delante := llegada(plantas, ahora, ahora)
	if destino == ahora:
		# No viaja: sale del ascensor y se queda delante de la puerta, mirando hacia fuera.
		M.cargar_mapa(str(M.mapa_id), delante.x, delante.y, "abajo")
		M.bloqueado = false
		return true
	M.viajes_ascensor += 1
	Sonido.efecto("ascensor_puertas")
	await M.funde(1.0, 0.25)
	var espera: float = duracion(absi(destino - ahora)) * minf(1.0, float(P.ritmo()) * 5.0)
	if espera >= 0.03:
		M.aviso_corto = "Subiendo…" if destino > ahora else "Bajando…"
		M.aviso_corto_t = espera + 0.3
		await M.get_tree().create_timer(espera).timeout
	var q := llegada(plantas, destino, ahora)
	M.cargar_mapa(str(plantas[destino]["mapa"]), q.x, q.y, "abajo")
	Partida.guardar_solo()
	Sonido.efecto("ascensor_timbre")
	M.aviso_corto = str(plantas[destino].get("rotulo", ""))
	M.aviso_corto_t = 2.2
	await M.funde(0.0, 0.25)
	M.bloqueado = false
	await M._al_entrar()
	await M._misiones_al_pisar()
	await M._vigilancia()
	return true
