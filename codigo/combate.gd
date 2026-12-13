extends Control
## Combate por turnos contra una alimaña. Emite terminado("victoria" | "captura" | "huida" | "derrota").

signal terminado(resultado)

const UI = preload("res://codigo/ui.gd")
const Alimana = preload("res://codigo/alimana.gd")

var principal
var rival: Dictionary = {}
var salvaje := true
var aviso_red := ""  ## lo que se dice al intentar capturar en un combate que no es salvaje
var activo := 0
var rival_en_red := false
var golpe_a := ""  # "rival" o "mia": parpadea al recibir daño
var golpe_t := 0.0
var vista := {"rival": -1.0, "mia": -1.0}  ## vida que enseña cada barra: baja poco a poco hasta la de verdad
var vista_activo := -1
var embiste := ""   # "rival" o "mia": quién se lanza a atacar
var embiste_t := 0.0
var tiembla_t := 0.0  # la red se menea mientras la alimaña forcejea
const T_EMBISTE := 0.28

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	activo = max(0, Partida.primera_en_pie())
	_bucle.call_deferred()

func _process(delta: float) -> void:
	if golpe_t > 0.0:
		golpe_t -= delta
		queue_redraw()
	if embiste_t > 0.0:
		embiste_t -= delta
		queue_redraw()
	if tiembla_t > 0.0:
		tiembla_t -= delta
		queue_redraw()
	# Las barras de vida se mueven poco a poco hacia la vida de verdad.
	if Partida.datos["equipo"].is_empty():
		return
	if vista_activo != activo:
		vista_activo = activo
		vista["mia"] = float(mia()["vida"])
	for lado in ["rival", "mia"]:
		var ind: Dictionary = rival if lado == "rival" else mia()
		if ind.is_empty():
			continue
		var real := float(ind["vida"])
		if vista[lado] < 0.0:
			vista[lado] = real
		elif not is_equal_approx(vista[lado], real):
			var paso: float = maxf(Alimana.vida_max(ind) / 0.9, absf(real - float(vista[lado])) / 0.6) * delta / principal.ritmo()
			vista[lado] = move_toward(vista[lado], real, paso)
			queue_redraw()

## Espera a que las barras de vida terminen de moverse.
func _esperar_barras() -> void:
	await get_tree().process_frame
	while not (is_equal_approx(vista["rival"], float(rival["vida"])) and is_equal_approx(vista["mia"], float(mia()["vida"]))):
		await get_tree().process_frame

func entrada(_a: String) -> void:
	pass

func mia() -> Dictionary:
	return Partida.datos["equipo"][activo]

func _fin(resultado: String) -> bool:
	terminado.emit(resultado)
	return true

