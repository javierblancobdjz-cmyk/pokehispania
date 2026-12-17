extends RefCounted
## Laboratorio de combates del perfil de creador (Menú > Creador > Laboratorio de combates).
## Como todo el modo creador, solo existe con la marca del servidor (Nube.creador, en memoria): aquí no hay nombres,
## claves, gestos ni códigos, y sin la marca ninguna función hace nada. Tampoco funciona con una sala de amigos abierta.
##
## Un combate de laboratorio no cambia la partida: se juega sobre una COPIA de Partida.datos (con el equipo de prueba
## en vez del real) y al acabar se vuelve a poner la partida de verdad, que nadie ha tocado. No guarda en disco ni
## en internet. Solo con «De verdad: sí» (que hay que confirmar y se apaga al salir del laboratorio) el combate cuenta.
## Todo lo del laboratorio (equipo de prueba, rival, interruptores) vive en memoria: no va en la partida guardada.

const Alimana = preload("res://codigo/alimana.gd")
const TOPE := 6

static var equipo: Array = []    ## equipo de prueba (plantillas: cada combate sale de una copia fresca y curada)
static var rival: Array = []     ## rival de prueba: la primera sale primero y las demás van detrás
static var numeros := true       ## interruptor «Números del combate»
static var de_verdad := false    ## interruptor «De verdad»: el combate cuenta
static var en_combate := false   ## hay un combate lanzado desde el laboratorio
static var registro: Array = []  ## golpes y caídas del último combate del laboratorio
static var exp_total := 0        ## experiencia que han dado los rivales caídos en ese combate
static var ultimo_nivel := 10
static var ultimo_resultado := ""

static func activo() -> bool:
	return Nube.creador and not Red.activo

# ---------------------------------------------------------------- lo que llama combate.gd

## Antes del golpe: el trozo de los números que depende de cómo están las dos en ese momento (el «de X a Y», las
## subidas y bajadas y la puntería de verdad). Se pide antes de que el efecto del ataque cambie nada. «» si no toca.
static func antes_del_golpe(atacante: Dictionary, defensor: Dictionary, id: String, ea: Dictionary = {}, ed: Dictionary = {}) -> String:
	if not activo() or not en_combate or not numeros:
		return ""
	var prec := int(round(Alimana.precision_de(id, ea)))
	var cambios := ""
	if int(ea.get("ataque", 0)) != 0:
		cambios += " · ataque %s" % veces(Alimana.mult_etapa(int(ea["ataque"])))
	if int(ed.get("defensa", 0)) != 0:
		cambios += " · defensa %s" % veces(Alimana.mult_etapa(int(ed["defensa"])))
	if Alimana.solo_efecto(id):
		return "Solo efecto · precisión %d %%" % prec
	var r := rango(atacante, defensor, id, ea, ed)
	return "(de %d a %d)|Precisión %d %%%s" % [r[0], r[1], prec, cambios]

## Apunta un golpe del combate de laboratorio y devuelve el texto de los números («» si no toca enseñarlos).
## No calcula nada del combate: enseña lo que Alimana.golpe ya ha calculado (g) y lo que dicen las tablas.
## previo: lo que devolvió antes_del_golpe.
static func golpe(atacante: Dictionary, defensor: Dictionary, id: String, g: Dictionary, soy_yo: bool, previo: String = "") -> String:
	if not activo() or not en_combate:
		return ""
	var atq: Dictionary = Datos.ataques[id]
	var afin: bool = atq["tipo"] == Alimana.ficha(atacante)["tipo"]
	var prec := int(float(atq["precision"]))
	registro.append({"yo": soy_yo, "ataque": str(atq["nombre"]), "fallo": bool(g["fallo"]), "danio": int(g["danio"]), "eficacia": float(g["eficacia"]), "afin": afin, "precision": prec, "solo": Alimana.solo_efecto(id)})
	if not numeros:
		return ""
	var trozos := previo.split("|")
	if g["fallo"]:
		return "\nPrecisión de %s: %d %%" % [atq["nombre"], prec]
	if Alimana.solo_efecto(id):
		return "\n" + (previo if previo != "" else "Solo efecto · precisión %d %%" % prec)
	if trozos.size() < 2:
		var r := rango(atacante, defensor, id)
		trozos = PackedStringArray(["(de %d a %d)" % [r[0], r[1]], "Precisión %d %%" % prec])
	return "\nDaño %d %s · tipo %s%s\n%s" % [g["danio"], trozos[0], veces(g["eficacia"]), " · afín x1,3" if afin else "", trozos[1]]

