extends Control
## Combate por turnos contra una alimaña. Emite terminado("victoria" | "captura" | "huida" | "derrota").

signal terminado(resultado)

const UI = preload("res://codigo/ui.gd")
const Alimana = preload("res://codigo/alimana.gd")
const Laboratorio = preload("res://codigo/laboratorio.gd")

var principal
var rival: Dictionary = {}
var salvaje := true
var reserva: Array = []       ## combate fijo con varias alimañas: las que quedan por salir
var frases_entre: Array = []  ## lo que dice su dueño al caer cada una
var captura_fija := false     ## combate fijo en el que la red sí funciona (capturar para marcar y soltar)
var aviso_red := ""  ## lo que se dice al intentar capturar en un combate que no es salvaje
var red_inutil := false       ## la red se lanza y se gasta, pero la alimaña siempre se zafa (el Viejo del Risco, 15-12)
var huye_turnos := 0          ## si no es 0: pasados esos turnos sin ganarle, se va; el combate acaba en «se_va»
var texto_se_va := ""         ## lo que se dice cuando se va
var entre_turnos: Array = []  ## datos que se van diciendo entre turno y turno (los guardianes, 15-12)
var _dicho_turno := 0
var turnos := 0               ## turnos gastados (cada ronda de ataques, red, ungüento, cambio o huida fallida)
var activo := 0
var rival_en_red := false
var golpe_a := ""  # "rival" o "mia": parpadea al recibir daño
var golpe_t := 0.0
var vista := {"rival": -1.0, "mia": -1.0}  ## vida que enseña cada barra: baja poco a poco hasta la de verdad
var vista_activo := -1
var embiste := ""   # "rival" o "mia": quién se lanza a atacar
var embiste_t := 0.0
var tiembla_t := 0.0  # la red se menea mientras la alimaña forcejea
## Lanzar la red (15-12, hilo «Mejorar la animación de la red»): vuela enrollada en arco, se abre en el aire con sus
## plomos, cae sobre la alimaña como una campana (se la ve debajo), se mece con cada forcejeo y al final se cierra
## con un nudo y brillos o sale despedida cuando se zafa.
var red_fase := ""            ## "", "vuela", "abre", "cae", "dentro", "atrapada", "zafa"
var red_t := 0.0              ## segundos dentro de la fase (al ritmo del combate)
var red_dur := 1.0
var red_lado := 1.0           ## hacia dónde se mece en el forcejeo de ahora
const T_TIEMBLA := 0.55
const T_EMBISTE := 0.28
# Entrada al combate: "maleza" (salvaje), "coto" (guardas), "jefe" (el venado y otros grandes) o "sala" (entre móviles).
var intro := ""
var intro_t := 0.0
var intro_dur := 0.0
var intro_salta := false
var _base := Vector2.ZERO  ## temblor de toda la pantalla (entrada de los grandes)
var participantes: Array = []  ## las mías que han salido al campo en este combate
var nueva := false  ## primera vez que se ve esta especie (con el Cuaderno ya en la mochila)
## Subidas y bajadas de este combate (Alimana.estado_nuevo) de la que está en el campo en cada lado.
## No van en la partida: se borran al acabar el combate, y las de un lado al cambiar o caer su alimaña.
var estados := {"mia": Alimana.estado_nuevo(), "rival": Alimana.estado_nuevo()}
var ultimo_rival := ""  ## último ataque que usó el rival (para que no repita uno de solo efecto)
## Quién reta y cuántas le quedan (D-POKEHISPANIA-COMBATE-CUANTAS-QUEDAN): solo contra entrenadores y en red.
var retador: Dictionary = {}  ## {nombre, sprite} de quien reta (la cosa del mapa); vacío = «Te retan»
var total_rival := 0          ## alimañas que traía el rival al empezar
var caidas_rival := 0         ## las que ya no pueden seguir
var presenta := false         ## se está enseñando la pantalla de presentación

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	activo = max(0, Partida.primera_en_pie())
	_bucle.call_deferred()

func _process(delta: float) -> void:
	if intro != "":
		intro_t += delta / principal.ritmo()
		if intro == "sala" and (intro_t >= intro_dur or intro_salta):
			intro = ""
		queue_redraw()
	if golpe_t > 0.0:
		golpe_t -= delta
		queue_redraw()
	if embiste_t > 0.0:
		embiste_t -= delta
		queue_redraw()
	if tiembla_t > 0.0:
		tiembla_t -= delta / principal.ritmo()
		queue_redraw()
	if red_fase != "":
		red_t += delta / principal.ritmo()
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

func entrada(a: String) -> void:
	if a in ["aceptar", "cancelar"]:
		saltar_entrada()

func _input(ev: InputEvent) -> void:
	if intro != "" and ((ev is InputEventScreenTouch or ev is InputEventMouseButton) and ev.pressed):
		saltar_entrada()

## La entrada se salta tocando la pantalla o con aceptar.
func saltar_entrada() -> void:
	if intro != "":
		intro_salta = true

func _dur_entrada(tipo: String) -> float:
	var d = Datos.cfg("entrada_combate", {})
	return float(d.get(tipo, 0.0)) if d is Dictionary else 0.0

## Enseña la entrada y espera a que termine (o a que se la salten). Devuelve si la hubo.
func _entrada(tipo: String) -> bool:
	intro_dur = _dur_entrada(tipo)
	if intro_dur <= 0.0:
		return false
	intro = tipo
	intro_t = 0.0
	intro_salta = false
	while intro_t < intro_dur and not intro_salta:
		await get_tree().process_frame
	intro = ""
	queue_redraw()
	return true

## Apunta a la que está en el campo como participante del combate.
func _apunta() -> void:
	var ind := mia()
	for p in participantes:
		if is_same(p, ind):
			return
	participantes.append(ind)

func mia() -> Dictionary:
	return Partida.datos["equipo"][activo]

func _fin(resultado: String) -> bool:
	_sale("mia")
	_sale("rival")
	terminado.emit(resultado)
	return true

## La alimaña de ese lado deja el campo (cambio, caída o fin del combate): sus subidas y bajadas se borran.
func _sale(lado: String) -> void:
	estados[lado] = Alimana.estado_nuevo()
	if lado == "rival":
		ultimo_rival = ""

## Cómo se llama en los textos a la de ese lado.
func _nombre(lado: String) -> String:
	if lado == "mia":
		return Alimana.nombre(mia())
	return Alimana.nombre(rival) + (" salvaje" if salvaje else "")

## El ataque que usa el rival este turno (la regla está en Alimana.ataque_de_maquina).
func _elige_rival() -> String:
	ultimo_rival = Alimana.ataque_de_maquina(rival, estados["rival"], estados["mia"], ultimo_rival, Partida.rng)
	return ultimo_rival

## Las bolitas de un lado ("mia" o "rival"): una por alimaña, true = en pie. Contra salvajes el rival no lleva.
func bolitas(lado: String) -> Array:
	var r: Array = []
	if lado == "mia":
		for ind in Partida.datos["equipo"]:
			r.append(Alimana.en_pie(ind))
	elif not salvaje:
		for i in maxi(total_rival, 1):
			r.append(i >= caidas_rival)
	return r

