extends Node
## Revanchas (autoload «Revanchas»). Un entrenador ya vencido, cuando se han andado unos cuantos pasos, vuelve a
## retar: lleva un bocadillo pequeño sobre la cabeza y pregunta «¿La revancha?». Se puede decir que no; no tapa el
## paso ni se acerca. Su equipo viene unos niveles más alto y crecido de etapa si su ficha lo dice. Ganar da perras.
## Disparador: pasos andados, con el reloj del juego (autoload «Tiempo»: Tiempo.apuntar y Tiempo.pasados). Lo que se apunta va en las banderas de la partida con
## nombres propios («rev_<id>»: pasos que se llevaban al vencerle; «revn_<id>»: revanchas ganadas): no se toca
## ninguna bandera de misión ni «vencido_<id>». Números y frases: datos/revanchas.json.
## No dan revancha: los rivales de una misión de vencer, los jefes («entrada: jefe»), los combates de captura y lo
## que no es una persona (tipo distinto de «npc»).
## Mundo solo la llama en tres sitios: al_pisar(), al_hablar() y pintar().

const T := 48

var cfg := {}
var _ofrecidas := {}   ## ids que ya han preguntado al verte en esta visita al mapa (no insisten)
var _mapa := ""
var _llama = null      ## entrenador que está preguntando ahora (su bocadillo se ve aunque haya un texto abierto)
var _de_mision := {}   ## ids que son rival de una misión

func _ready() -> void:
	var d = Datos.leer_json("revanchas.json")
	cfg = d if d is Dictionary else {}
	for m in Datos.misiones:
		if str(m.get("rival", "")) != "":
			_de_mision[str(m["rival"])] = true

func pasos_de_espera() -> int:
	return int(cfg.get("pasos", 300))

## ¿Puede este del mapa dar revancha alguna vez?
func candidata(o: Dictionary) -> bool:
	var id := str(o.get("id", ""))
	if id == "" or str(o.get("guion", "")) != "combate" or str(o.get("tipo", "")) != "npc":
		return false
	if str(o.get("entrada", "")) == "jefe" or str(o.get("captura", "")) == "si":
		return false
	if str(o.get("si_no_bandera", "")) == "vencido_" + id:
		return false  # al perder se va del mapa: no queda nadie a quien pedirle la revancha
	return not _de_mision.has(id) and not (cfg.get("excluidos", []) as Array).has(id)

## ¿Tiene la revancha lista ahora mismo?
func lista(M, o: Dictionary) -> bool:
	if not candidata(o) or not M.objeto_visible(o):
		return false
	var id := str(o["id"])
	var b: Dictionary = Partida.datos["banderas"]
	if not Partida.bandera("vencido_" + id) or not b.has("rev_" + id):
		return false
	return Tiempo.pasados("rev_" + id) >= pasos_de_espera()

## Apunta desde cuándo corre la espera de los vencidos de este mapa que aún no la tenían apuntada.
func apuntar(M) -> void:
	var b: Dictionary = Partida.datos["banderas"]
	for o in M.mapa.get("objetos", []):
		if candidata(o) and Partida.bandera("vencido_" + str(o["id"])) and not b.has("rev_" + str(o["id"])):
			Tiempo.apuntar("rev_" + str(o["id"]))

## Niveles que sube cada alimaña del equipo en esta revancha.
func _subida(id: String) -> int:
	var ganadas := int(Partida.datos["banderas"].get("revn_" + id, 0))
	var n := Partida.rng.randi_range(int(cfg.get("sube_min", 3)), int(cfg.get("sube_max", 5))) + ganadas * int(cfg.get("sube_por_ganada", 2))
	return mini(n, maxi(int(cfg.get("sube_tope", 15)), int(cfg.get("sube_max", 5))))

## Una alimaña del equipo, más crecida: sube niveles y cambia de etapa si su ficha lo dice (evoluciona_a y
## nivel_evolucion de alimanas.csv, tal como estén). Conserva el mote y los ataques puestos a mano en el mapa.
func crecida(ind: Dictionary, sube: int, ataques_fijos: bool) -> Dictionary:
	var nivel := mini(100, int(ind["nivel"]) + sube)
	var especie := str(ind["especie"])
	for vuelta in 6:
		var f: Dictionary = Datos.alimanas[especie]
		var destino := str(f.get("evoluciona_a", ""))
		if destino == "" or not Datos.alimanas.has(destino) or int(f.get("nivel_evolucion", 0)) <= 0 or nivel < int(f["nivel_evolucion"]):
			break
		especie = destino
	var r: Dictionary = Partida.Alimana.crear(especie, nivel)
	r["mote"] = str(ind.get("mote", ""))
	if ataques_fijos:
		r["ataques"] = (ind["ataques"] as Array).duplicate()
	if ind.has("entrada"):
		r["entrada"] = ind["entrada"]
	return r