## Apunta la experiencia que da un rival al caer.
static func cae(ind: Dictionary) -> void:
	if not activo() or not en_combate:
		return
	var n := Alimana.exp_que_da(ind)
	exp_total += n
	registro.append({"cae": Alimana.nombre(ind), "nivel": int(ind["nivel"]), "exp": n})

## Daño más bajo y más alto que puede hacer ese ataque si acierta (la misma cuenta que Alimana.golpe, con la suerte
## en sus dos extremos; ea y ed, las subidas y bajadas de cada una). Solo para enseñarlo: el combate no lo usa.
## Un ataque de solo efecto da [0, 0]. pruebas/laboratorio.gd comprueba que casan.
static func rango(atacante: Dictionary, defensor: Dictionary, id: String, ea: Dictionary = {}, ed: Dictionary = {}) -> Array:
	if Alimana.solo_efecto(id):
		return [0, 0]
	var atq: Dictionary = Datos.ataques[id]
	var efic := Datos.eficacia(atq["tipo"], Alimana.ficha(defensor)["tipo"])
	var afin := 1.3 if atq["tipo"] == Alimana.ficha(atacante)["tipo"] else 1.0
	var bruto: float = float(atq["potencia"]) * (Alimana.valor(atacante, "ataque") * Alimana.mult_etapa(int(ea.get("ataque", 0)))) / (float(Alimana.valor(defensor, "defensa")) * Alimana.mult_etapa(int(ed.get("defensa", 0))))
	var d: float = bruto * (atacante["nivel"] + 10) / 60.0 * efic * afin
	return [max(1, int(round(d * 0.85))), max(1, int(round(d * 1.0)))]

## 2.0 -> «x2», 0.5 -> «x0,5»
static func veces(f: float) -> String:
	if is_equal_approx(f, roundf(f)):
		return "x%d" % int(roundf(f))
	return ("x%s" % str(snappedf(f, 0.01))).replace(".", ",")

# ---------------------------------------------------------------- equipo de prueba y rival

static func _lista_de(cual: String) -> Array:
	return rival if cual == "rival" else equipo

## Añade una alimaña a «equipo» o a «rival». Devuelve si se ha añadido.
static func poner(cual: String, especie: String, nivel: int) -> bool:
	var lista := _lista_de(cual)
	if not activo() or not Datos.alimanas.has(especie) or lista.size() >= TOPE:
		return false
	lista.append(Alimana.crear(especie, clampi(nivel, 1, 100)))
	return true

static func quitar(cual: String, i: int) -> void:
	var lista := _lista_de(cual)
	if activo() and i >= 0 and i < lista.size():
		lista.remove_at(i)

static func vaciar(cual: String) -> void:
	if activo():
		_lista_de(cual).clear()

## El equipo de prueba pasa a ser una copia del equipo real (curada). El real no se toca.
static func copiar_equipo_real() -> void:
	if not activo():
		return
	equipo.clear()
	for ind in Partida.datos["equipo"]:
		var c: Dictionary = ind.duplicate(true)
		Alimana.curar(c)
		equipo.append(c)

## Cura al instante al equipo de verdad (el de prueba sale siempre curado).
static func curar() -> void:
	if not activo():
		return
	Partida.curar_equipo()

# ---------------------------------------------------------------- combates

