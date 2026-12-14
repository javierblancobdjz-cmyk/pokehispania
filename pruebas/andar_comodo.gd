extends Node
## Prueba de «andar más cómodo» (D-POKEHISPANIA-ANDAR-COMODO, 14-12).
## Uso: godot --headless --path . -- --prueba=res://pruebas/andar_comodo.gd --guardado=<copia de la partida que deja humo.gd>
##  1. un toque corto a una dirección a la que no se mira solo gira; mantenido, anda; si ya se mira hacia ahí, anda al momento;
##  2. empujar contra algo que no se pisa mueve las piernas en el sitio y suena «choque», sin repetirse sin parar;
##  3. velocidades: 4 casillas por segundo al paso y 7 con las zapatillas;
##  4. al cerrarse un texto con la flecha apretada no se echa a andar hasta soltarla y volver a apretar;
##  5. con varias flechas apretadas manda la última.

const DIRS := ["arriba", "abajo", "izquierda", "derecha"]
const CONTRA := {"arriba": "abajo", "abajo": "arriba", "izquierda": "derecha", "derecha": "izquierda"}

var P
var M
var fallos := 0

func ok(c: bool, t: String) -> void:
	print(("OK     " if c else "FALLO  ") + t)
	if not c:
		fallos += 1

func cuadros(n: int = 2) -> void:
	for i in n:
		await get_tree().process_frame

func espera(seg: float) -> void:
	await get_tree().create_timer(seg).timeout

func soltar() -> void:
	for d in DIRS:
		Input.action_release(d)

func quieto() -> void:
	for i in 600:
		await cuadros(1)
		if not M.moviendo and not M.bloqueado and P.pila.is_empty():
			return

func libre(x: int, y: int) -> bool:
	return M.transitable(x, y) and M.objeto_en(x, y) == null and M.salto_de(x, y) == "" and not M.casilla(x, y).has("hierba")

## Una casilla con sitio libre dos pasos en cada dirección (para andar sin toparse con nada ni con alimañas).
func claro() -> Vector2i:
	for y in range(3, M.filas.size() - 3):
		for x in range(3, str(M.filas[0]).length() - 3):
			var bien := true
			for dx in range(-2, 3):
				for dy in range(-2, 3):
					bien = bien and libre(x + dx, y + dy)
			if bien:
				return Vector2i(x, y)
	return Vector2i(-1, -1)

func colocar(c: Vector2i, d: String) -> void:
	soltar()
	await cuadros(2)
	M.cargar_mapa(M.mapa_id, c.x, c.y, d)
	M.sin_encuentros = 99
	await cuadros(3)

func _ready() -> void:
	P = get_parent()
	_correr.call_deferred()

