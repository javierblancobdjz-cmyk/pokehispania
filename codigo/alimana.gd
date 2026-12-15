extends RefCounted
## Reglas de una alimaña concreta (un individuo): vida, niveles, etapas, daño y captura.
## Un individuo es un diccionario: {especie, mote, nivel, exp, vida, ataques, sabe_hasta}.

const MULT_RAREZA := {"comun": 1.0, "rara": 1.4, "muy_rara": 2.0, "extinta": 3.0}
const TASA_CAPTURA := {"comun": 0.55, "rara": 0.38, "muy_rara": 0.18, "extinta": 0.0}
const MAX_ATAQUES := 4

static func crear(especie: String, nivel: int) -> Dictionary:
	# sabe_hasta: nivel hasta el que ya ha repasado su lista de ataques (ver ganar_exp).
	var ind := {"especie": especie, "mote": "", "nivel": nivel, "exp": 0, "vida": 0, "ataques": ataques_a_nivel(especie, nivel), "sabe_hasta": nivel}
	ind["vida"] = vida_max(ind)
	return ind

static func ficha(ind: Dictionary) -> Dictionary:
	return Datos.alimanas[ind["especie"]]

static func nombre(ind: Dictionary) -> String:
	return ind["mote"] if str(ind.get("mote", "")) != "" else ficha(ind)["nombre"]

static func _escala(nivel: int) -> float:
	return 0.5 + nivel / 20.0

static func vida_max(ind: Dictionary) -> int:
	return int(ficha(ind)["vida"] * _escala(ind["nivel"])) + 10

static func valor(ind: Dictionary, cual: String) -> int:
	return int(ficha(ind)[cual] * _escala(ind["nivel"])) + 3

static func exp_para_subir(nivel: int) -> int:
	return 10 + nivel * nivel * 3

static func exp_que_da(ind: Dictionary) -> int:
	return int((20 + 6 * ind["nivel"]) * MULT_RAREZA.get(ficha(ind)["rareza"], 1.0))

static func ataques_a_nivel(especie: String, nivel: int) -> Array:
	var lista: Array = []
	for a in Datos.alimanas[especie]["aprende"]:
		if a["nivel"] <= nivel and not lista.has(a["id"]):
			lista.append(a["id"])
	while lista.size() > MAX_ATAQUES:
		lista.pop_front()
	return lista

## Suma experiencia y devuelve lo que ha pasado: [{tipo: "nivel"|"ataque"|"ataque_lleno"|"etapa", ...}]
## elegir = false (como siempre): con cuatro ataques, el nuevo echa al más antiguo.
## elegir = true (el combate del jugador): con cuatro ataques NO aprende; devuelve {tipo: "ataque_lleno", ataque, ind}
## y quien llama pregunta cuál olvidar (aprender()).
## «sabe_hasta» es el nivel hasta el que ya ha repasado la lista de su especie. Las partidas de antes de la tabla
## nueva lo traen a 0: al subir de nivel repasan también los ataques de niveles que ya habían pasado.
static func ganar_exp(ind: Dictionary, cantidad: int, elegir: bool = false) -> Array:
	var eventos: Array = []
	if bool(ind.get("criada", false)):
		cantidad = int(ceil(cantidad * 1.5))  # la que llega por un cambio ya viene criada: aprende la mitad más deprisa (codigo/cambios.gd)
	ind["exp"] += cantidad
	while ind["nivel"] < 100 and ind["exp"] >= exp_para_subir(ind["nivel"]):
		ind["exp"] -= exp_para_subir(ind["nivel"])
		var antes := vida_max(ind)
		var desde := int(ind.get("sabe_hasta", ind["nivel"]))
		ind["nivel"] += 1
		ind["vida"] += vida_max(ind) - antes
		eventos.append({"tipo": "nivel", "nivel": ind["nivel"], "nombre": nombre(ind)})
		for a in ficha(ind)["aprende"]:
			if a["nivel"] > desde and a["nivel"] <= ind["nivel"] and not ind["ataques"].has(a["id"]):
				if ind["ataques"].size() >= MAX_ATAQUES and elegir:
					eventos.append({"tipo": "ataque_lleno", "ataque": a["id"], "nombre": nombre(ind), "ind": ind})
					continue
				ind["ataques"].append(a["id"])
				if ind["ataques"].size() > MAX_ATAQUES:
					ind["ataques"].pop_front()
				eventos.append({"tipo": "ataque", "ataque": a["id"], "nombre": nombre(ind)})
		ind["sabe_hasta"] = ind["nivel"]
		var f := ficha(ind)
		var destino := str(f.get("evoluciona_a", ""))
		if destino != "" and Datos.alimanas.has(destino) and int(f.get("nivel_evolucion", 0)) > 0 and ind["nivel"] >= int(f["nivel_evolucion"]):
			var nombre_antes := nombre(ind)
			var max_antes := vida_max(ind)
			ind["especie"] = destino
			ind["vida"] += vida_max(ind) - max_antes
			eventos.append({"tipo": "etapa", "de": nombre_antes, "a": Datos.alimanas[destino]["nombre"], "especie": destino})
	return eventos

