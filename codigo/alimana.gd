extends RefCounted
## Reglas de una alimaña concreta (un individuo): vida, niveles, etapas, daño y captura.
## Un individuo es un diccionario: {especie, mote, nivel, exp, vida, ataques}.

const MULT_RAREZA := {"comun": 1.0, "rara": 1.4, "muy_rara": 2.0, "extinta": 3.0}
const TASA_CAPTURA := {"comun": 0.55, "rara": 0.38, "muy_rara": 0.18, "extinta": 0.0}

static func crear(especie: String, nivel: int) -> Dictionary:
	var ind := {"especie": especie, "mote": "", "nivel": nivel, "exp": 0, "vida": 0, "ataques": ataques_a_nivel(especie, nivel)}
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
	while lista.size() > 4:
		lista.pop_front()
	return lista

## Suma experiencia y devuelve lo que ha pasado: [{tipo: "nivel"|"ataque"|"etapa", ...}]
static func ganar_exp(ind: Dictionary, cantidad: int) -> Array:
	var eventos: Array = []
	ind["exp"] += cantidad
	while ind["nivel"] < 100 and ind["exp"] >= exp_para_subir(ind["nivel"]):
		ind["exp"] -= exp_para_subir(ind["nivel"])
		var antes := vida_max(ind)
		ind["nivel"] += 1
		ind["vida"] += vida_max(ind) - antes
		eventos.append({"tipo": "nivel", "nivel": ind["nivel"], "nombre": nombre(ind)})
		for a in ficha(ind)["aprende"]:
			if a["nivel"] == ind["nivel"] and not ind["ataques"].has(a["id"]):
				ind["ataques"].append(a["id"])
				if ind["ataques"].size() > 4:
					ind["ataques"].pop_front()
				eventos.append({"tipo": "ataque", "ataque": a["id"], "nombre": nombre(ind)})
		var f := ficha(ind)
		var destino := str(f.get("evoluciona_a", ""))
		if destino != "" and Datos.alimanas.has(destino) and int(f.get("nivel_evolucion", 0)) > 0 and ind["nivel"] >= int(f["nivel_evolucion"]):
			var nombre_antes := nombre(ind)
			var max_antes := vida_max(ind)
			ind["especie"] = destino
			ind["vida"] += vida_max(ind) - max_antes
			eventos.append({"tipo": "etapa", "de": nombre_antes, "a": Datos.alimanas[destino]["nombre"], "especie": destino})
	return eventos

## Daño de un ataque. Devuelve {fallo, danio, eficacia}.
static func golpe(atacante: Dictionary, defensor: Dictionary, id_ataque: String, rng: RandomNumberGenerator) -> Dictionary:
	var atq: Dictionary = Datos.ataques[id_ataque]
	if rng.randf() * 100.0 >= float(atq["precision"]):
		return {"fallo": true, "danio": 0, "eficacia": 1.0}
	var efic := Datos.eficacia(atq["tipo"], ficha(defensor)["tipo"])
	var afin := 1.3 if atq["tipo"] == ficha(atacante)["tipo"] else 1.0
	var bruto: float = float(atq["potencia"]) * valor(atacante, "ataque") / float(valor(defensor, "defensa"))
	var d: float = bruto * (atacante["nivel"] + 10) / 60.0 * efic * afin * rng.randf_range(0.85, 1.0)
	return {"fallo": false, "danio": max(1, int(round(d))), "eficacia": efic}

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