func _bucle() -> void:
	var P = principal
	var fr := Alimana.ficha(rival)
	Partida.marcar_vista(rival["especie"])
	queue_redraw()
	if salvaje:
		await P.decir("¡Te sale al paso %s! (%s)" % [fr["nombre"], fr["nombre_comun"]])
	await P.decir("¡Adelante, %s!" % Alimana.nombre(mia()))
	while true:
		queue_redraw()
		var op: int = await P.elegir("¿Qué hace %s?" % Alimana.nombre(mia()), [
			"Luchar",
			"Lanzar red (%d)" % (Partida.cuantos("red") + Partida.cuantos("red_fina")),
			"Ungüento (%d)" % Partida.cuantos("unguento"),
			"Cambiar",
			"Huir",
		], false, 0, {"estilo": "acciones"})
		if op == 0:
			var atqs: Array = mia()["ataques"]
			var nombres: Array = []
			for id in atqs:
				var a: Dictionary = Datos.ataques[id]
				nombres.append("%s  ·  %s" % [a["nombre"], Datos.nombre_tipo(a["tipo"])])
			nombres.append("Atrás")
			var e: int = await P.elegir("Elige ataque.", nombres, true, 0, {"estilo": "ataques", "ids": atqs})
			if e < 0 or e >= atqs.size():
				continue
			if await _ronda(atqs[e]):
				return
		elif op == 1:
			if not salvaje:
				await P.decir(aviso_red if aviso_red != "" else "No se captura la alimaña de otra persona.")
				continue
			var redes: Array = []
			for id_red in ["red", "red_fina"]:
				if Partida.cuantos(id_red) > 0:
					redes.append(id_red)
			if redes.is_empty():
				await P.decir("No te quedan redes de captura.")
				continue
			var cual: String = redes[0]
			if redes.size() > 1:
				var nombres_red: Array = []
				for id_red in redes:
					nombres_red.append("%s (%d)" % [str(Datos.articulo(id_red).get("nombre", id_red)), Partida.cuantos(id_red)])
				nombres_red.append("Atrás")
				var kr: int = await P.elegir("¿Qué red lanzas?", nombres_red, true)
				if kr < 0 or kr >= redes.size():
					continue
				cual = redes[kr]
			Partida.sumar(cual, -1)
			if await _intento_captura(float(Datos.articulo(cual).get("captura", 1.0))):
				return
			if await _ataque_rival():
				return
		elif op == 2:
			if not await P.usar_unguento(mia()):
				continue
			queue_redraw()
			if await _ataque_rival():
				return
		elif op == 3:
			var i: int = await P.ver_equipo("elegir", activo)
			if i < 0 or i == activo:
				continue
			if not Alimana.en_pie(Partida.datos["equipo"][i]):
				await P.decir("%s no está para combatir." % Alimana.nombre(Partida.datos["equipo"][i]))
				continue
			activo = i
			queue_redraw()
			await P.decir("¡Adelante, %s!" % Alimana.nombre(mia()))
			if await _ataque_rival():
				return
		else:
			if not salvaje:
				await P.decir("No puedes dejar este combate a medias.")
				continue
			var prob := 0.95 if Alimana.valor(mia(), "velocidad") >= Alimana.valor(rival, "velocidad") else 0.75
			if Partida.rng.randf() < prob:
				await P.decir("Te alejas sin hacer ruido.")
				_fin("huida")
				return
			await P.decir("¡No consigues alejarte!")
			if await _ataque_rival():
				return

## Una ronda completa: las dos atacan, primero la más rápida. Devuelve true si el combate ha terminado.
func _ronda(id_mio: String) -> bool:
	var id_rival: String = rival["ataques"][Partida.rng.randi() % rival["ataques"].size()]
	if Alimana.valor(mia(), "velocidad") >= Alimana.valor(rival, "velocidad"):
		await _atacar(mia(), rival, id_mio, true)
		if rival["vida"] <= 0:
			return await _rival_cae()
		await _atacar(rival, mia(), id_rival, false)
		if mia()["vida"] <= 0:
			return await _mia_cae()
	else:
		await _atacar(rival, mia(), id_rival, false)
		if mia()["vida"] <= 0:
			return await _mia_cae()
		await _atacar(mia(), rival, id_mio, true)
		if rival["vida"] <= 0:
			return await _rival_cae()
	return false

func _ataque_rival() -> bool:
	var id_rival: String = rival["ataques"][Partida.rng.randi() % rival["ataques"].size()]
	await _atacar(rival, mia(), id_rival, false)
	if mia()["vida"] <= 0:
		return await _mia_cae()
	return false

func _atacar(atacante: Dictionary, defensor: Dictionary, id: String, soy_yo: bool) -> void:
	var P = principal
	var atq: Dictionary = Datos.ataques[id]
	var quien := Alimana.nombre(atacante)
	if not soy_yo and salvaje:
		quien += " salvaje"
	# El aviso se queda en pantalla, un respiro, la embestida, y solo entonces se ve qué ha pasado.
	var aviso = P.mostrar("%s usa %s." % [quien, atq["nombre"]])
	await P.pausa(0.7)
	embiste = "mia" if soy_yo else "rival"
	embiste_t = T_EMBISTE
	await P.pausa(T_EMBISTE)
	var g := Alimana.golpe(atacante, defensor, id, Partida.rng)
	if g["fallo"]:
		await P.pausa(0.5)
		P.cerrar(aviso)
		await P.decir("¡Falla!")
		return
	defensor["vida"] = max(0, defensor["vida"] - g["danio"])
	golpe_a = "rival" if soy_yo else "mia"
	golpe_t = 0.45
	queue_redraw()
	await _esperar_barras()
	await P.pausa(0.45)
	P.cerrar(aviso)
	if g["eficacia"] > 1.0:
		await P.decir("¡Le hace mucho daño!")
	elif g["eficacia"] < 1.0:
		await P.decir("Apenas le hace daño.")