## Aprende un ataque en el sitio de otro (olvida = el que deja; "" = hay hueco).
static func aprender(ind: Dictionary, nuevo: String, olvida: String = "") -> void:
	if ind["ataques"].has(nuevo) or not Datos.ataques.has(nuevo):
		return
	var k: int = ind["ataques"].find(olvida)
	if k >= 0:
		ind["ataques"][k] = nuevo
	elif ind["ataques"].size() < MAX_ATAQUES:
		ind["ataques"].append(nuevo)

# ---------------------------------------------------------------- efectos de los ataques
# Todo sale de datos/ataques.csv (columna «efecto») y de datos/config.json («efectos»): un ataque o una alimaña
# nuevos no piden tocar este código. Un efecto que no esté en esta tabla no hace nada (y Datos avisa al cargar).
# Lo que se sube o se baja vive en un «estado» aparte de la alimaña (no va en la partida guardada):
# {ataque, defensa, precision: de -tope a +tope; aturdida: pierde su próximo ataque}.

## efecto -> [qué cambia, cuánto, a quién («rival» o «propio»)]
const CAMBIOS := {
	"baja_ataque": ["ataque", -1, "rival"], "baja_defensa": ["defensa", -1, "rival"], "baja_precision": ["precision", -1, "rival"],
	"sube_ataque": ["ataque", 1, "propio"], "sube_defensa": ["defensa", 1, "propio"],
}
const NOMBRE_CAMBIO := {"ataque": "El ataque", "defensa": "La defensa", "precision": "La puntería"}

static func estado_nuevo() -> Dictionary:
	return {"ataque": 0, "defensa": 0, "precision": 0, "aturdida": false}

static func efecto_de(id_ataque: String) -> String:
	return str(Datos.ataques.get(id_ataque, {}).get("efecto", ""))

static func solo_efecto(id_ataque: String) -> bool:
	return int(Datos.ataques.get(id_ataque, {}).get("potencia", 0)) <= 0

static func tope_etapas() -> int:
	var d = Datos.cfg("efectos", {})
	return int(d.get("tope", 2)) if d is Dictionary else 2

## Por cuánto multiplica una etapa: +1 -> x1,5; +2 -> x2; -1 -> x0,67; -2 -> x0,5 (con paso 0,5).
static func mult_etapa(n: int, cual: String = "ataque") -> float:
	var d = Datos.cfg("efectos", {})
	var paso := 0.5
	if d is Dictionary:
		paso = float(d.get("paso_precision" if cual == "precision" else "paso", 0.5))
	if n >= 0:
		return 1.0 + paso * n
	return 1.0 / (1.0 + paso * -n)

static func _mult(estado: Dictionary, cual: String) -> float:
	return mult_etapa(int(estado.get(cual, 0)), cual)

