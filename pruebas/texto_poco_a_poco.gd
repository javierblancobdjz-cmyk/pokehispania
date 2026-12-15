extends Node
## Prueba del texto que se escribe poco a poco (codigo/dialogo.gd, D-POKEHISPANIA-TEXTO-POCO-A-POCO).
## Parte de la partida que deja humo.gd. Necesita --letras=1 (sin él, en las pruebas el texto sale de golpe, como antes).
## Uso: godot --headless --path . -- --prueba=res://pruebas/texto_poco_a_poco.gd --guardado=<copia> --letras=1
##      Con ventana y --cap=<carpeta> deja una foto por cuadro (--pelicula=1) para hacer un GIF.

const Dialogo = preload("res://codigo/dialogo.gd")

var P
var fallos := 0

func _ready() -> void:
	P = get_parent()
	_correr.call_deferred()

func comprobar(cond: bool, que: String) -> void:
	print(("OK     " if cond else "FALLO  ") + que)
	if not cond:
		fallos += 1

func cuadros(n: int = 2) -> void:
	for i in n:
		await get_tree().process_frame

func esperar(seg: float) -> void:
	await get_tree().create_timer(seg).timeout

func arriba():
	return P.pila.back() if not P.pila.is_empty() else null

var _foto_n := 0
func foto() -> void:
	if not Partida.args.has("cap") or DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(str(Partida.args["cap"]).path_join("f%04d.png" % _foto_n))
	_foto_n += 1

## Fotos seguidas durante «seg» segundos (a 25 por segundo) para el GIF.
func pelicula(seg: float) -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < seg * 1000.0:
		await foto()
		await esperar(0.04)

func _correr() -> void:
	await cuadros(10)
	while arriba() != null:
		P.pulsar("aceptar")
		await cuadros(3)
	var con_peli: bool = Partida.args.has("pelicula")

	# --- pausas: comas, puntos y «...»
	var t := "Hola, chiquinino. Espera... que te cuento. Dra. Blanco."
	comprobar(Dialogo.pausa_tras(t, t.find(",")) > 0.1, "la coma da un respiro")
	comprobar(Dialogo.pausa_tras(t, t.find(".")) > 0.3, "el punto da un respiro más largo")
	var tres := t.find("...")
	comprobar(Dialogo.pausa_tras(t, tres) > 0.1 and Dialogo.pausa_tras(t, tres + 2) > Dialogo.pausa_tras(t, tres), "los «...» salen despacio y paran al final")
	comprobar(Dialogo.pausa_tras(t, t.find("Dra.") + 3) < 0.1, "«Dra.» no hace parar como un punto")
	comprobar(Dialogo.pausa_tras(t, t.length() - 1) == 0.0, "al final de la página no hay espera")
	comprobar(Dialogo.pausa_tras("3.5 perras", 1) == 0.0, "el punto de un número no para")

	# --- una charla de dos páginas
	Partida.datos["texto_vel"] = "normal"
	P.decir.call_deferred(["Tío Ceferino: ¿Otra vez tú? Mira a Morales: cien años ahí sentao y ni se menea... Yo igual.", "Así que tómatelo con calma, chiquinino, que para algo estás en Badajoz."])
	await cuadros(2)
	var d = arriba()
	comprobar(d is Dialogo, "se abre la caja")
	comprobar(d.modulate.a < 0.5, "la caja entra con fundido, no de golpe")
	comprobar(d.mostradas() == 0 and not d.llena(), "al abrir no se ve aún ninguna letra")
	if con_peli:
		await pelicula(4.2)
	else:
		await esperar(0.6)
	var a: int = d.mostradas()
	comprobar(a > 3 and a < d.cuerpo().length(), "las letras van saliendo (%d de %d)" % [a, d.cuerpo().length()])
	P.pulsar("aceptar")
	await cuadros(2)
	comprobar(d.llena() and d.i == 0, "tocar mientras se escribe pone la página entera sin pasar")
	if con_peli:
		await pelicula(0.6)
	P.pulsar("aceptar")
	await cuadros(2)
	comprobar(d.i == 1 and d.mostradas() < 3, "la página siguiente empieza a escribirse desde el principio")
	var t0 := Time.get_ticks_msec()
	while not d.llena() and Time.get_ticks_msec() - t0 < 8000:
		if con_peli:
			await foto()
			await esperar(0.04)
		else:
			await cuadros(1)
	var dur := (Time.get_ticks_msec() - t0) / 1000.0
	comprobar(d.llena(), "la página se acaba de escribir sola")
	comprobar(dur > 1.8 and dur < 5.0, "a velocidad normal tarda un rato razonable (%.1f s para %d letras)" % [dur, d.cuerpo().length()])
	if con_peli:
		await pelicula(0.8)
	P.pulsar("aceptar")
	t0 = Time.get_ticks_msec()
	while arriba() != null and Time.get_ticks_msec() - t0 < 6000:
		if con_peli:
			await foto()
			await esperar(0.04)
		else:
			await cuadros(1)
	comprobar(arriba() == null, "se cierra al acabar (y el tío Ceferino se va)")

	# --- velocidades
	Partida.datos["texto_vel"] = "rapida"
	P.decir.call_deferred("Así que tómatelo con calma, chiquinino, que para algo estás en Badajoz.")
	await cuadros(2)
	d = arriba()
	t0 = Time.get_ticks_msec()
	while not d.llena() and Time.get_ticks_msec() - t0 < 8000:
		await cuadros(1)
	var rapida := (Time.get_ticks_msec() - t0) / 1000.0
	comprobar(rapida < dur * 0.7, "rápida va más deprisa (%.1f s)" % rapida)
	P.pulsar("aceptar")
	await cuadros(3)
	Partida.datos["texto_vel"] = "normal"

	# --- con respuestas: la lista sale ya y se elige sin esperar
	var r := [-2]
	var f := func(): r[0] = await P.elegir("¿Quieres que te cuente la leyenda del Guadiana, que es muy larga?", ["Sí", "No"])
	f.call_deferred()
	await cuadros(3)
	d = arriba()
	comprobar(d is Dialogo and not d.llena(), "la pregunta se escribe poco a poco")
	P.pulsar("abajo")
	await cuadros(1)
	P.pulsar("aceptar")
	await cuadros(3)
	comprobar(r[0] == 1, "con respuestas se puede elegir sin esperar a que acabe")

	# --- ajuste del menú
	comprobar(Dialogo.texto_ajuste() == "Velocidad del texto: normal", "el menú dice la velocidad")
	Partida.datos["texto_vel"] = Dialogo.siguiente_velocidad()
	comprobar(Dialogo.velocidad() == "rapida", "normal → rápida")
	Partida.datos["texto_vel"] = "normal"

	print("RESULTADO: %s (%d fallos)" % ["BIEN" if fallos == 0 else "MAL", fallos])
	get_tree().quit(0 if fallos == 0 else 1)
