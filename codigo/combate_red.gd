extends "res://codigo/combate.gd"
## Combate amistoso entre dos jugadores conectados. No da experiencia ni deja heridas: se juega con copias.
## Manda el anfitrión: recibe las dos elecciones, resuelve la ronda y envía lo ocurrido.

var mi_equipo: Array = []
var su_equipo: Array = []
var su_activo := 0
var esperando := false
## Solo el anfitrión: subidas y bajadas de la alimaña que cada lado tiene en el campo (Alimana.estado_nuevo).
## El invitado no las necesita: recibe los textos y las vidas ya resueltos.
var est := {"a": Alimana.estado_nuevo(), "b": Alimana.estado_nuevo()}

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	salvaje = false
	activo = _primera(mi_equipo)
	su_activo = _primera(su_equipo)
	rival = su_equipo[su_activo]
	_bucle.call_deferred()

func mia() -> Dictionary:
	return mi_equipo[activo]

func _primera(equipo: Array) -> int:
	for i in equipo.size():
		if equipo[i]["vida"] > 0:
			return i
	return -1

## En red se sabe el equipo entero de cada uno: una bolita por alimaña, llena si le queda vida.
func bolitas(lado: String) -> Array:
	var r: Array = []
	for ind in (mi_equipo if lado == "mia" else su_equipo):
		r.append(int(ind["vida"]) > 0)
	return r

func _mi_nombre() -> String:
	return str(Partida.datos.get("nombre", "Viajero"))

func _bucle() -> void:
	var P = principal
	# El cartel de la sala sale por encima mientras el combate arranca: no hace esperar a nadie.
	intro_dur = _dur_entrada("sala")
	if intro_dur > 0.0:
		intro = "sala"
		intro_t = 0.0
		intro_salta = false
	queue_redraw()
	retador = {"nombre": str(Red.nombre_rival), "sprite": "personas/jugador_abajo"}
	await _presentacion()
	Red.enviar_titulo()  # quien tiene la guía entera lo dice
	await P.decir("¡Combate amistoso contra %s!" % Red.rival_con_titulo())
	var fin := ""
	while fin == "":
		var e := await _mi_eleccion()
		var ronda: Dictionary
		esperando = true
		queue_redraw()
		if Red.soy_anfitrion:
			var m: Dictionary = await Red.esperar(["eleccion"])
			if m["tipo"] == "":
				break
			ronda = _resolver(e, m["datos"])
			Red.enviar("ronda", ronda)
		else:
			Red.enviar("eleccion", e)
			var m2: Dictionary = await Red.esperar(["ronda"])
			if m2["tipo"] == "":
				break
			ronda = m2["datos"]
		esperando = false
		for ev in ronda.get("ev", []):
			_aplicar(ev)
			queue_redraw()
			if str(ev.get("t", "")) != "":
				await P.decir(str(ev["t"]))
		fin = str(ronda.get("fin", ""))
	esperando = false
	if fin == "":
		await P.decir("Se ha cortado la conexión. El combate queda en nada.")
		_fin("huida")
		return
	var gano := (fin == "a") == Red.soy_anfitrion
	print("RED combate terminado: ", "gano" if gano else "pierdo")
	await P.decir("¡Has ganado el combate!" if gano else "%s gana el combate." % Red.nombre_rival)
	_fin("victoria" if gano else "derrota_amistosa")