## Puntería de verdad de un ataque (de 0 a 100) con la puntería del atacante bajada o no.
static func precision_de(id_ataque: String, ea: Dictionary = {}) -> float:
	return float(Datos.ataques[id_ataque]["precision"]) * _mult(ea, "precision")

## Daño de un ataque sin la suerte (la base de golpe() y de Laboratorio.rango).
static func danio_base(atacante: Dictionary, defensor: Dictionary, id_ataque: String, ea: Dictionary = {}, ed: Dictionary = {}) -> float:
	var atq: Dictionary = Datos.ataques[id_ataque]
	var efic := Datos.eficacia(atq["tipo"], ficha(defensor)["tipo"])
	var afin := 1.3 if atq["tipo"] == ficha(atacante)["tipo"] else 1.0
	var bruto: float = float(atq["potencia"]) * (valor(atacante, "ataque") * _mult(ea, "ataque")) / (float(valor(defensor, "defensa")) * _mult(ed, "defensa"))
	return bruto * (atacante["nivel"] + 10) / 60.0 * efic * afin

## Un ataque. Devuelve {fallo, danio, eficacia}. ea, ed: estados del atacante y del defensor ({} = sin cambios).
## Un ataque de fuerza 0 no hace daño (danio 0): solo su efecto. Falla por puntería como los demás.
static func golpe(atacante: Dictionary, defensor: Dictionary, id_ataque: String, rng: RandomNumberGenerator, ea: Dictionary = {}, ed: Dictionary = {}) -> Dictionary:
	var atq: Dictionary = Datos.ataques[id_ataque]
	if rng.randf() * 100.0 >= precision_de(id_ataque, ea):
		return {"fallo": true, "danio": 0, "eficacia": 1.0}
	if solo_efecto(id_ataque):
		return {"fallo": false, "danio": 0, "eficacia": 1.0}
	var efic := Datos.eficacia(atq["tipo"], ficha(defensor)["tipo"])
	var d: float = danio_base(atacante, defensor, id_ataque, ea, ed) * rng.randf_range(0.85, 1.0)
	return {"fallo": false, "danio": max(1, int(round(d))), "eficacia": efic}

## ¿Va antes el ataque a que el b? Solo por el efecto «primero»: 1 = a, -1 = b, 0 = lo decide la velocidad.
static func adelanta(id_a: String, id_b: String) -> int:
	var pa := efecto_de(id_a) == "primero"
	var pb := efecto_de(id_b) == "primero"
	return 0 if pa == pb else (1 if pa else -1)

## ¿Serviría de algo el efecto de este ataque ahora? (false: subida o bajada que ya está al tope)
static func efecto_util(id_ataque: String, e_propio: Dictionary, e_rival: Dictionary) -> bool:
	var c: Array = CAMBIOS.get(efecto_de(id_ataque), [])
	if c.is_empty():
		return true
	var e: Dictionary = e_rival if c[2] == "rival" else e_propio
	return absi(int(e.get(c[0], 0)) + int(c[1])) <= tope_etapas()

## Aplica el efecto de un ataque que ha acertado (g = lo que devolvió golpe; el daño ya está quitado).
## Cambia los estados y la vida del atacante (cura_mitad) y devuelve las frases de lo ocurrido, una por página.
## na, nd: cómo se llama en pantalla a cada una. defensor_en_pie: si no, no se le baja nada ni se aturde.
static func aplicar_efecto(id_ataque: String, g: Dictionary, atacante: Dictionary, ea: Dictionary, ed: Dictionary, rng: RandomNumberGenerator, na: String, nd: String, defensor_en_pie: bool = true) -> Array:
	var frases: Array = []
	var efecto := efecto_de(id_ataque)
	if efecto == "" or g.get("fallo", false):
		return frases
	if CAMBIOS.has(efecto):
		var c: Array = CAMBIOS[efecto]
		var al_rival: bool = c[2] == "rival"
		if al_rival and not defensor_en_pie:
			return frases
		var e: Dictionary = ed if al_rival else ea
		var quien := nd if al_rival else na
		var n := int(e.get(c[0], 0)) + int(c[1])
		if absi(n) > tope_etapas():
			frases.append("%s de %s ya no puede %s más." % [NOMBRE_CAMBIO[c[0]], quien, "subir" if c[1] > 0 else "bajar"])
		else:
			e[c[0]] = n
			frases.append("¡%s de %s %s!" % [NOMBRE_CAMBIO[c[0]], quien, "sube" if c[1] > 0 else "baja"])
	elif efecto == "cura_mitad":
		var cura: int = min(max(1, int(g.get("danio", 0)) / 2), vida_max(atacante) - int(atacante["vida"]))
		if cura > 0 and int(atacante["vida"]) > 0:
			atacante["vida"] += cura
			frases.append("%s recupera %d de vida." % [na, cura])
	elif efecto == "aturde":
		var d = Datos.cfg("efectos", {})
		var prob: float = float(d.get("prob_aturde", 0.3)) if d is Dictionary else 0.3
		if defensor_en_pie and rng.randf() < prob:
			ed["aturdida"] = true
			frases.append("¡%s queda aturdida!" % nd)
	return frases