func _rival_cae() -> bool:
	await principal.pausa(0.4)
	var P = principal
	if salvaje:
		await P.decir("%s se da por vencida y vuelve al monte." % Alimana.nombre(rival))
	else:
		await P.decir("%s no puede seguir." % Alimana.nombre(rival))
	await _dar_exp(Alimana.exp_que_da(rival))
	return _fin("victoria")

func _dar_exp(cantidad: int) -> void:
	var P = principal
	var ind := mia()
	await P.decir("%s gana %d puntos de experiencia." % [Alimana.nombre(ind), cantidad])
	for e in Alimana.ganar_exp(ind, cantidad):
		queue_redraw()
		match e["tipo"]:
			"nivel":
				await P.decir("¡%s sube al nivel %d!" % [e["nombre"], e["nivel"]])
			"ataque":
				await P.decir("¡%s aprende %s!" % [e["nombre"], Datos.ataques[e["ataque"]]["nombre"]])
			"etapa":
				Partida.marcar_capturada(e["especie"])
				await P.decir(["¡%s ha crecido!" % e["de"], "Ahora es %s." % e["a"]])

func _mia_cae() -> bool:
	await principal.pausa(0.4)
	var P = principal
	await P.decir("%s no puede seguir." % Alimana.nombre(mia()))
	var sig := Partida.primera_en_pie()
	if sig < 0:
		return _fin("derrota")
	activo = sig
	queue_redraw()
	await P.decir("¡Adelante, %s!" % Alimana.nombre(mia()))
	return false

func _intento_captura(factor: float = 1.0) -> bool:
	var P = principal
	var aviso = P.mostrar("Lanzas la red de captura...")
	await P.pausa(0.6)
	var tirada := Partida.rng.randf()
	var dentro: bool = tirada < Alimana.prob_captura(rival) * factor
	# La red cae y la alimaña forcejea: hasta tres meneos antes de saber si aguanta.
	rival_en_red = true
	queue_redraw()
	await P.pausa(0.5)
	for k in (3 if dentro else (1 if tirada > 0.8 else 2)):
		tiembla_t = 0.4
		await P.pausa(0.85)
	P.cerrar(aviso)
	if dentro:
		var nombre := Alimana.nombre(rival)
		await P.decir("¡%s queda dentro de la red! La has capturado." % nombre)
		var donde := Partida.aniadir(rival)
		if Partida.tiene_cuaderno():
			await P.decir("Anotas a %s en el Cuaderno de campo." % nombre)
		if donde == "caja":
			await P.decir("Tu equipo está completo: %s se queda en el arca, al cuidado de la Dra. Blanco." % nombre)
		return _fin("captura")
	rival_en_red = false
	queue_redraw()
	await P.decir("¡%s se zafa de la red!" % Alimana.nombre(rival))
	return false

# ---------------------------------------------------------------- pintar