func _mi_eleccion() -> Dictionary:
	var P = principal
	while true:
		queue_redraw()
		var op: int = await P.elegir("¿Qué hace %s?" % Alimana.nombre(mia()), ["Luchar", "Cambiar", "Rendirse"], false, 0, {"estilo": "acciones"})
		if op == 0:
			var atqs: Array = mia()["ataques"]
			var nombres: Array = []
			for id in atqs:
				var a: Dictionary = Datos.ataques[id]
				nombres.append("%s  ·  %s" % [a["nombre"], Datos.nombre_tipo(a["tipo"])])
			nombres.append("Atrás")
			var k: int = await P.elegir("Elige ataque.", nombres, true, 0, {"estilo": "ataques", "ids": atqs})
			if k >= 0 and k < atqs.size():
				return {"tipo": "ataque", "id": atqs[k]}
		elif op == 1:
			var nombres2: Array = []
			var indices: Array = []
			for i in mi_equipo.size():
				if i != activo and mi_equipo[i]["vida"] > 0:
					nombres2.append("%s  Nv %d" % [Alimana.nombre(mi_equipo[i]), mi_equipo[i]["nivel"]])
					indices.append(i)
			if indices.is_empty():
				await P.decir("No tienes otra alimaña en pie.")
				continue
			nombres2.append("Atrás")
			var c: int = await P.elegir("¿Quién sale?", nombres2, true)
			if c >= 0 and c < indices.size():
				return {"tipo": "cambio", "i": indices[c]}
		else:
			var seguro: int = await P.elegir("¿Te rindes?", ["No", "Sí"], true)
			if seguro == 1:
				return {"tipo": "rendirse"}
	return {"tipo": "rendirse"}

# ---------------------------------------------------------------- solo el anfitrión
# Lado "a" = anfitrión (mi_equipo), lado "b" = invitado (su_equipo).

func _foto(texto: String) -> Dictionary:
	var va: Array = []
	var vb: Array = []
	for ind in mi_equipo:
		va.append(ind["vida"])
	for ind in su_equipo:
		vb.append(ind["vida"])
	return {"t": texto, "ia": activo, "ib": su_activo, "va": va, "vb": vb}

func _resolver(ea: Dictionary, eb: Dictionary) -> Dictionary:
	var ev: Array = []
	var nombres := {"a": _mi_nombre(), "b": Red.rival_con_titulo()}
	var equipos := {"a": mi_equipo, "b": su_equipo}
	var elec := {"a": ea, "b": eb}
	if str(ea.get("tipo", "")) == "rendirse":
		ev.append(_foto("%s se rinde." % nombres["a"]))
		return {"ev": ev, "fin": "b"}
	if str(eb.get("tipo", "")) == "rendirse":
		ev.append(_foto("%s se rinde." % nombres["b"]))
		return {"ev": ev, "fin": "a"}
	for lado in ["a", "b"]:
		var e: Dictionary = elec[lado]
		if str(e.get("tipo", "")) == "cambio":
			var i := int(e.get("i", -1))
			var eq: Array = equipos[lado]
			if i >= 0 and i < eq.size() and eq[i]["vida"] > 0:
				if lado == "a":
					activo = i
				else:
					su_activo = i
				est[lado] = Alimana.estado_nuevo()
				ev.append(_foto("%s saca a %s." % [nombres[lado], Alimana.nombre(eq[i])]))
	var orden := ["a", "b"]
	var va := Alimana.valor(mi_equipo[activo], "velocidad")
	var vb := Alimana.valor(su_equipo[su_activo], "velocidad")
	if vb > va or (vb == va and Partida.rng.randf() < 0.5):
		orden = ["b", "a"]
	# Un ataque que «golpea antes» manda sobre la velocidad (si lo usan los dos, decide la velocidad).
	if str(ea.get("tipo", "")) == "ataque" and str(eb.get("tipo", "")) == "ataque":
		var ad := Alimana.adelanta(_ataque_valido(mi_equipo[activo], ea), _ataque_valido(su_equipo[su_activo], eb))
		if ad != 0:
			orden = ["a", "b"] if ad > 0 else ["b", "a"]
	var fin := ""
	for lado in orden:
		if fin != "":
			break
		var e2: Dictionary = elec[lado]
		if str(e2.get("tipo", "")) != "ataque":
			continue
		var otro := "b" if lado == "a" else "a"
		var atacante: Dictionary = mi_equipo[activo] if lado == "a" else su_equipo[su_activo]
		var defensor: Dictionary = su_equipo[su_activo] if lado == "a" else mi_equipo[activo]
		if atacante["vida"] <= 0:
			continue
		var id := _ataque_valido(atacante, e2)
		var na := "%s de %s" % [Alimana.nombre(atacante), nombres[lado]]
		var nd := "%s de %s" % [Alimana.nombre(defensor), nombres[otro]]
		if est[lado]["aturdida"]:
			est[lado]["aturdida"] = false
			ev.append(_foto("%s está aturdida y pierde el turno." % na))
			continue
		var g := Alimana.golpe(atacante, defensor, id, Partida.rng, est[lado], est[otro])
		var frase := "%s usa %s." % [na, Datos.ataques[id]["nombre"]]
		if g["fallo"]:
			ev.append(_foto(frase))
			ev.append(_foto("¡Falla!"))
			continue
		defensor["vida"] = max(0, defensor["vida"] - g["danio"])
		ev.append(_foto(frase))
		if g["danio"] > 0 and g["eficacia"] > 1.0:
			ev.append(_foto("¡Le hace mucho daño!"))
		elif g["danio"] > 0 and g["eficacia"] < 1.0:
			ev.append(_foto("Apenas le hace daño."))
		for t in Alimana.aplicar_efecto(id, g, atacante, est[lado], est[otro], Partida.rng, na, nd, defensor["vida"] > 0):
			ev.append(_foto(str(t)))
		if defensor["vida"] <= 0:
			est[otro] = Alimana.estado_nuevo()
			ev.append(_foto("%s de %s no puede seguir." % [Alimana.nombre(defensor), nombres[otro]]))
			var sig := _primera(equipos[otro])
			if sig < 0:
				fin = lado
			else:
				if otro == "a":
					activo = sig
				else:
					su_activo = sig
				ev.append(_foto("%s saca a %s." % [nombres[otro], Alimana.nombre(equipos[otro][sig])]))
	return {"ev": ev, "fin": fin}