## Todos los combates fijos de los mapas del juego, con su equipo real (el mismo que arma Mundo al hablar con ellos):
## [{o, id, nombre, mapa, nombre_mapa, jefe, equipo: [individuos], niveles: "10" o "8-9"}].
static func combates_fijos(P) -> Array:
	var r: Array = []
	if not activo():
		return r
	for m in load("res://codigo/creador.gd").mapas():
		for o in Datos.mapa(str(m["id"])).get("objetos", []):
			if str(o.get("guion", "")) != "combate" or not Datos.alimanas.has(str(o.get("especie", ""))):
				continue
			var inds: Array = [P.mundo.rival_de(o)] + P.mundo._reserva_de(o)
			var bajo := 100
			var alto := 1
			for ind in inds:
				bajo = min(bajo, int(ind["nivel"]))
				alto = max(alto, int(ind["nivel"]))
			r.append({"o": o, "id": str(o.get("id", "")), "nombre": str(o.get("nombre", o.get("id", "alguien"))), "mapa": str(m["id"]), "nombre_mapa": str(m["nombre"]),
				"jefe": str(o.get("entrada", "")) == "jefe", "equipo": inds, "niveles": str(bajo) if bajo == alto else "%d-%d" % [bajo, alto]})
	return r

## Lanza un combate desde el laboratorio. De laboratorio (no cambia la partida) o de verdad, según el interruptor.
## extra: lo mismo que Principal.combatir (reserva, frases, captura) más «aviso_red».
## Devuelve el resultado del combate, o «» si no se ha lanzado.
static func combatir(P, primero: Dictionary, salvaje: bool, extra: Dictionary = {}) -> String:
	if not activo() or en_combate or primero.is_empty():
		return ""
	if de_verdad and Partida.primera_en_pie() < 0:
		await P.decir("Tus alimañas no están para combatir. Cúralas antes.")
		return ""
	if not de_verdad and equipo.is_empty() and Partida.datos["equipo"].is_empty():
		await P.decir("No hay con quién combatir: pon alguna alimaña en el equipo de prueba.")
		return ""
	registro.clear()
	exp_total = 0
	var res := ""
	var fue_de_verdad := de_verdad
	if fue_de_verdad:
		# Cuenta como cualquier combate del juego. Si se pierde, se despierta en el mismo sitio.
		var aqui := "%s %d,%d %s" % [P.mundo.mapa_id, P.mundo.jx, P.mundo.jy, P.mundo.dir]
		en_combate = true
		res = await P.combatir(primero, salvaje, str(extra.get("aviso_red", "")), aqui, extra)
		en_combate = false
	else:
		# Si queda una subida a internet a medias, se la deja terminar: así nunca se sube la copia del laboratorio.
		if bool(Nube.get("_subiendo")):
			var aviso = P.mostrar("Terminando de guardar...")
			while bool(Nube.get("_subiendo")):
				await P.get_tree().process_frame
			P.cerrar(aviso)
		var real: Dictionary = Partida.datos
		var copia: Dictionary = real.duplicate(true)
		var mias: Array = (equipo if not equipo.is_empty() else real["equipo"]).duplicate(true)
		for ind in mias:
			Alimana.curar(ind)
		copia["equipo"] = mias
		var bloqueado: bool = P.mundo.bloqueado
		P.mundo.bloqueado = true
		Partida.datos = copia
		en_combate = true
		var c = load("res://codigo/combate.gd").new()
		c.principal = P
		c.rival = primero
		c.salvaje = salvaje
		c.aviso_red = str(extra.get("aviso_red", ""))
		c.reserva = (extra.get("reserva", []) as Array).duplicate()
		c.frases_entre = (extra.get("frases", []) as Array).duplicate()
		c.captura_fija = bool(extra.get("captura", false))
		P.abrir(c)
		res = await c.terminado
		c.set_process(false)  # hasta que se borre, que no mire un equipo que ya no es el suyo
		c.hide()
		en_combate = false
		Partida.datos = real  # la partida de verdad, tal como estaba
		P.cerrar(c)
		P.mundo.bloqueado = bloqueado
	ultimo_resultado = res
	await _resumen(P, res, fue_de_verdad)
	return res

## Combate contra el rival de prueba.
static func combatir_rival(P) -> String:
	if not activo():
		return ""
	if rival.is_empty():
		await P.decir("El rival de prueba está vacío: ponle alguna alimaña.")
		return ""
	var suyas: Array = rival.duplicate(true)
	for ind in suyas:
		Alimana.curar(ind)
	return await combatir(P, suyas[0], false, {"reserva": suyas.slice(1)})