## Dónde va cada cosa. En el móvil en vertical (con el panel táctil debajo) el combate usa todo el alto:
## de arriba abajo, ficha del rival, rival, la mía, mi ficha y el cuadro de texto. Si no, el diseño apaisado de siempre.
func plan() -> Dictionary:
	var hueco: float = principal.hueco_combate() if principal != null else 0.0
	if hueco < 240.0:
		return {"alto": false, "arriba": 0.0, "horizonte": 180.0, "zoom": 1.0,
			"rival_pie": Vector2(700, 330), "rival_esc": 7.0, "mia_pie": Vector2(170, 530), "mia_esc": 8.0,
			"ficha_rival": Rect2(36, 36, 420, 100), "ficha_mia": Rect2(336, 392, 328, 144)}
	var zoom := 1.3  # las fichas, más grandes para leerlas en el móvil
	var a := -hueco + 64.0  # deja libre la franja de la hora y la cámara del móvil
	var b := 536.0          # justo encima del cuadro de texto
	var alto_r := 100.0 * zoom
	var alto_m := 144.0 * zoom
	var lado: float = clampf((b - a - alto_r - alto_m - 72.0) / 2.0, 224.0, 480.0)
	lado = UI.lado_entero(128.0, lado)
	var aire: float = maxf(12.0, (b - a - alto_r - alto_m - 2.0 * lado) / 3.0)
	var esc := lado / 32.0
	var y_rival := a + alto_r + aire
	var y_mia := y_rival + lado + aire
	return {"alto": true, "arriba": -hueco, "horizonte": y_rival + lado * 0.5, "zoom": zoom,
		"rival_pie": Vector2(960.0 - 44.0 - lado / 2.0, y_rival + lado - 2.0 * esc), "rival_esc": esc,
		"mia_pie": Vector2(44.0 + lado / 2.0, y_mia + lado - 2.0 * esc), "mia_esc": esc,
		"ficha_rival": Rect2(36, a, 420 * zoom, alto_r), "ficha_mia": Rect2(960.0 - 36.0 - 328.0 * zoom, b - alto_m, 328 * zoom, alto_m)}

## Desplazamiento de quien embiste: un salto corto hacia el contrario y vuelta.
func _salto(lado: String, esc: float = 7.0) -> Vector2:
	if embiste != lado or embiste_t <= 0.0:
		return Vector2.ZERO
	var f := sin(PI * (1.0 - embiste_t / T_EMBISTE)) * esc / 7.0
	return Vector2(70, -40) * f if lado == "mia" else Vector2(-70, 40) * f

func _elipse(c: Vector2, r: Vector2, color: Color) -> void:
	var pts := PackedVector2Array()
	for k in 36:
		var ang := TAU * k / 36.0
		pts.append(c + Vector2(cos(ang) * r.x, sin(ang) * r.y))
	draw_colored_polygon(pts, color)

func _caja_info(donde: Rect2, ind: Dictionary, con_numeros: bool, zoom: float = 1.0) -> void:
	var r := Rect2(Vector2.ZERO, donde.size / zoom)
	draw_set_transform(donde.position, 0.0, Vector2(zoom, zoom))
	UI.panel(self, r)
	var f := Alimana.ficha(ind)
	UI.texto(self, r.position + Vector2(22, 12), Alimana.nombre(ind), 30)
	UI.texto(self, r.position + Vector2(r.size.x - 130, 12), "Nv %d" % ind["nivel"], 30, UI.TINTA, 110, HORIZONTAL_ALIGNMENT_RIGHT)
	draw_rect(Rect2(r.position + Vector2(22, 56), Vector2(96, 26)), Datos.color_tipo(f["tipo"]))
	UI.texto(self, r.position + Vector2(22, 56), Datos.nombre_tipo(f["tipo"]), 20, UI.PAPEL, 96, HORIZONTAL_ALIGNMENT_CENTER)
	var v: float = float(vista["mia" if con_numeros else "rival"])
	if v < 0.0:
		v = float(ind["vida"])
	UI.barra(self, Rect2(r.position + Vector2(130, 58), Vector2(r.size.x - 152, 22)), v / Alimana.vida_max(ind))
	if con_numeros:
		UI.texto(self, r.position + Vector2(130, 86), "Vida %d / %d" % [int(ceil(v)), Alimana.vida_max(ind)], 22)
		var frac := float(ind["exp"]) / Alimana.exp_para_subir(ind["nivel"])
		draw_rect(Rect2(r.position + Vector2(22, 120), Vector2(r.size.x - 44, 8)), Color("3d4a4c"))
		draw_rect(Rect2(r.position + Vector2(22, 120), Vector2((r.size.x - 44) * clampf(frac, 0, 1), 8)), Color("3f8fc0"))
	draw_set_transform(Vector2.ZERO)