## El ataque que de verdad se usa: el pedido si esa alimaña lo sabe (y este juego lo conoce); si no, el primero suyo.
func _ataque_valido(atacante: Dictionary, e: Dictionary) -> String:
	var id := str(e.get("id", ""))
	if not atacante["ataques"].has(id) or not Datos.ataques.has(id):
		id = atacante["ataques"][0]
	return id

## Pone en pantalla el estado que viene en un suceso (visto desde mi lado).
func _aplicar(ev: Dictionary) -> void:
	var antes := su_activo
	var mio := "a" if Red.soy_anfitrion else "b"
	var suyo := "b" if Red.soy_anfitrion else "a"
	var vm: Array = ev.get("v" + mio, [])
	var vs: Array = ev.get("v" + suyo, [])
	for i in min(vm.size(), mi_equipo.size()):
		mi_equipo[i]["vida"] = int(vm[i])
	for i in min(vs.size(), su_equipo.size()):
		su_equipo[i]["vida"] = int(vs[i])
	activo = clampi(int(ev.get("i" + mio, activo)), 0, mi_equipo.size() - 1)
	su_activo = clampi(int(ev.get("i" + suyo, su_activo)), 0, su_equipo.size() - 1)
	rival = su_equipo[su_activo]
	if su_activo != antes:
		vista["rival"] = -1.0  # sale otra alimaña: su barra empieza en su vida, sin arrastrar la anterior

func _draw() -> void:
	super._draw()
	if esperando:
		UI.panel(self, Rect2(20, 548, 920, 152))
		UI.texto(self, Vector2(48, 566), "Esperando a %s..." % Red.nombre_rival, 30)

func _pinta_cartel_sala(pl: Dictionary, baja: float) -> void:
	var y: float = (float(pl["rival_pie"].y) + float(pl["mia_pie"].y)) / 2.0 - 150.0 if pl["alto"] else 150.0
	var chico := ""  # solo «X contra Y»
	var z: float = pl["zoom"]
	_pinta_cartel(Rect2(480.0 - 340.0 * z, y, 680.0 * z, 130.0 * z), baja, "%s contra %s" % [_mi_nombre(), Red.nombre_rival], chico, "", z)