## El equipo de la revancha: el mismo que arma Mundo para el combate de siempre, crecido.
func equipo_de(M, o: Dictionary) -> Array:
	var base: Array = [M.rival_de(o)] + M._reserva_de(o)
	var fijos := false
	for a in str(o.get("ataques", "")).split("|"):
		if Datos.ataques.has(a.strip_edges()):
			fijos = true
	var r: Array = []
	for ind in base:
		r.append(crecida(ind, _subida(str(o.get("id", ""))), fijos))
	return r

## Perras que da ganar la revancha.
func premio(o: Dictionary) -> int:
	return maxi(int(cfg.get("perras_min", 20)), int(roundf(int(o.get("perras", 0)) * float(cfg.get("parte_perras", 0.5)))))

func _nombre(o: Dictionary) -> String:
	var n := str(o.get("nombre", "")).strip_edges()
	return n.substr(0, 1).to_upper() + n.substr(1) if n != "" else "Entrenador"

## Pregunta y, si se acepta, combate. Rechazar no cuesta nada y la revancha sigue ahí.
func ofrecer(M, o: Dictionary) -> String:
	var P = M.principal
	var id := str(o["id"])
	var antes: bool = M.bloqueado
	M.bloqueado = true
	_llama = o
	M.queue_redraw()
	print("REVANCHA ofrece ", id)
	Sonido.efecto("revancha")
	var k: int = await P.elegir("%s: %s" % [_nombre(o), str(cfg.get("pregunta", "¿La revancha?"))], ["Sí", "Ahora no"], true, 0)
	_llama = null
	var res := "rechazada"
	if k != 0:
		print("REVANCHA rechazada ", id)
		await P.decir("%s: %s" % [_nombre(o), str(cfg.get("texto_no", "Cuando quieras."))])
	elif Partida.primera_en_pie() < 0:
		await P.decir("Tus alimañas no están para combatir.")
	else:
		var equipo := equipo_de(M, o)
		var niveles: Array = []
		for ind in equipo:
			niveles.append("%s:%d" % [ind["especie"], ind["nivel"]])
		print("REVANCHA combate ", id, " ", " ".join(niveles))
		res = await P.combatir(equipo[0], false, "", str(o.get("al_perder", M.al_perder_del_mapa())), {"reserva": equipo.slice(1), "frases": M._trozos(o.get("texto_entre", "")), "retador": {"nombre": str(o.get("nombre", "")), "sprite": str(o.get("sprite", ""))}})
		if res == "victoria":
			var b: Dictionary = Partida.datos["banderas"]
			Tiempo.apuntar("rev_" + id)
			b["revn_" + id] = int(b.get("revn_" + id, 0)) + 1
			var n := premio(o)
			Partida.sumar("perras", n)
			print("REVANCHA ganada ", id, " perras ", n)
			Sonido.efecto("perras")
			await P.decir(["%s: %s" % [_nombre(o), str(cfg.get("texto_gana", "Te lo has ganado."))], "Recibes %d perras." % n])
			Partida.guardar_solo()
	M.bloqueado = antes
	M.queue_redraw()
	return res

## Mundo lo llama al hablar con alguien: si tiene la revancha lista, la ofrece. Devuelve si era el caso.
func al_hablar(M, o: Dictionary) -> bool:
	apuntar(M)
	if not lista(M, o):
		return false
	_ofrecidas[str(o["id"])] = true
	await ofrecer(M, o)
	return true