func _draw() -> void:
	var pl := plan()
	var arriba: float = pl["arriba"]
	var hz: float = pl["horizonte"]
	var noche := Datos.es_de_noche()
	var cielo := ["2a3d5a", "34496a", "3f567a"] if noche else ["c0d8e0", "d3e6e2", "e6efdc"]
	draw_rect(Rect2(0, arriba - 900, 960, hz - 180 - arriba + 900), Color(cielo[0]))  # el cielo llena lo que haya por arriba
	for k in 3:
		draw_rect(Rect2(0, hz - 180 + k * 60, 960, 60), Color(cielo[k]))
	_elipse(Vector2(250, hz + 10), Vector2(380, 60), Color("6f8f8c") if noche else Color("a8c0bc"))
	_elipse(Vector2(760, hz + 16), Vector2(340, 50), Color("5f807c") if noche else Color("98b4ae"))
	draw_rect(Rect2(0, hz, 960, 720 - hz + 1440), Color("5f8f5a") if noche else Color("dcecc8"))
	for k in int((720.0 - hz) / 40.0) + 30:
		draw_rect(Rect2(0, hz + 20 + k * 40, 960, 4), Color("557f52") if noche else Color("cfe3b8"))
	# Rival, arriba a la derecha
	var pr: Vector2 = pl["rival_pie"]
	var er: float = pl["rival_esc"]
	var kr := er / 7.0
	_elipse(pr, Vector2(190, 46) * minf(kr, 1.5), Color("5a9a52"))
	_elipse(pr - Vector2(0, 4), Vector2(170, 36) * minf(kr, 1.5), Color("7fb069"))
	if not rival.is_empty():
		var tr := Arte.alimana(rival["especie"])
		var parpadea := golpe_a == "rival" and golpe_t > 0.0 and int(golpe_t * 16) % 2 == 0
		if rival_en_red:
			var meneo := Vector2(sin(tiembla_t * 32.0) * 14.0 * kr, 0) if tiembla_t > 0.0 else Vector2.ZERO
			draw_set_transform(pr + meneo, 0.0, Vector2(kr, kr))
			_elipse(Vector2(0, -40), Vector2(70, 56), Color("c9a26b"))
			for k in 5:
				draw_line(Vector2(-60 + k * 30, -90), Vector2(-60 + k * 30, 14), Color("5e3d20"), 4)
				draw_line(Vector2(-68, -80 + k * 22), Vector2(68, -80 + k * 22), Color("5e3d20"), 4)
			draw_set_transform(Vector2.ZERO)
		elif (rival["vida"] > 0 or float(vista["rival"]) > 0.5) and not parpadea:
			UI.alimana(self, tr, pr - Vector2(16, 30) * er + _salto("rival", er), er)
		_caja_info(pl["ficha_rival"], rival, false, pl["zoom"])
	# La mía, abajo a la izquierda, mirando a la derecha
	var pm: Vector2 = pl["mia_pie"]
	var em: float = pl["mia_esc"]
	var km := em / 8.0
	_elipse(pm, Vector2(200, 46) * minf(km, 1.4), Color("5a9a52"))
	_elipse(pm - Vector2(0, 4), Vector2(180, 36) * minf(km, 1.4), Color("7fb069"))
	if not Partida.datos["equipo"].is_empty():
		var m := mia()
		var tm := Arte.alimana(m["especie"])
		var parp := golpe_a == "mia" and golpe_t > 0.0 and int(golpe_t * 16) % 2 == 0
		if (m["vida"] > 0 or float(vista["mia"]) > 0.5) and not parp:
			UI.alimana(self, tm, pm - Vector2(16, 30) * em + _salto("mia", em), em, true)
		_caja_info(pl["ficha_mia"], m, true, pl["zoom"])