## Combate fijo de un mapa (una entrada de combates_fijos), con su equipo, sus frases y sus reglas de red.
## De laboratorio no deja bandera ni da perras; de verdad, sí (como al vencerle en su mapa).
static func combatir_fijo(P, f: Dictionary) -> String:
	if not activo():
		return ""
	var o: Dictionary = f["o"]
	var captura: bool = str(o.get("captura", "")) == "si"
	var cuenta := de_verdad
	var res: String = await combatir(P, P.mundo.rival_de(o), false, {"reserva": P.mundo._reserva_de(o), "frases": P.mundo._trozos(o.get("texto_entre", "")), "captura": captura, "aviso_red": str(o.get("aviso_red", ""))})
	if cuenta and str(o.get("id", "")) != "" and res == ("captura" if captura else "victoria"):
		if captura and str(o.get("marca", "")) != "":
			Partida.poner_marca(str(o.get("especie", "")), str(o["marca"]))
		Partida.poner_bandera("vencido_" + str(o["id"]))
		if int(o.get("perras", 0)) > 0:
			Partida.sumar("perras", int(o["perras"]))
		Partida.guardar_solo()
	return res

## Hace aparecer una alimaña salvaje concreta, a un nivel concreto, donde se esté.
static func aparecer(P, especie: String, nivel: int) -> String:
	if not activo() or not Datos.alimanas.has(especie):
		return ""
	return await combatir(P, Alimana.crear(especie, clampi(nivel, 1, 100)), true)

# ---------------------------------------------------------------- números después del combate

## Líneas del último combate, golpe a golpe.
static func lineas_registro() -> Array:
	var r: Array = []
	for e in registro:
		if e.has("cae"):
			r.append("Cae %s (Nv %d): %d de experiencia" % [e["cae"], e["nivel"], e["exp"]])
		elif e["fallo"]:
			r.append("%s: %s falla · %d %%" % ["Tú" if e["yo"] else "Rival", e["ataque"], e["precision"]])
		elif e.get("solo", false):
			r.append("%s: %s · solo efecto · %d %%" % ["Tú" if e["yo"] else "Rival", e["ataque"], e["precision"]])
		else:
			r.append("%s: %s %d · %s%s · %d %%" % ["Tú" if e["yo"] else "Rival", e["ataque"], e["danio"], veces(e["eficacia"]), " · afín" if e["afin"] else "", e["precision"]])
	return r

static func _resumen(P, res: String, fue_de_verdad: bool) -> void:
	var que := "Combate de verdad: cuenta y queda guardado." if fue_de_verdad else "Combate de laboratorio: la partida sigue como estaba."
	await P.decir("Resultado: %s.\n%s" % [res, que])
	if not numeros:
		return
	var cuenta := {true: [0, 0, 0], false: [0, 0, 0]}  # golpes, fallos, daño
	for e in registro:
		if e.has("cae"):
			continue
		var c: Array = cuenta[e["yo"]]
		c[0] += 1
		c[1] += 1 if e["fallo"] else 0
		c[2] += int(e["danio"])
	var texto := "Tus golpes: %d (%d fallos), daño %d.\nSuyos: %d (%d fallos), daño %d.\nExperiencia %s: %d." % [cuenta[true][0], cuenta[true][1], cuenta[true][2], cuenta[false][0], cuenta[false][1], cuenta[false][2], "ganada" if fue_de_verdad else "que se ganaría", exp_total]
	var k: int = await P.elegir(texto, ["Seguir", "Golpe a golpe"], true)
	if k != 1:
		return
	var lineas := lineas_registro()
	var paginas: Array = []
	for i in range(0, lineas.size(), 3):
		paginas.append("\n".join(lineas.slice(i, i + 3)))
	if not paginas.is_empty():
		await P.decir(paginas)

# ---------------------------------------------------------------- menús