## El primero con «vista» y la revancha lista que tiene al jugador delante y aún no ha preguntado en esta visita.
func quien_llama(M) -> Variant:
	for o in M.mapa.get("objetos", []):
		var n := int(o.get("vista", 0))
		if n <= 0 or _ofrecidas.has(str(o.get("id", ""))) or not lista(M, o):
			continue
		var v: Vector2i = M.VEC.get(str(o.get("mira", "abajo")), Vector2i(0, 1))
		for k in range(1, n + 1):
			var c := Vector2i(int(o["x"]), int(o["y"])) + v * k
			if c == Vector2i(M.jx, M.jy):
				return o
			if not M.transitable(c.x, c.y):
				break
	return null

## Mundo lo llama al llegar a una casilla: el vencido que te ve pregunta una vez, sin moverse de su sitio.
## Con el interruptor del creador «los entrenadores me llaman: no», no llaman (hablándoles sí hay revancha).
func al_pisar(M) -> bool:
	if _mapa != str(M.mapa_id):
		_mapa = str(M.mapa_id)
		_ofrecidas.clear()
	apuntar(M)
	if Partida.primera_en_pie() < 0 or (Nube.creador and bool(Partida.datos.get("sin_retos", true))):
		return false
	# Desde el 15-12 (MENOS-COMBATES, decisión de Javier): ya no preguntan al verte. Se ve su bocadillo y la revancha
	# se ofrece solo al hablarles (al_hablar). quien_llama() se queda para saber quién te tendría a la vista.
	return false

## ¿Es alguien que pelea solo si le hablas y aún no ha peleado? («reta: hablando» en el mapa: los que antes retaban
## al verte y desde el 15-12 no; llevan un bocadillo pequeño de combate para que se sepa que pelean.)
func reta_hablando(M, o: Dictionary) -> bool:
	return str(o.get("reta", "")) == "hablando" and str(o.get("guion", "")) == "combate" and M.objeto_visible(o) and not Partida.bandera("vencido_" + str(o.get("id", "")))

## Mundo lo llama al pintar (ya sin el acercamiento del mapa): el bocadillo sobre cada vencido con la revancha lista.
func pintar(M, cam: Vector2) -> void:
	var tex_rev: Texture2D = Arte.textura("iconos/revancha")
	var tex_reto: Texture2D = Arte.textura("iconos/combate")
	if tex_rev == null:
		return
	var tapado: bool = M.bloqueado or M.principal == null or not M.principal.pila.is_empty()
	var z: float = M.scale.x
	var vista: Vector2 = M.pantalla * z
	var px := T * z / 16.0
	if Partida.bandera("prismaticos_buenos") and not tapado:
		_pinta_miradas(M, cam, z)
	for o in M.mapa.get("objetos", []):
		if (tapado and not is_same(o, _llama)) or Misiones.marca(o) != "":
			continue
		var tex: Texture2D = tex_rev
		if not lista(M, o):
			if not reta_hablando(M, o) or tex_reto == null:
				continue
			tex = tex_reto
		var arriba := (Vector2(int(o["x"]), int(o["y"])) * T - cam) * z
		if arriba.x < 0.0 or arriba.y < 0.0 or arriba.x + T * z > vista.x or arriba.y + T * z > vista.y:
			continue
		var vaiven := roundf(sin(Time.get_ticks_msec() / 320.0)) * px
		M._pintar_icono(tex, Vector2(arriba.x + T * z / 2.0, arriba.y - 4.0 * px + vaiven), tex.get_width() * px)

## Con los prismáticos buenos (premio del 25 % de la guía, codigo/estudio.gd) se ve hasta dónde mira cada entrenador
## que reta al verte: una banda clara sobre las casillas que vigila. Mismas cuentas que mundo.quien_me_ve().
func _pinta_miradas(M, cam: Vector2, z: float) -> void:
	for o in M.mapa.get("objetos", []):
		var n := int(o.get("vista", 0))
		if n <= 0 or not M.objeto_visible(o) or str(o.get("guion", "")) != "combate" or Partida.bandera("vencido_" + str(o.get("id", ""))):
			continue
		var v: Vector2i = M.VEC.get(Vida.mira_de(M, o), Vector2i(0, 1))
		for k in range(1, n + 1):
			var ca := Vector2i(int(o["x"]), int(o["y"])) + v * k
			if not M.transitable(ca.x, ca.y):
				break
			M.draw_rect(Rect2((Vector2(ca) * T - cam) * z + Vector2(3, 3) * z / 3.0, Vector2(T, T) * z - Vector2(6, 6) * z / 3.0), Color(0.77, 0.34, 0.23, 0.26))