func _nombre_retador() -> String:
	var n := str(retador.get("nombre", "")).strip_edges()
	return n.substr(0, 1).to_upper() + n.substr(1) if n != "" else ""

func _frase_reto() -> String:
	var n := bolitas("rival").size()
	var lleva := "Lleva %d alimaña%s." % [n, "" if n == 1 else "s"]
	return ("¡%s te reta! %s" % [_nombre_retador(), lleva]) if _nombre_retador() != "" else ("¡Te retan! %s" % lleva)

## Antes del primer turno contra un entrenador: quién reta, tú, y las bolitas de cada equipo. Se pasa tocando.
func _presentacion() -> void:
	presenta = true
	queue_redraw()
	await principal.decir(_frase_reto())
	presenta = false
	queue_redraw()

func _bucle() -> void:
	var P = principal
	var fr := Alimana.ficha(rival)
	nueva = Partida.tiene_cuaderno() and not Partida.datos["cuaderno"].has(rival["especie"])
	Partida.marcar_vista(rival["especie"])
	queue_redraw()
	if not salvaje:
		total_rival = 1 + reserva.size()
		# Presentación solo si reta una persona (o no se sabe quién): un animal que cierra el paso no «reta».
		if retador.is_empty() or str(retador.get("sprite", "")).begins_with("personas/"):
			await _presentacion()
	await _entrada("maleza" if salvaje else str(rival.get("entrada", "coto")))
	Sonido.grito(rival["especie"])
	if salvaje:
		await P.decir("¡Ha salido %s!" % fr["nombre"])
	_apunta()
	await P.decir("¡Adelante, %s!" % Alimana.nombre(mia()))
	while true:
		queue_redraw()
		if huye_turnos > 0 and turnos >= huye_turnos:
			await P.decir(texto_se_va if texto_se_va != "" else "%s se va." % Alimana.nombre(rival))
			_fin("se_va")
			return
		if not entre_turnos.is_empty() and turnos > _dicho_turno:
			_dicho_turno = turnos
			await P.decir(str(entre_turnos.pop_front()))
		var op: int = await P.elegir("¿Qué hará %s?" % Alimana.nombre(mia()), [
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
			var e: int = await P.elegir("¿Qué ataque?", nombres, true, 0, {"estilo": "ataques", "ids": atqs})
			if e < 0 or e >= atqs.size():
				continue
			if await _ronda(atqs[e]):
				return
		elif op == 1:
			if not salvaje and not captura_fija and not red_inutil:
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
			if red_inutil:
				await _red_inutil()
			elif await _intento_captura(float(Datos.articulo(cual).get("captura", 1.0))):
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
			_sale("mia")
			_apunta()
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

## Una ronda completa: las dos atacan, primero la más rápida (o la que usa un ataque que «golpea antes»).
## Devuelve true si el combate ha terminado.
func _ronda(id_mio: String) -> bool:
	turnos += 1
	var id_rival: String = _elige_rival()
	var yo_antes: bool = Alimana.valor(mia(), "velocidad") >= Alimana.valor(rival, "velocidad")
	var ad := Alimana.adelanta(id_mio, id_rival)
	if ad != 0 and (ad > 0) != yo_antes:
		yo_antes = ad > 0
		await principal.decir("¡%s se adelanta!" % _nombre("mia" if yo_antes else "rival"))
	if yo_antes:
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
	turnos += 1
	var id_rival: String = _elige_rival()
	await _atacar(rival, mia(), id_rival, false)
	if mia()["vida"] <= 0:
		return await _mia_cae()
	await load("res://codigo/plantas.gd").en_combate(self)  # si lleva una planta y le hace falta, se la come sola
	return false

func _atacar(atacante: Dictionary, defensor: Dictionary, id: String, soy_yo: bool) -> void:
	var P = principal
	var atq: Dictionary = Datos.ataques[id]
	var lado := "mia" if soy_yo else "rival"
	var otro := "rival" if soy_yo else "mia"
	var quien := _nombre(lado)
	var ea: Dictionary = estados[lado]
	var ed: Dictionary = estados[otro]
	if ea["aturdida"]:
		ea["aturdida"] = false
		await P.decir("%s está aturdida y pierde el turno." % quien)
		return
	# El aviso se queda en pantalla, un respiro, la embestida, y solo entonces se ve qué ha pasado.
	var aviso = P.mostrar("%s usa %s." % [quien, atq["nombre"]])
	await P.pausa(0.7)
	embiste = lado
	embiste_t = T_EMBISTE
	await P.pausa(T_EMBISTE)
	var num := Laboratorio.antes_del_golpe(atacante, defensor, id, ea, ed)  # el «de X a Y» se calcula antes de que el efecto cambie nada
	var g := Alimana.golpe(atacante, defensor, id, Partida.rng, ea, ed)
	num = Laboratorio.golpe(atacante, defensor, id, g, soy_yo, num)  # números del laboratorio del creador; fuera de él, ""
	if g["fallo"]:
		await P.pausa(0.5)
		P.cerrar(aviso)
		await P.decir("¡Falla!" + num)
		return
	if g["danio"] > 0:
		defensor["vida"] = max(0, defensor["vida"] - g["danio"])
		golpe_a = otro
		golpe_t = 0.45
		Sonido.efecto("golpe")
		if g["eficacia"] > 1.0 and P.panel != null: P.panel.vibrar(P.panel.VIBRA_GOLPE)  # golpe fuerte: vibración más larga
		queue_redraw()
		await _esperar_barras()
	await P.pausa(0.45)
	P.cerrar(aviso)
	# Lo que se dice: primero cuánto daño, después el efecto. Una frase por pantalla.
	var paginas: Array = []
	if g["danio"] > 0 and g["eficacia"] > 1.0:
		paginas.append("¡Le hace mucho daño!" + num)
	elif g["danio"] > 0 and g["eficacia"] < 1.0:
		paginas.append("Apenas le hace daño." + num)
	elif num != "":
		paginas.append(num.strip_edges())
	paginas.append_array(Alimana.aplicar_efecto(id, g, atacante, ea, ed, Partida.rng, quien, _nombre(otro), defensor["vida"] > 0))
	queue_redraw()
	if not paginas.is_empty():
		await P.decir(paginas)

func _rival_cae() -> bool:
	await principal.pausa(0.4)
	var P = principal
	if salvaje:
		await P.decir("%s se da por vencida y vuelve al monte." % Alimana.nombre(rival))
	else:
		await P.decir("%s no puede seguir." % Alimana.nombre(rival))
	Laboratorio.cae(rival)  # solo apunta, y solo en el laboratorio del creador
	caidas_rival += 1
	queue_redraw()
	await _dar_exp(Alimana.exp_que_da(rival))
	if not reserva.is_empty():
		# Su dueño saca la siguiente.
		if not frases_entre.is_empty():
			await P.decir(str(frases_entre.pop_front()))
		rival = reserva.pop_front()
		_sale("rival")
		vista["rival"] = -1.0
		Partida.marcar_vista(rival["especie"])
		queue_redraw()
		Sonido.grito(rival["especie"])
		await P.decir("¡Sale %s!" % Alimana.nombre(rival))
		return false
	if salvaje and nueva:
		await P.decir("%s queda apuntada en el Cuaderno como vista." % Alimana.ficha(rival)["nombre"])
	return _fin("victoria")

## La experiencia entera para cada una de las mías que ha salido a este combate y sigue en pie
## (aunque la cambiaran por otra); las debilitadas no ganan nada.
func _dar_exp(cantidad: int) -> void:
	var P = principal
	_apunta()
	var ganan: Array = []
	for ind in participantes:
		if Alimana.en_pie(ind) and Partida.datos["equipo"].has(ind):
			ganan.append(ind)
	if ganan.is_empty():
		return
	var nombres: Array = []
	for ind in ganan:
		nombres.append(Alimana.nombre(ind))
	var quienes: String = nombres[0] if nombres.size() == 1 else ", ".join(nombres.slice(0, nombres.size() - 1)) + " y " + nombres[-1]
	await P.decir("%s %s %d puntos de experiencia." % [quienes, "gana" if nombres.size() == 1 else "ganan", cantidad])
	for ind in ganan:
		for e in Alimana.ganar_exp(ind, cantidad, true):
			queue_redraw()
			match e["tipo"]:
				"nivel":
					Sonido.efecto("nivel")
					await P.decir("¡%s sube al nivel %d!" % [e["nombre"], e["nivel"]])
				"ataque":
					await P.decir("¡%s aprende %s!" % [e["nombre"], Datos.ataques[e["ataque"]]["nombre"]])
				"ataque_lleno":
					await _quinto_ataque(ind, str(e["ataque"]), str(e["nombre"]))
				"etapa":
					Partida.marcar_capturada(e["especie"])
					await P.decir(["¡%s ha crecido!" % e["de"], "Ahora es %s." % e["a"]])

## Ya sabe cuatro ataques y le toca aprender otro: el jugador elige cuál olvida, o que no aprenda el nuevo.
## Usa la caja de texto y la lista de siempre (en el móvil, los botones del panel).
## quien: cómo se llamaba al subir de nivel (si después ha crecido, eso se cuenta más tarde).
func _quinto_ataque(ind: Dictionary, nuevo: String, quien: String) -> void:
	var P = principal
	var a: Dictionary = Datos.ataques[nuevo]
	var que := "%s · fuerza %d" % [Datos.nombre_tipo(a["tipo"]), int(a["potencia"])]
	if Alimana.texto_efecto(nuevo) != "":
		que += " · " + Alimana.texto_efecto(nuevo)
	await P.decir(["¡%s quiere aprender %s!\n%s." % [quien, a["nombre"], que], "Pero ya sabe cuatro ataques.\nElige cuál olvida, o que no aprenda %s." % a["nombre"]])
	while true:
		var sabe: Array = ind["ataques"].duplicate()
		var ops: Array = []
		for id in sabe:
			ops.append("%s · %s %d" % [Datos.ataques[id]["nombre"], Datos.nombre_tipo(Datos.ataques[id]["tipo"]), int(Datos.ataques[id]["potencia"])])
		ops.append("No aprender %s" % a["nombre"])
		var k: int = await P.elegir("¿Qué ataque olvida %s?" % quien, ops, false, sabe.size(), {"aprender": nuevo, "olvidar": sabe})
		if k < 0 or k >= sabe.size():
			var seguro: int = await P.elegir("¿Seguro que %s no aprende %s?" % [quien, a["nombre"]], ["Sí, no lo aprende", "No, vuelvo a elegir"], false, 0, {"confirma": nuevo})
			if seguro != 0:
				continue
			await P.decir("%s no aprende %s." % [quien, a["nombre"]])
			return
		Alimana.aprender(ind, nuevo, sabe[k])
		await P.decir("%s olvida %s y aprende %s." % [quien, Datos.ataques[sabe[k]]["nombre"], a["nombre"]])
		return

func _mia_cae() -> bool:
	await principal.pausa(0.4)
	var P = principal
	await P.decir("%s no puede seguir." % Alimana.nombre(mia()))
	var sig := Partida.primera_en_pie()
	if sig < 0:
		return _fin("derrota")
	activo = sig
	_sale("mia")
	_apunta()
	queue_redraw()
	await P.decir("¡Adelante, %s!" % Alimana.nombre(mia()))
	return false

func _fase_red(fase: String, dur: float) -> void:
	red_fase = fase
	red_t = 0.0
	red_dur = dur
	queue_redraw()
	if dur > 0.0:
		await principal.pausa(dur)

## La red vuela enrollada, se abre en el aire y cae encima. Al acabar, la alimaña ya está debajo.
func _lanzar_red() -> void:
	Sonido.efecto("red_lanza")
	await _fase_red("vuela", 0.5)
	await _fase_red("abre", 0.2)
	await _fase_red("cae", 0.16)
	Sonido.efecto("red_cae")
	rival_en_red = true
	await _fase_red("dentro", 0.0)
	await principal.pausa(0.45)

## Un forcejeo: la campana se mece hacia un lado, da un saltito y levanta polvo.
func _forcejeo() -> void:
	red_lado = -red_lado
	tiembla_t = T_TIEMBLA
	Sonido.efecto("red_meneo")
	await principal.pausa(0.85)

## Se zafa: la alimaña pega un brinco y la red sale despedida.
func _red_fuera() -> void:
	Sonido.efecto("red_zafa")
	tiembla_t = 0.0
	await _fase_red("zafa", 0.45)
	red_fase = ""
	rival_en_red = false
	queue_redraw()

## La red que no sirve (el Viejo del Risco): cae, la alimaña forcejea un momento y se suelta siempre. La red se gasta.
func _red_inutil() -> void:
	var P = principal
	var aviso = P.mostrar("Lanzas la red de captura...")
	await _lanzar_red()
	await _forcejeo()
	P.cerrar(aviso)
	await _red_fuera()
	await P.decir("Se zafa de la red como si no estuviera.")

func _intento_captura(factor: float = 1.0) -> bool:
	var P = principal
	var aviso = P.mostrar("Lanzas la red de captura...")
	var tirada := Partida.rng.randf()
	var dentro: bool = tirada < Alimana.prob_captura(rival) * factor
	# La red vuela, cae y la alimaña forcejea: hasta tres meneos antes de saber si aguanta.
	await _lanzar_red()
	for k in (3 if dentro else (1 if tirada > 0.8 else 2)):
		await _forcejeo()
	P.cerrar(aviso)
	if dentro and P.panel != null: P.panel.vibrar(P.panel.VIBRA_CAPTURA)  # captura: vibración más larga
	if dentro:
		Sonido.efecto("captura")
		await _fase_red("atrapada", 0.0)  # el nudo se cierra y brilla
		await P.pausa(0.6)
		var nombre := Alimana.nombre(rival)
		if captura_fija:
			# Se captura para marcarla y soltarla: no va al equipo, pero consta en el Cuaderno.
			await P.decir("¡%s está en la red!" % nombre)
			Partida.marcar_capturada(rival["especie"])
			return _fin("captura")
		await P.decir("¡%s queda dentro de la red! La has capturado." % nombre)
		var donde := Partida.aniadir(rival)
		if Partida.tiene_cuaderno():
			await P.decir("Anotas a %s en el Cuaderno de campo." % nombre)
		if donde == "caja":
			await P.decir("Tu equipo está completo: %s se queda en el arca, al cuidado de la Dra. Blanco." % nombre)
		return _fin("captura")
	await _red_fuera()
	await P.decir("¡%s se zafa de la red!" % Alimana.nombre(rival))
	return false

# ---------------------------------------------------------------- pintar

## Dónde va cada cosa. En el móvil en vertical (con el panel táctil debajo) el combate usa todo el alto:
## de arriba abajo, ficha del rival, rival, la mía, mi ficha y el cuadro de texto. Si no, el diseño apaisado de siempre.
func plan() -> Dictionary:
	var hueco: float = principal.hueco_combate() if principal != null else 0.0
	if hueco >= 240.0:
		return _plan_movil(hueco)
	if hueco < 240.0:
		return {"alto": false, "arriba": 0.0, "horizonte": 180.0, "zoom": 1.0,
			"rival_pie": Vector2(700, 330), "rival_esc": 7.0, "mia_pie": Vector2(170, 530), "mia_esc": 8.0,
			"ficha_rival": Rect2(36, 36, 420, 100), "ficha_mia": Rect2(336, 392, 328, 144)}
	# La colocación de siempre (rival arriba a la derecha, la mía abajo a la izquierda con su ficha al lado),
	# con el mismo tamaño de alimañas; el alto de más se reparte estirando el escenario hacia arriba.
	var zoom := 1.3  # las fichas, algo más grandes para leerlas en el móvil
	var a := -hueco + 64.0  # deja libre la franja de la hora y la cámara del móvil
	var b := 536.0          # justo encima del cuadro de texto
	var estira: float = clampf((b - a) / 500.0, 1.0, 2.2)
	var sube := func(y: float) -> float: return b - (b - y) * estira
	return {"alto": true, "arriba": -hueco, "horizonte": sube.call(180.0), "zoom": zoom,
		"rival_pie": Vector2(700, sube.call(330.0)), "rival_esc": 7.0, "mia_pie": Vector2(170, 530), "mia_esc": 8.0,
		"ficha_rival": Rect2(36, sube.call(36.0), 420 * zoom, 100 * zoom), "ficha_mia": Rect2(336, b - 144.0 * zoom, 328 * zoom, 144 * zoom)}

## Móvil en vertical (maqueta v4, D-POKEHISPANIA-COMBATE-MOVIL): la escena ocupa de arriba hasta el 55 % del alto
## y el panel táctil (texto y botones) va debajo. Medidas en puntos de la maqueta (372 × 460 la escena); en
## pantallas más bajas las piezas encogen. Las fichas van pegadas a su borde y los dibujos al contrario: al encoger,
## el hueco entre ficha y dibujo solo crece, así que nunca se pisan.
const MQ := 960.0 / 372.0
func _plan_movil(hueco: float) -> Dictionary:
	var vy: float = get_viewport().get_visible_rect().size.y
	var arriba := -hueco
	var abajo: float = minf(720.0, vy * UI.COMBATE_ESCENA - hueco)
	var alto := abajo - arriba
	var e := clampf(alto / (460.0 * MQ), 0.55, 1.0)
	var u := MQ * e
	var y := func(pt: float) -> float: return arriba + alto * pt / 460.0
	var lado_r := 144.0 * u
	var lado_m := 140.0 * u
	var rival_pie := Vector2(960.0 - 96.0 * u, y.call(214.0))
	var mia_pie := Vector2(92.0 * u, y.call(424.0))
	var fr := Rect2(12.0 * MQ, maxf(y.call(22.0), arriba + 56.0), 186.0 * u, 86.0 * u)
	var fm := Rect2(960.0 - 12.0 * MQ - 196.0 * u, y.call(330.0), 196.0 * u, 105.0 * u)
	return {"alto": true, "movil": true, "arriba": arriba, "abajo": abajo, "horizonte": y.call(150.0), "zoom": 1.3, "u": u,
		"rival_pie": rival_pie, "rival_esc": lado_r / 32.0, "mia_pie": mia_pie, "mia_esc": lado_m / 32.0,
		"rival_dibujo": Rect2(rival_pie.x - lado_r / 2.0, rival_pie.y - lado_r, lado_r, lado_r),
		"mia_dibujo": Rect2(mia_pie.x - lado_m / 2.0, mia_pie.y - lado_m, lado_m, lado_m),
		"ficha_rival": fr, "ficha_mia": fm}

## Ficha del tema (hueso, borde de tinta, sombra plana): nombre, pastilla negra «Nv N», pastilla del tipo en su
## color y barra de vida con borde; la mía, además, «vida / máx».
func _ficha_t(r: Rect2, ind: Dictionary, es_mia: bool, u: float) -> void:
	UI.caja(self, r, UI.TARJETA, 14.0 * u, 4.0 * u, 3.0 * u)
	var f := Alimana.ficha(ind)
	var x := r.position.x + 12.0 * u
	var w := r.size.x - 24.0 * u
	var yy := r.position.y + 8.0 * u
	var tam_nv := int(round(12.0 * u))
	var nv := "Nv %d" % ind["nivel"]
	var w_nv := UI.ancho_t(nv, tam_nv, 900) + 14.0 * u
	var tam := UI.cabe_t(Alimana.nombre(ind), int(round(17.0 * u)), w - w_nv - 6.0 * u, int(round(10.0 * u)), 900)
	UI.texto_t(self, Vector2(x, yy + (17.0 * u - tam) * 0.6), Alimana.nombre(ind), tam, UI.T_TINTA, -1, HORIZONTAL_ALIGNMENT_LEFT, 900)
	UI.pastilla(self, Rect2(x + w - w_nv, yy + 3.0 * u, w_nv, 17.0 * u), nv, tam_nv, true)
	yy += 27.0 * u
	var tam_t := int(round(10.0 * u))
	var tipo := Datos.nombre_tipo(f["tipo"]).to_upper()
	var ct := UI.color_carta(Datos.color_tipo(f["tipo"]))
	UI.pastilla(self, Rect2(x, yy, UI.ancho_t(tipo, tam_t, 900) + 20.0 * u, 17.0 * u), tipo, tam_t, false, ct, UI.BLANCO)
	yy += 23.0 * u
	var v: float = float(vista["mia" if es_mia else "rival"])
	if v < 0.0:
		v = float(ind["vida"])
	UI.barra_t(self, Rect2(x, yy, w, 13.0 * u), v / Alimana.vida_max(ind))
	if es_mia:
		var tam_n := int(round(11.0 * u))
		UI.texto_t(self, Vector2(x, yy + 15.0 * u), "%d / %d" % [int(ceil(v)), Alimana.vida_max(ind)], tam_n, UI.T_TINTA, w, HORIZONTAL_ALIGNMENT_RIGHT, 900)

## La escena del móvil: fondo plano estilo Game Boy (cielo claro, franjas de suelo, encinas pequeñas al fondo),
## plataformas ovaladas con borde de tinta y los dibujos normales de 32 × 32, a píxel gordo.
func _draw_movil(pl: Dictionary, mo: Dictionary) -> void:
	var u: float = pl["u"]
	var arriba: float = pl["arriba"]
	var abajo: float = pl["abajo"]
	var hz: float = pl["horizonte"]
	var noche := Datos.es_de_noche()
	draw_rect(Rect2(-40, arriba - 900, 1040, hz - arriba + 900), Color("3a4d6a") if noche else Color("dfe8cf"))
	draw_rect(Rect2(-40, hz, 1040, 720 - hz + 400), Color("5c8a60") if noche else Color("c9dca0"))
	var paso := (abajo - arriba) * 42.0 / 460.0
	var k := 0
	while hz + (20.0 / 460.0) * (abajo - arriba) + k * paso < 720.0 + 40.0:
		draw_rect(Rect2(-40, hz + (20.0 / 460.0) * (abajo - arriba) + k * paso, 1040, 6.0 * u), Color("527d57") if noche else Color("b9d08c"))
		k += 1
	var enc := Arte.textura("casillas/encina")
	if enc != null:
		var lado := UI.lado_entero(float(enc.get_width()), 32.0 * u)
		var tinte := Color(0.62, 0.7, 0.86) if noche else Color.WHITE
		for q in [[20.0, 8.0], [60.0, 14.0], [300.0, 6.0], [340.0, 16.0], [250.0, 12.0]]:
			var px: float = q[0] * MQ if q[0] < 186.0 else 960.0 - (372.0 - q[0]) * MQ
			draw_texture_rect(enc, Rect2(((Vector2(px, hz + q[1] * u - lado)) * UI.factor).round() / UI.factor, Vector2(lado, lado)), false, tinte)
	var plat := func(c: Vector2, rx: float) -> void:
		_elipse(c + Vector2(0, 3.0 * u), Vector2(rx + 3.0 * u, 21.0 * u), UI.T_TINTA)
		_elipse(c, Vector2(rx, 18.0 * u), Color("6f9a6c") if noche else Color("a7bf82"))
		_elipse(c + Vector2(0, 3.0 * u), Vector2(rx - 14.0 * u, 13.0 * u), Color("5f8a5e") if noche else Color("93ae6c"))
	var pr: Vector2 = pl["rival_pie"]
	var er: float = pl["rival_esc"]
	plat.call(pr - Vector2(0, 4.0 * u), 80.0 * u)
	if not rival.is_empty():
		var parpadea := golpe_a == "rival" and golpe_t > 0.0 and int(golpe_t * 16) % 2 == 0
		if _red_tapa():
			_pinta_red_encima(Arte.alimana_txt(rival["especie"]), (pl["rival_dibujo"] as Rect2).position, pr, er)
		elif (rival["vida"] > 0 or float(vista["rival"]) > 0.5) and not parpadea and mo["rival"]:
			UI.alimana(self, Arte.alimana_txt(rival["especie"]), (pl["rival_dibujo"] as Rect2).position + _salto("rival", er * 0.5) + mo["dx"], er, false, mo["tinte"])
			_pinta_brillo(pr - Vector2(0, 14) * er, 15.0 * er, mo["brillo"])
		if mo["ficha"]:
			_ficha_t(pl["ficha_rival"], rival, false, u)
	var pm: Vector2 = pl["mia_pie"]
	var em: float = pl["mia_esc"]
	plat.call(pm - Vector2(0, 6.0 * u), 90.0 * u)
	if not Partida.datos["equipo"].is_empty():
		var m := mia()
		var parp := golpe_a == "mia" and golpe_t > 0.0 and int(golpe_t * 16) % 2 == 0
		if (m["vida"] > 0 or float(vista["mia"]) > 0.5) and not parp:
			UI.alimana(self, Arte.alimana_txt(m["especie"]), (pl["mia_dibujo"] as Rect2).position + _salto("mia", em * 0.5), em, true)
		_ficha_t(pl["ficha_mia"], m, true, u)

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
	draw_set_transform(_base + donde.position, 0.0, Vector2(zoom, zoom))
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
	draw_set_transform(_base)

## Fila de bolitas (tema de siempre: borde de tinta de 3 px): llena = en pie, gris = debilitada. «pos» es la esquina
## de arriba a la izquierda de la fila o, con a_la_derecha, la de arriba a la derecha.
const BOLA_VIVA := Color("b4583a")
const BOLA_CAIDA := Color("c4c1b4")
func _pinta_bolitas(pos: Vector2, flags: Array, radio: float, a_la_derecha: bool = false) -> void:
	if flags.is_empty():
		return
	var paso := radio * 2.0 + maxf(4.0, radio * 0.6)
	var x0 := pos.x - (paso * flags.size() - (paso - radio * 2.0)) if a_la_derecha else pos.x
	for i in flags.size():
		var c := Vector2(x0 + radio + paso * i, pos.y + radio)
		draw_circle(c + Vector2(0, 2), radio + 3.0, UI.T_TINTA)  # sombra plana
		draw_circle(c, radio + 3.0, UI.T_TINTA)
		draw_circle(c, radio, BOLA_VIVA if bool(flags[i]) else BOLA_CAIDA)
		if bool(flags[i]):
			draw_circle(c - Vector2(radio, radio) * 0.3, radio * 0.28, Color(1, 1, 1, 0.75))

## Las dos filas durante el combate: la del rival debajo de su ficha y la mía encima de la mía.
func _pinta_filas(pl: Dictionary, con_rival: bool) -> void:
	var fr_: Rect2 = pl["ficha_rival"]
	var fm_: Rect2 = pl["ficha_mia"]
	var radio: float = 6.5 * float(pl.get("u", 1.6)) if pl.get("movil", false) else 11.0
	var sep := radio * 0.9 + 6.0
	if con_rival:
		_pinta_bolitas(Vector2(fr_.position.x + 6.0, fr_.end.y + sep), bolitas("rival"), radio)
	_pinta_bolitas(Vector2(fm_.end.x - 6.0, fm_.position.y - sep - radio * 2.0), bolitas("mia"), radio, true)

## La presentación: tarjeta crema con borde de tinta; a la izquierda quien reta (su dibujo del mapa, en grande) con su
## nombre y sus bolitas; a la derecha tú, con las tuyas.
func _pinta_presentacion(pl: Dictionary) -> void:
	var arriba: float = pl["arriba"]
	var abajo: float = float(pl.get("abajo", 536.0))
	draw_rect(Rect2(-40, arriba - 900, 1040, abajo - arriba + 900 + 400), Color("e9e4d0"))
	var alto := abajo - arriba
	var lado := clampf(alto * 0.36, 128.0, 320.0)
	var tam := 34 if lado > 200.0 else 26
	var radio := 18.0 if lado > 200.0 else 13.0
	var r := Rect2(40.0, arriba + maxf(70.0, (alto - lado) * 0.22), 880.0, lado + tam + radio * 2.0 + 110.0)
	UI.caja(self, r, UI.TARJETA, 18.0, 6.0, 3.0)
	var partes := [[_nombre_retador() if _nombre_retador() != "" else "Te retan", str(retador.get("sprite", "")), bolitas("rival"), r.position.x + r.size.x * 0.27],
		[str(Partida.datos.get("nombre", "")) if str(Partida.datos.get("nombre", "")) != "" else "Tú", "personas/jugador_abajo", bolitas("mia"), r.position.x + r.size.x * 0.73]]
	for p in partes:
		var cx: float = p[3]
		var y := r.position.y + 30.0
		var tex: Texture2D = Arte.textura(str(p[1])) if str(p[1]) != "" else null
		if tex != null:
			var esc := floorf(lado / float(maxi(tex.get_width(), tex.get_height())))
			var tw := tex.get_size() * maxf(esc, 1.0)
			draw_texture_rect(tex, Rect2(Vector2(cx - tw.x / 2.0, y + (lado - tw.y)), tw), false)
		y += lado + 14.0
		var nombre := str(p[0])
		var t := UI.cabe_t(nombre, tam, r.size.x * 0.42, 14, 900)
		UI.texto_t(self, Vector2(cx - r.size.x * 0.21, y), nombre, t, UI.T_TINTA, r.size.x * 0.42, HORIZONTAL_ALIGNMENT_CENTER, 900)
		y += tam + 22.0
		var fl: Array = p[2]
		var hueco_b := maxf(4.0, radio * 0.6)
		var ancho := (radio * 2.0 + hueco_b) * fl.size() - hueco_b
		_pinta_bolitas(Vector2(cx - ancho / 2.0, y), fl, radio)
	UI.texto_t(self, Vector2(r.position.x, r.position.y + 30.0 + lado * 0.45), "VS", tam + 10, UI.TEJA, r.size.x, HORIZONTAL_ALIGNMENT_CENTER, 900)

## Qué se ve en cada momento de la entrada. Sin entrada, todo a la vista.
func _momento() -> Dictionary:
	# Entrada única y corta: la jara se cierra sobre el mapa y se abre sobre el combate. Nada más.
	var m := {"fondo": true, "hojas": 0.0, "tinte": Color.WHITE, "dx": Vector2.ZERO, "rival": true, "ficha": true, "cartel": 0.0, "brillo": 0.0, "rotulo": ""}
	if intro == "" or intro_dur <= 0.0:
		return m
	var f := clampf(intro_t / intro_dur, 0.0, 1.0)
	if intro == "sala":
		m["cartel"] = clampf(f / 0.15, 0.0, 1.0) * clampf((1.0 - f) / 0.15, 0.0, 1.0)
		return m
	if f < 0.4:
		m["fondo"] = false
		m["hojas"] = f / 0.4
	else:
		m["hojas"] = clampf(1.0 - (f - 0.4) / 0.45, 0.0, 1.0)
	if intro == "jefe" and str(rival.get("especie", "")) == "berreon":
		m["rotulo"] = "¡Tolón!  ¡Tolón!"  # el manso del cencerro: lo único que cambia en su entrada
	return m

## La jara que se cierra sobre la pantalla: cubre 0 = nada, 1 = todo.
func _pinta_maleza(cubre: float, arriba: float) -> void:
	if cubre <= 0.0:
		return
	var verdes := [Color("25562f"), Color("2f6b3a"), Color("3f8048")]
	var c := 1.0 - (1.0 - cubre) * (1.0 - cubre)
	var filas := int((720.0 - arriba) / 104.0) + 2
	if c > 0.97:
		draw_rect(Rect2(-40, arriba - 40, 1040, 720 - arriba + 80), verdes[0])
	for lado in [-1, 1]:
		for col in [2, 1, 0]:
			for i in filas:
				var meneo := sin(intro_t * 22.0 + i * 1.7 + col) * 10.0
				var x: float = 480.0 + lado * (760.0 - 760.0 * c + col * 230.0 + (i % 2) * 60.0)
				var y: float = arriba - 30.0 + i * 104.0 + meneo
				_elipse(Vector2(x, y), Vector2(250, 92), verdes[(i + col) % 3])
				if (i + col * 2) % 3 == 0:  # flor de jara: blanca, con el centro amarillo
					var fl := Vector2(x - lado * 150.0, y - 20.0)
					draw_circle(fl, 22.0, Color("f4f1e4"))
					draw_circle(fl, 8.0, Color("e0a030"))

## Cartel de madera que cae desde arriba. baja: 0 = fuera, 1 = en su sitio.
func _pinta_cartel(donde: Rect2, baja: float, grande: String, chico: String, marca: String = "", zoom: float = 1.0) -> void:
	if baja <= 0.0:
		return
	var r := Rect2(Vector2.ZERO, donde.size / zoom)
	var caida := (1.0 - baja) * (1.0 - baja) * -(donde.size.y + 1200.0)
	draw_set_transform(_base + donde.position + Vector2(0, caida), 0.0, Vector2(zoom, zoom))
	for x in [r.position.x + 40.0, r.end.x - 46.0]:
		draw_rect(Rect2(x, r.position.y - 900.0, 6, 900), Color("4a2e12"))
	UI.panel(self, r, Color("b9824a"), Color("4a2e12"))
	draw_rect(Rect2(r.position + Vector2(10, r.size.y * 0.5), Vector2(r.size.x - 20, 3)), Color("a06f3c"))
	var tam := 40
	while tam > 22 and UI.ancho_texto(grande, tam) > r.size.x - 40.0:
		tam -= 2
	var y := r.position.y + (r.size.y - tam - (30.0 if chico != "" else 0.0)) / 2.0 - 8.0
	UI.texto(self, Vector2(r.position.x, y), grande, tam, Color("2a1a0a"), r.size.x, HORIZONTAL_ALIGNMENT_CENTER)
	if chico != "":
		UI.texto(self, Vector2(r.position.x, y + tam + 12.0), chico, 24, Color("4a2e12"), r.size.x, HORIZONTAL_ALIGNMENT_CENTER)
	if marca != "":
		var ancho := UI.ancho_texto(marca, 24) + 36.0
		var rm := Rect2(r.position.x + (r.size.x - ancho) / 2.0, r.end.y + 10.0, ancho, 44)
		UI.panel(self, rm, UI.OCRE, UI.TINTA, 4.0)
		UI.texto(self, rm.position + Vector2(0, 6), marca, 24, UI.TINTA, ancho, HORIZONTAL_ALIGNMENT_CENTER)
	draw_set_transform(_base)

func _pinta_brillo(c: Vector2, radio: float, fuerza: float) -> void:
	if fuerza <= 0.0:
		return
	for k in 6:
		var p := c + Vector2(cos(k * 1.05 + 0.4), sin(k * 1.05 + 0.4)) * radio * (0.75 + 0.25 * (k % 2))
		var q := 26.0 * fuerza * (1.0 if k % 2 == 0 else 0.65)
		draw_colored_polygon(PackedVector2Array([p + Vector2(0, -q), p + Vector2(q * 0.25, -q * 0.25), p + Vector2(q, 0), p + Vector2(q * 0.25, q * 0.25), p + Vector2(0, q), p + Vector2(-q * 0.25, q * 0.25), p + Vector2(-q, 0), p + Vector2(-q * 0.25, -q * 0.25)]), Color("fff3b0"))

func _draw() -> void:
	var pl := plan()
	var mo := _momento()
	var arriba: float = pl["arriba"]
	var hz: float = pl["horizonte"]
	_base = Vector2.ZERO
	draw_set_transform(_base)
	if presenta:
		_pinta_presentacion(pl)
		return
	if not mo["fondo"]:
		_pinta_maleza(mo["hojas"], arriba)  # la jara se cierra sobre el mapa; el combate aún no se ve
		return
	if pl.get("movil", false):
		_draw_movil(pl, mo)
		_pinta_red_vuelo(pl, pl["rival_pie"], pl["rival_esc"])
		_pinta_filas(pl, bool(mo["ficha"]))
		_pinta_entrada(pl, mo, arriba)
		return
	var noche := Datos.es_de_noche()
	var cielo := ["2a3d5a", "34496a", "3f567a"] if noche else ["c0d8e0", "d3e6e2", "e6efdc"]
	draw_rect(Rect2(-40, arriba - 900, 1040, hz - 180 - arriba + 900), Color(cielo[0]))  # el cielo llena lo que haya por arriba
	for k in 3:
		draw_rect(Rect2(-40, hz - 180 + k * 60, 1040, 60), Color(cielo[k]))
	_elipse(Vector2(250, hz + 10), Vector2(380, 60), Color("6f8f8c") if noche else Color("a8c0bc"))
	_elipse(Vector2(760, hz + 16), Vector2(340, 50), Color("5f807c") if noche else Color("98b4ae"))
	draw_rect(Rect2(-40, hz, 1040, 720 - hz + 1440), Color("5f8f5a") if noche else Color("dcecc8"))
	for k in int((720.0 - hz) / 40.0) + 30:
		draw_rect(Rect2(-40, hz + 20 + k * 40, 1040, 4), Color("557f52") if noche else Color("cfe3b8"))
	# Rival, arriba a la derecha
	var pr: Vector2 = pl["rival_pie"]
	var er: float = pl["rival_esc"]
	var kr := er / 7.0
	_elipse(pr, Vector2(190, 46) * minf(kr, 1.5), Color("5a9a52"))
	_elipse(pr - Vector2(0, 4), Vector2(170, 36) * minf(kr, 1.5), Color("7fb069"))
	if not rival.is_empty():
		var tr := Arte.alimana(rival["especie"])
		var parpadea := golpe_a == "rival" and golpe_t > 0.0 and int(golpe_t * 16) % 2 == 0
		if _red_tapa():
			_pinta_red_encima(tr, pr - Vector2(16, 30) * er, pr + Vector2(0, 2) * er, er)
		elif (rival["vida"] > 0 or float(vista["rival"]) > 0.5) and not parpadea and mo["rival"]:
			UI.alimana(self, tr, pr - Vector2(16, 30) * er + _salto("rival", er) + mo["dx"], er, false, mo["tinte"])
			_pinta_brillo(pr - Vector2(0, 14) * er, 15.0 * er, mo["brillo"])
		if mo["ficha"]:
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
	_pinta_red_vuelo(pl, pl["rival_pie"] + Vector2(0, 2) * pl["rival_esc"], pl["rival_esc"])
	_pinta_filas(pl, bool(mo["ficha"]))
	_pinta_entrada(pl, mo, arriba)

## Entrada: cartel, cencerro y la jara que se abre.
func _pinta_entrada(pl: Dictionary, mo: Dictionary, arriba: float) -> void:
	if intro != "":
		var fr_: Rect2 = pl["ficha_rival"]
		if intro == "sala":
			_pinta_cartel_sala(pl, mo["cartel"])
		_pinta_maleza(mo["hojas"], arriba)
		if mo["rotulo"] != "":
			UI.texto(self, Vector2(0, fr_.end.y + 30.0), mo["rotulo"], 52, UI.PAPEL if mo["hojas"] > 0.5 else UI.TINTA, 960, HORIZONTAL_ALIGNMENT_CENTER)

func _pinta_cartel_sala(_pl: Dictionary, _baja: float) -> void:
	pass

# ---------------------------------------------------------------- la red (15-12)

const RED_CUERDA := Color("5e3d20")
const RED_PANO := Color(0.79, 0.64, 0.42, 0.30)
const RED_PLOMO := Color("3b3a36")

## La red tapa a la alimaña (ya ha caído encima).
func _red_tapa() -> bool:
	return red_fase in ["dentro", "atrapada", "zafa"]

func _suave(t: float) -> float:
	t = clampf(t, 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)

## Puntos de la campana de red: u de -1 a 1 (de un lado al otro), v de 0 (el suelo) a 1 (el nudo de arriba).
func _campana(u: float, v: float, w: float, h: float) -> Vector2:
	var ancho := w * pow(maxf(0.0, 1.0 - pow(v, 2.2)), 0.55)
	var comba := (1.0 - u * u) * h * 0.035 * (1.0 - v)  # los hilos cuelgan un poco entre nudo y nudo
	return Vector2(u * ancho, -v * h + comba)

## La campana de red con su paño, la malla, el ribete con plomos y el nudo, en coordenadas con el suelo en (0, 0).
func _pinta_campana(w: float, h: float, grueso: float, alfa: float = 1.0, cerrada: float = 0.0) -> void:
	var cuerda := Color(RED_CUERDA, alfa)
	var pano := PackedVector2Array()
	for i in 21:
		pano.append(_campana(-1.0, 0.04 + 0.96 * i / 20.0, w, h))
	for i in range(1, 21):
		pano.append(_campana(1.0, 1.0 - 0.96 * i / 20.0, w, h))
	draw_colored_polygon(pano, Color(RED_PANO, RED_PANO.a * alfa))
	# Hilos de arriba abajo (convergen en el nudo) y de lado a lado.
	for j in 9:
		var u := -1.0 + j * 0.25
		var linea := PackedVector2Array()
		for i in 13:
			linea.append(_campana(u, 0.04 + 0.92 * i / 12.0, w, h))
		draw_polyline(linea, cuerda, grueso)
	for k in 5:
		var v := 0.18 + k * 0.17
		var linea := PackedVector2Array()
		for i in 17:
			linea.append(_campana(-1.0 + i / 8.0, v, w, h))
		draw_polyline(linea, cuerda, grueso)
	# Ribete del suelo, más gordo, con sus plomos.
	var ribete := PackedVector2Array()
	for i in 17:
		ribete.append(_campana(-1.0 + i / 8.0, 0.04, w, h))
	draw_polyline(ribete, cuerda, grueso * 1.8)
	for j in 7:
		var q := _campana(-1.0 + j / 3.0, 0.04, w, h)
		draw_circle(q + Vector2(0, grueso * 0.6), grueso * 1.5, Color(RED_PLOMO, alfa))
	# El nudo de arriba con las dos puntas de cuerda; al atrapar, la lazada se aprieta y sube.
	var cima := _campana(0.0, 1.0, w, h)
	draw_circle(cima, grueso * (2.0 + cerrada), cuerda)
	var sube := 1.0 + cerrada * 0.8
	draw_line(cima, cima + Vector2(-grueso * 3.0, -grueso * 4.0 * sube), cuerda, grueso * 1.4)
	draw_line(cima, cima + Vector2(grueso * 3.5, -grueso * 3.0 * sube), cuerda, grueso * 1.4)
	if cerrada > 0.0:
		var lazo := cima + Vector2(0, h * 0.12)
		draw_line(lazo + Vector2(-w * 0.32, 0), lazo + Vector2(w * 0.32, 0), cuerda, grueso * 2.2)

## Nubecilla de polvo (círculos que crecen y se apagan).
func _polvo(c: Vector2, r: float, t: float) -> void:
	if t <= 0.0 or t >= 1.0:
		return
	var col := Color(0.86, 0.80, 0.64, 0.8 * (1.0 - t))
	for k in 3:
		draw_circle(c + Vector2((k - 1) * r * 0.9 * (0.6 + t), -r * 0.3 * t - (k % 2) * r * 0.4), r * (0.45 + 0.6 * t), col)

## La alimaña debajo de la red: se mece, da saltitos, se cierra con brillo o sale de un brinco.
## tex/pos/esc: su dibujo como se pinta sin red; suelo: el punto del suelo bajo ella.
func _pinta_red_encima(tex: Texture2D, pos: Vector2, suelo: Vector2, esc: float) -> void:
	var lado := 32.0 * esc
	var w := lado * 0.54
	var h := lado * 0.95
	var grueso := maxf(2.0, lado * 0.022)
	var ang := 0.0
	var alto := 0.0
	var aplasta := 1.0
	if red_fase == "dentro" and red_t < 0.2:
		aplasta = 1.0 - 0.12 * sin(PI * red_t / 0.2)  # al caer encima se chafa un poco
	if tiembla_t > 0.0:
		var m := 1.0 - tiembla_t / T_TIEMBLA
		ang = sin(m * TAU) * 0.13 * (1.0 - m * 0.4) * red_lado
		alto = absf(sin(m * TAU)) * lado * 0.07
	var respira := 1.0 + 0.012 * sin(Time.get_ticks_msec() / 160.0)
	var cerrada := 0.0
	if red_fase == "atrapada":
		cerrada = _suave(red_t / 0.35)
		w *= 1.0 - 0.1 * cerrada
	# Pivota sobre el pie del lado al que se inclina, como un saco que se mece.
	var pivote := Vector2(w * 0.8 * signf(ang), 0.0) if ang != 0.0 else Vector2.ZERO
	var base := _base + suelo + pivote - Vector2(0, alto)
	var esc_v := Vector2(respira, aplasta * respira)
	if red_fase == "zafa":
		var t := clampf(red_t / red_dur, 0.0, 1.0)
		# La alimaña brinca fuera…
		var brinco := Vector2(0, -sin(PI * t) * lado * 0.28)
		UI.alimana(self, tex, pos + brinco, esc)
		# …y la red sale volando hacia arriba a un lado, girando y apagándose.
		var vuelo := Vector2(lado * 0.9 * t, -lado * 0.7 * t + lado * 0.9 * t * t)
		draw_set_transform(base + vuelo, t * 1.4, Vector2(1.0 - 0.3 * t, 1.0 - 0.3 * t))
		_pinta_campana(w, h, grueso, 1.0 - t)
		draw_set_transform(_base)
		_polvo(suelo + Vector2(-w, 0), lado * 0.09, t)
		_polvo(suelo + Vector2(w, 0), lado * 0.09, t)
		return
	var xf := Transform2D(ang, esc_v, 0.0, base) * Transform2D(0.0, -pivote)
	draw_set_transform_matrix(xf)
	UI.alimana(self, tex, pos - suelo, esc, false, Color(0.86, 0.84, 0.78) if cerrada > 0.0 else Color(0.93, 0.91, 0.86))
	draw_set_transform_matrix(xf)
	_pinta_campana(w, h, grueso, 1.0, cerrada)
	draw_set_transform(_base)
	if red_fase == "dentro" and red_t < 0.45:
		_polvo(suelo + Vector2(-w * 1.05, 0), lado * 0.1, red_t / 0.45)
		_polvo(suelo + Vector2(w * 1.05, 0), lado * 0.1, red_t / 0.45)
	if tiembla_t > 0.0:
		var m := 1.0 - tiembla_t / T_TIEMBLA
		_polvo(suelo + Vector2(w * red_lado, 0), lado * 0.07, m * 1.4)
		# Rayitas de movimiento al otro lado.
		if m < 0.7:
			var c := Color(RED_CUERDA, 0.7 * (1.0 - m / 0.7))
			for k in 3:
				var x := suelo.x - red_lado * (w + lado * (0.08 + 0.05 * k))
				var y := suelo.y - h * (0.35 + 0.18 * k)
				draw_line(Vector2(x, y), Vector2(x - red_lado * lado * 0.08, y), c, grueso)
	if cerrada > 0.0:
		_pinta_brillo(suelo - Vector2(0, h * 0.55), h * 0.7, (1.0 - cerrada * 0.5) * clampf(1.4 - red_t, 0.0, 1.0) * esc / 7.0 * 1.4)

## La red por el aire: sale de abajo a la izquierda (de quien la lanza) enrollada y dando vueltas, sube en arco,
## se abre sobre la alimaña con los plomos hacia fuera y cae. suelo: el punto del suelo bajo la alimaña.
func _pinta_red_vuelo(pl: Dictionary, suelo: Vector2, esc: float) -> void:
	if not red_fase in ["vuela", "abre", "cae"]:
		return
	var lado := 32.0 * esc
	var grueso := maxf(2.0, lado * 0.022)
	var t := clampf(red_t / red_dur, 0.0, 1.0)
	var cuerda := RED_CUERDA
	var arriba := suelo - Vector2(0, lado * 1.1)
	if red_fase == "vuela":
		var pm: Vector2 = pl["mia_pie"]
		var desde := Vector2(minf(pm.x - lado * 0.4, 40.0), pm.y - lado * 0.5)
		var punto := func(tt: float) -> Vector2:
			return desde.lerp(arriba, tt) - Vector2(0, sin(PI * tt) * desde.distance_to(arriba) * 0.14)
		# La cuerda que se queda atrás.
		var cola := PackedVector2Array()
		for k in 7:
			cola.append(punto.call(maxf(0.0, t - k * 0.035)))
		draw_polyline(cola, Color(cuerda, 0.55), grueso * 1.2)
		var p: Vector2 = punto.call(t)
		var r := lado * 0.13
		draw_set_transform(_base + p, t * TAU * 2.5, Vector2.ONE)
		draw_circle(Vector2.ZERO, r + grueso, cuerda)
		draw_circle(Vector2.ZERO, r, Color("c9a26b"))
		for k in 3:
			var d := (k - 1) * r * 0.55
			draw_line(Vector2(-r * 0.9, d), Vector2(r * 0.9, d), cuerda, grueso)
			draw_line(Vector2(d, -r * 0.9), Vector2(d, r * 0.9), cuerda, grueso)
		draw_circle(Vector2(r * 0.95, 0), grueso * 1.4, RED_PLOMO)
		draw_set_transform(_base)
		return
	# Se abre (un disco visto de lado que se ensancha y ondea) y cae, ya en forma de campana.
	var abre := _suave(t) if red_fase == "abre" else 1.0
	var w := lerpf(lado * 0.15, lado * 0.64, abre)
	var c := arriba.lerp(suelo - Vector2(0, lado * 0.35), t) if red_fase == "cae" else arriba + Vector2(0, lado * 0.08 * t)
	var h := lerpf(w * 0.4, lado * 0.98, t) if red_fase == "cae" else w * 0.4
	var onda := sin(t * TAU * 1.5) * 0.08 if red_fase == "abre" else 0.0
	draw_set_transform(_base + c + Vector2(0, h * 0.5), onda, Vector2.ONE)
	_pinta_campana(w, h, grueso)
	draw_set_transform(_base)