## Lista larga por páginas. Devuelve el índice elegido o -1.
static func _lista(P, titulo: String, nombres: Array, por_pagina: int = 7) -> int:
	var pag := 0
	var total := int(ceil(nombres.size() / float(por_pagina)))
	while true:
		var trozo: Array = nombres.slice(pag * por_pagina, pag * por_pagina + por_pagina)
		var ops: Array = trozo.duplicate()
		if total > 1:
			ops.append("Más (%d de %d)" % [pag + 1, total])
		ops.append("Atrás")
		var k: int = await P.elegir(titulo, ops, true)
		if k < 0 or k == ops.size() - 1:
			return -1
		if total > 1 and k == trozo.size():
			pag = (pag + 1) % total
			continue
		return pag * por_pagina + k
	return -1

## Cualquier alimaña de alimanas.csv (también las nuevas: la lista sale de la tabla). Devuelve su id o «».
static func _pedir_especie(P, titulo: String) -> String:
	var ids: Array = Datos.orden_alimanas
	var nombres: Array = []
	for id in ids:
		nombres.append("%s · %s" % [Datos.alimanas[id]["nombre"], Datos.nombre_tipo(Datos.alimanas[id]["tipo"])])
	var k: int = await _lista(P, titulo, nombres)
	return str(ids[k]) if k >= 0 and k < ids.size() else ""

## Nivel de 1 a 100, con botones (vale igual con teclado que en el panel del móvil). Devuelve -1 si se deja.
static func _pedir_nivel(P, especie: String, inicial: int) -> int:
	var nivel := clampi(inicial, 1, 100)
	var pasos := [0, 1, 5, 10, -1, -5, -10]
	var sel := 0
	while true:
		var ind := Alimana.crear(especie, nivel)
		var texto := "%s, nivel %d\nVida %d · ataque %d · defensa %d · velocidad %d" % [Alimana.nombre(ind), nivel, Alimana.vida_max(ind), Alimana.valor(ind, "ataque"), Alimana.valor(ind, "defensa"), Alimana.valor(ind, "velocidad")]
		var k: int = await P.elegir(texto, ["Vale", "+1", "+5", "+10", "-1", "-5", "-10", "Atrás"], true, sel)
		if k < 0 or k == 7:
			return -1
		if k == 0:
			ultimo_nivel = nivel
			return nivel
		sel = k
		nivel = clampi(nivel + int(pasos[k]), 1, 100)
	return -1

## Elegir alimaña y nivel. Devuelve [especie, nivel] o [].
static func _pedir_alimana(P, titulo: String) -> Array:
	var especie: String = await _pedir_especie(P, titulo)
	if especie == "":
		return []
	var nivel: int = await _pedir_nivel(P, especie, ultimo_nivel)
	return [especie, nivel] if nivel > 0 else []

static func _menu_lista(P, cual: String) -> void:
	var lista := _lista_de(cual)
	var sel := 0
	while activo():
		var ops: Array = []
		for ind in lista:
			ops.append("%s Nv %d" % [Alimana.nombre(ind), ind["nivel"]])
		var n := lista.size()
		if n < TOPE:
			ops.append("Añadir alimaña")
		if cual == "equipo":
			ops.append("Copiar mi equipo")
		if n > 0:
			ops.append("Vaciar")
		ops.append("Atrás")
		var titulo := "Rival de prueba: %d de %d." % [n, TOPE]
		if cual == "equipo":
			titulo = "Equipo de prueba: %d de %d.%s" % [n, TOPE, "\nVacío: se combate con una copia de tu equipo." if n == 0 else ""]
		var k: int = await P.elegir(titulo, ops, true, sel)
		if k < 0 or k == ops.size() - 1:
			return
		sel = k
		if k < n:
			var ind: Dictionary = lista[k]
			var que: int = await P.elegir("%s, nivel %d" % [Alimana.nombre(ind), ind["nivel"]], ["Cambiar nivel", "Quitar", "Atrás"], true)
			if que == 0:
				var nivel: int = await _pedir_nivel(P, str(ind["especie"]), int(ind["nivel"]))
				if nivel > 0:
					lista[k] = Alimana.crear(str(ind["especie"]), nivel)
			elif que == 1:
				quitar(cual, k)
				sel = 0
		elif ops[k] == "Añadir alimaña":
			var a: Array = await _pedir_alimana(P, "¿Qué alimaña?")
			if not a.is_empty():
				poner(cual, a[0], a[1])
		elif ops[k] == "Copiar mi equipo":
			copiar_equipo_real()
		elif ops[k] == "Vaciar":
			vaciar(cual)
			sel = 0