func _correr() -> void:
	await cuadros(5)
	P.pulsar("aceptar")  # Continuar
	await cuadros(5)
	M = P.mundo
	Partida.datos["corriendo"] = false
	M.cargar_mapa("vegas", 10, 3)
	await cuadros(3)
	var c := claro()
	ok(c.x >= 0 and not Nube.creador, "hay un claro donde andar en las Vegas %s" % str(c))

	# ---- 1. girar sin dar paso
	await colocar(c, "abajo")
	Input.action_press("derecha")
	await cuadros(2)
	Input.action_release("derecha")
	await espera(0.3)
	ok(M.dir == "derecha" and Vector2i(M.jx, M.jy) == c and not M.moviendo, "un toque corto a la derecha mirando abajo: gira y no anda (mira %s, en %d,%d)" % [M.dir, M.jx, M.jy])
	Input.action_press("derecha")
	await cuadros(2)
	ok(M.moviendo or M.jx > c.x, "mirando ya a la derecha, apretar anda al momento, sin espera")
	Input.action_release("derecha")
	await quieto()
	await colocar(c, "abajo")
	Input.action_press("arriba")
	await cuadros(1)
	var giro_ya: bool = M.dir == "arriba" and not M.moviendo
	await espera(M.GIRO_MS / 1000.0 + 0.12)
	ok(giro_ya and (M.moviendo or M.jy < c.y), "mantenida más de %d ms: primero gira y luego anda" % M.GIRO_MS)
	Input.action_release("arriba")
	await quieto()
	# andando seguido, cambiar de dirección no espera
	await colocar(c, "derecha")
	Input.action_press("derecha")
	await espera(0.3)
	Input.action_release("derecha")
	Input.action_press("abajo")
	var y0: int = M.jy
	await quieto()
	await espera(0.45)
	Input.action_release("abajo")
	await quieto()
	ok(M.jy > y0, "cambiar de flecha se sigue andando (bajó %d casillas)" % (M.jy - y0))

	# ---- 5. con dos flechas apretadas manda la última
	await colocar(c, "arriba")
	Input.action_press("arriba")
	await cuadros(1)
	Input.action_press("derecha")
	await cuadros(1)
	ok(M.dir_apretada() == "derecha", "arriba y luego derecha, las dos apretadas: manda derecha («%s»)" % M.dir_apretada())
	await espera(0.5)
	var fue_derecha: bool = M.jx > c.x and M.dir == "derecha"
	Input.action_release("derecha")
	await cuadros(2)
	ok(fue_derecha and M.dir_apretada() == "arriba", "anda a la derecha; al soltarla vuelve a mandar arriba, que sigue apretada")
	soltar()
	await quieto()
	await colocar(c, "abajo")
	Input.action_press("derecha")
	await cuadros(1)
	Input.action_press("arriba")
	await espera(0.5)
	ok(M.dir == "arriba" and M.jy < c.y, "derecha y luego arriba: manda arriba (antes mandaba siempre arriba por orden fijo; ahora por ser la última)")
	soltar()
	await quieto()

	# ---- 4. al cerrar un texto no se echa a andar
	await colocar(c, "derecha")
	P.decir("Texto de prueba.")
	await cuadros(3)
	ok(not P.pila.is_empty(), "hay un texto abierto")
	Input.action_press("derecha")
	await cuadros(2)
	for i in 6:
		if P.pila.is_empty():
			break
		P.pulsar("aceptar")
		await cuadros(2)
	await espera(0.4)
	ok(P.pila.is_empty() and Vector2i(M.jx, M.jy) == c and not M.moviendo, "se cierra el texto con la derecha apretada: no se mueve (%d,%d)" % [M.jx, M.jy])
	Input.action_release("derecha")
	await cuadros(2)
	Input.action_press("derecha")
	await espera(0.3)
	ok(M.jx > c.x, "al soltar y volver a apretar, anda")
	soltar()
	await quieto()

	# ---- 2. chocar se nota
	var muro := Vector2i(-1, -1)
	var hacia := ""
	for y in range(1, M.filas.size() - 1):
		for x in range(1, str(M.filas[0]).length() - 1):
			if muro.x < 0 and libre(x, y):
				for d in DIRS:
					var v: Vector2i = M.VEC[d]
					if not M.transitable(x + v.x, y + v.y) and M.objeto_en(x + v.x, y + v.y) == null and M.destino_paso(x, y, d).x < 0:
						muro = Vector2i(x, y)
						hacia = d
						break
	await colocar(muro, hacia)
	var S = get_node("/root/Sonido")
	var antes := int(S.cuenta.get("choque", 0))
	Input.action_press(hacia)
	var fases := {}
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 1000:
		await cuadros(1)
		fases[M.fase_paso()] = true
	var golpes := int(S.cuenta.get("choque", 0)) - antes
	ok(Vector2i(M.jx, M.jy) == muro and not M.moviendo and fases.has(1) and fases.has(2), "empujando contra algo %s no se mueve del sitio pero alterna los dos pasos %s" % [hacia, str(fases.keys())])
	ok(golpes >= 2 and golpes <= 3, "suena «choque» sin pasar de 3 veces por segundo (%d en 1 s)" % golpes)
	soltar()
	await espera(0.35)
	ok(M.fase_paso() == 0, "al soltar vuelve el dibujo quieto")

	# ---- 3. velocidades
	ok(is_equal_approx(M.VEL * Partida.factor_paso(), 4.0), "sin zapatillas puestas: %.1f casillas por segundo" % (M.VEL * Partida.factor_paso()))
	Partida.datos["objetos"]["zapatillas"] = 1
	Partida.datos["corriendo"] = true
	ok(is_equal_approx(M.VEL * Partida.factor_paso(), 7.0), "con zapatillas: %.1f casillas por segundo" % (M.VEL * Partida.factor_paso()))
	await colocar(c - Vector2i(2, 0), "derecha")
	Input.action_press("derecha")
	t0 = Time.get_ticks_msec()
	while M.jx < c.x + 2 and Time.get_ticks_msec() - t0 < 3000:
		await cuadros(1)
	var seg := (Time.get_ticks_msec() - t0) / 1000.0
	soltar()
	await quieto()
	ok(seg > 0.35 and seg < 0.95, "cuatro casillas al trote en %.2f s (a 7 por segundo, unos 0,57 s)" % seg)
	Partida.datos["corriendo"] = false
	print("RESULTADO: %s (%d fallos)" % ["BIEN" if fallos == 0 else "MAL", fallos])
	get_tree().quit()