## Qué ataque usa una alimaña que lleva la máquina (salvaje o de un rival). Al azar entre los suyos, pero:
##  - nunca uno de solo efecto dos turnos seguidos (ultimo = el que usó el turno anterior);
##  - nunca uno de solo efecto que ya no serviría (subida o bajada al tope).
## Si con eso no le queda ninguno, cualquiera de los que hacen daño; y si no tiene, cualquiera.
static func ataque_de_maquina(ind: Dictionary, e_propio: Dictionary, e_rival: Dictionary, ultimo: String, rng: RandomNumberGenerator) -> String:
	var todos: Array = ind["ataques"]
	var valen: Array = []
	var con_danio: Array = []
	for id in todos:
		if not solo_efecto(id):
			con_danio.append(id)
			valen.append(id)
		elif not (ultimo != "" and solo_efecto(ultimo)) and efecto_util(id, e_propio, e_rival):
			valen.append(id)
	if valen.is_empty():
		valen = con_danio if not con_danio.is_empty() else todos
	return valen[rng.randi() % valen.size()]

## Lo que hace un ataque, en pocas palabras (para enseñarlo al aprenderlo).
static func texto_efecto(id_ataque: String) -> String:
	return str({"baja_ataque": "baja el ataque del rival", "baja_defensa": "baja la defensa del rival", "baja_precision": "el rival falla más",
		"sube_ataque": "sube su ataque", "sube_defensa": "sube su defensa", "primero": "golpea antes que el rival",
		"cura_mitad": "se cura la mitad del daño", "aturde": "a veces deja al rival sin turno"}.get(efecto_de(id_ataque), ""))

## Un ataque contado en un renglón: «Jara pringosa · Planta · fuerza 50. La jara suelta… El rival falla más.»
static func frase_ataque(id_ataque: String) -> String:
	var a: Dictionary = Datos.ataques.get(id_ataque, {})
	var pot := int(a.get("potencia", 0))
	var s := "%s · %s · %s." % [str(a.get("nombre", id_ataque)), Datos.nombre_tipo(str(a.get("tipo", "neutro"))), ("fuerza %d" % pot) if pot > 0 else "sin daño"]
	var que := str(a.get("descripcion", ""))
	if que != "":
		s += " " + que
	var ef := texto_efecto(id_ataque)
	if ef != "":
		s += " %s%s." % [ef.substr(0, 1).to_upper(), ef.substr(1)]
	return s

static func prob_captura(ind: Dictionary) -> float:
	var f := ficha(ind)
	if not f["capturable"]:
		return 0.0
	var base: float = TASA_CAPTURA.get(f["rareza"], 0.4)
	var falta := 1.0 - float(ind["vida"]) / float(vida_max(ind))
	return clampf(base * (1.0 + 1.5 * falta), 0.0, 0.95)

static func curar(ind: Dictionary) -> void:
	ind["vida"] = vida_max(ind)

static func en_pie(ind: Dictionary) -> bool:
	return ind["vida"] > 0