## Combates fijos: primero el mapa y luego la persona (así los rótulos caben en los botones del móvil).
static func _menu_fijos(P) -> void:
	var fijos: Array = combates_fijos(P)
	if fijos.is_empty():
		await P.decir("No hay combates fijos en los mapas.")
		return
	var mapas: Array = []
	var por_mapa := {}
	for f in fijos:
		if not por_mapa.has(f["mapa"]):
			por_mapa[f["mapa"]] = []
			mapas.append(f["mapa"])
		por_mapa[f["mapa"]].append(f)
	var rotulos: Array = []
	for m in mapas:
		rotulos.append("%s (%d)" % [por_mapa[m][0]["nombre_mapa"], por_mapa[m].size()])
	while activo():
		var km: int = await _lista(P, "Combates fijos del juego: %d en %d mapas.\n¿De qué mapa?" % [fijos.size(), mapas.size()], rotulos)
		if km < 0 or km >= mapas.size():
			return
		var suyos: Array = por_mapa[mapas[km]]
		var nombres: Array = []
		for f in suyos:
			nombres.append("%s · Nv %s" % [f["nombre"], f["niveles"]])
		var k: int = await _lista(P, "Combates fijos de %s: %d." % [suyos[0]["nombre_mapa"], suyos.size()], nombres, 5)
		if k < 0 or k >= suyos.size():
			continue
		var f: Dictionary = suyos[k]
		var suyas: Array = []
		for ind in f["equipo"]:
			suyas.append("%s Nv %d" % [Alimana.nombre(ind), ind["nivel"]])
		var si: int = await P.elegir("%s (%s%s).\n%s." % [f["nombre"], f["nombre_mapa"], ", jefe" if f["jefe"] else "", ", ".join(suyas)], ["Combatir", "Atrás"], true)
		if si == 0:
			await combatir_fijo(P, f)
			return

## Menú del laboratorio (lo abre el menú del creador).
static func menu(P) -> void:
	if not activo():
		return
	var sel := 0
	while activo():
		var op: int = await P.elegir("Laboratorio de combates.\n%s" % ("DE VERDAD: los combates cuentan." if de_verdad else "Los combates no cambian la partida."), [
			"Equipo de prueba (%d)" % equipo.size(),
			"Rival de prueba (%d)" % rival.size(),
			"Contra el rival",
			"Combate fijo",
			"Salvaje aquí",
			"Curar al equipo",
			"Números: %s" % ("sí" if numeros else "no"),
			"De verdad: %s" % ("sí" if de_verdad else "no"),
			"Minijuegos",
			"Atrás",
		], true, sel)
		if op < 0 or op == 9:
			break
		sel = op
		if op == 8:
			match await P.elegir("¿Qué minijuegos?", ["Los cuatro del camino", "La feria de Saturio", "Atrás"], true):
				0: await load("res://codigo/minijuegos.gd").menu_prueba(P)  # los cuatro minijuegos, de prueba (15-12)
				1: await load("res://codigo/feria.gd").visitar(P, P.mundo.mapa_id, true)  # los seis; solo cuenta el de la ciudad donde se esté
			continue
		match op:
			0:
				await _menu_lista(P, "equipo")
			1:
				await _menu_lista(P, "rival")
			2:
				await combatir_rival(P)
			3:
				await _menu_fijos(P)
			4:
				var a: Array = await _pedir_alimana(P, "¿Qué alimaña salvaje aparece aquí?")
				if not a.is_empty():
					await aparecer(P, a[0], a[1])
			5:
				curar()
				await P.decir("Tu equipo está curado.")
			6:
				numeros = not numeros
			7:
				if de_verdad:
					de_verdad = false
				else:
					var si: int = await P.elegir("De verdad: el combate cuenta (experiencia, capturas, Cuaderno, banderas) y se guarda.\nSe juega con tu equipo real.", ["No", "Sí, de verdad"], true)
					de_verdad = si == 1
	de_verdad = false  # al salir del laboratorio se apaga: hay que elegirlo expresamente cada vez
