extends RefCounted
## EL DIARIO DE MISIONES, en datos (D-POKEHISPANIA-MISIONES-CLARAS, 15-12-2026; maqueta en Drive,
## POKEHISPANIA/maqueta_misiones_claras_2026-12-15.png): de cada misión, QUÉ hay que hacer, DÓNDE, cuántas LLEVAS y el
## premio. Lo pinta codigo/hoja_misiones.gd (Menú > Misiones) y lo usa el aviso de «has recogido…».
##  · Historia: las misiones del camino (MISIONES/).
##  · Recados: las secundarias, las de naturalista (codigo/campo.gd), los guardianes y la gente de los mapas que pide
##    cosas sin tener ficha («tipo: prueba» con «pide: clase xN»; textos en datos/recados.json). Estos últimos se apuntan
##    al hablar con quien pide (bandera recado_<id>) o al coger la primera cosa, aunque aún no se haya hablado con nadie.
##  · Cumplidas: todas las de arriba que ya están hechas.

const HISTORIA := 0
const RECADOS := 1
const CUMPLIDAS := 2

static var _textos: Dictionary = {}
static var _de: Array = []       ## de qué mapas es el índice (Datos.mapas cambia en las pruebas)
static var _pruebas: Array = []  ## [{"mapa", "o", "clase", "cuantos"}]
static var _cosas: Array = []    ## [{"mapa", "o"}] cosas «recoger» de todos los mapas
static var _campo: Array = []    ## [{"mapa", "o"}] cosas «guion: campo»

static func textos() -> Dictionary:
	if _textos.is_empty():
		_textos = JSON.parse_string(FileAccess.get_file_as_string("res://datos/recados.json"))
	return _textos

static func _indice() -> void:
	if not _de.is_empty():
		return
	for f in DirAccess.get_files_at("res://datos/mapas"):
		var id := f.trim_suffix(".remap").trim_suffix(".import")
		if not id.ends_with(".json"):
			continue
		id = id.get_basename()
		_de.append(id)
		for o in Datos.mapa(id).get("objetos", []):
			var tipo := str(o.get("tipo", ""))
			if tipo == "recoger":
				_cosas.append({"mapa": id, "o": o})
			elif tipo == "prueba":
				var p := str(o.get("pide", "")).split(" x")
				if p.size() == 2 and p[1].strip_edges().is_valid_int():
					_pruebas.append({"mapa": id, "o": o, "clase": p[0].strip_edges(), "cuantos": int(p[1])})
			elif str(o.get("guion", "")) == "campo":
				_campo.append({"mapa": id, "o": o})

static func cuenta(clase: String) -> int:
	return int(Partida.datos["banderas"].get("cuenta_" + clase, 0))

static func nombre_cosa(clase: String) -> String:
	return str(textos()["cosas"].get(clase, "Encargo"))

## «Valle del Jerte»; de un interior, también el pueblo: «La cooperativa de la cereza (Cabezuela del Valle)».
static func nombre_mapa(id: String) -> String:
	var m: Dictionary = Datos.mapa(id)
	var n := str(m.get("nombre", id))
	if bool(m.get("interior", false)):
		for s in m.get("salidas", []):
			var fuera: Dictionary = Datos.mapa(str(s["a"]))
			if not bool(fuera.get("interior", false)):
				var f := str(fuera.get("nombre", ""))
				return n if f == "" or n.contains(f) else "%s (%s)" % [n, f]
	return n

## El sitio que se dice de palabra: de un interior, el pueblo donde está.
static func pueblo(id: String) -> String:
	var m: Dictionary = Datos.mapa(id)
	if bool(m.get("interior", false)):
		for s in m.get("salidas", []):
			var fuera: Dictionary = Datos.mapa(str(s["a"]))
			if not bool(fuera.get("interior", false)) and str(fuera.get("nombre", "")) != "":
				return str(fuera["nombre"])
	var n := str(m.get("nombre", id))
	return n.substr(0, 1).to_lower() + n.substr(1) if n.begins_with("La ") or n.begins_with("El ") or n.begins_with("Los ") else n

static func _nombres(mapas: Array) -> String:
	var r: Array = []
	for m in mapas:
		var n := nombre_mapa(str(m))
		if not r.has(n):
			r.append(n)
	if r.size() > 3:
		return ", ".join(r.slice(0, 3)) + "…"
	return ", ".join(r)

## Mapas donde quedan por coger cosas de esas clases; delante, el de ahora.
## en: el mapa de la prueba que las pide; si las hay allí, solo cuentan esas (las ovejas las piden dos personas).
static func _faltan(clases: Array, en: String = "") -> Array:
	_indice()
	var r: Array = []
	if en != "" and _cosas.any(func(c): return c["mapa"] == en and clases.has(str(c["o"].get("objeto_mision", "")))):
		return [en]
	for c in _cosas:
		if clases.has(str(c["o"].get("objeto_mision", ""))) and not Partida.bandera(str(c["o"].get("bandera", ""))) and not r.has(c["mapa"]):
			r.append(c["mapa"])
	var aqui := str(Partida.datos["mapa"])
	if r.has(aqui):
		r.erase(aqui)
		r.push_front(aqui)
	return r

static func _prueba(id: String) -> Dictionary:
	_indice()
	for p in _pruebas:
		if str(p["o"].get("id", "")) == id:
			return p
	return {}

## Lo que hay que reunir en una misión: [[clase, cuántas]…] ([] si no es de reunir).
static func pide(m: Dictionary) -> Array:
	if str(m["tipo"]) == "recoger":
		if str(m.get("cosa", "")) != "":
			return [[str(m["cosa"]), int(m.get("cuantas", 1))]]
		return m.get("pide", []).map(func(p): return [str(p["clase"]), int(p["cuantos"])])
	if str(m["tipo"]) == "prueba":
		var p := _prueba(str(m.get("prueba", "")))
		if not p.is_empty():
			return [[p["clase"], p["cuantos"]]]
	return []

static func _suma(l: Array) -> Array:
	var n := 0
	var de := 0
	for p in l:
		n += mini(cuenta(p[0]), p[1])
		de += p[1]
	return [n, de]

## «Vuelve con la Dra. Blanco»; si es largo, sin lo de detrás de la coma («Ulpiano, el anillador» -> «Ulpiano»).
static func _corto(id: String) -> String:
	return Misiones._persona(id).get_slice(",", 0)

static func _premio(m: Dictionary, o: Dictionary = {}) -> String:
	var r: Array = (m.get("recompensa", []) as Array).duplicate()
	var p := str(o.get("premio", "")).split(":")
	if p.size() == 2 and p[1].strip_edges().is_valid_int():
		r.append({"objeto": p[0].strip_edges(), "cuantos": int(p[1])})
	return Misiones._texto_recompensa({"recompensa": r})

static func _ficha(id: String, titulo: String, pest: int) -> Dictionary:
	return {"id": id, "titulo": titulo, "pest": pest, "que": "", "donde": "", "mapas": [], "llevas": 0, "de": 0, "premio": "", "para": "", "pista": "", "pastilla": "", "listo": false}

static func _cierra(f: Dictionary) -> Dictionary:
	f["donde"] = _nombres(f["mapas"])
	# Lo que se ha quedado sin puerta («cerrados» y «misiones_cerradas» en datos/config.json) se dice, para no marear.
	var cerrados: Array = Datos.cfg("cerrados", [])
	if (Datos.cfg("misiones_cerradas", []) as Array).has(str(f["id"])) or (not f["mapas"].is_empty() and f["mapas"].all(func(m): return cerrados.has(str(m)))):
		f["donde"] = "Cerrado por obras, de momento"
	if f["pastilla"] == "" and (f["mapas"] as Array).has(str(Partida.datos["mapa"])):
		f["pastilla"] = "Aquí"
	return f

## La ficha de una misión de MISIONES/ que está en marcha.
static func de_mision(m: Dictionary) -> Dictionary:
	var f := _ficha(str(m["id"]), str(m["titulo"]), RECADOS if bool(m.get("secundaria", false)) else HISTORIA)
	var e: String = Misiones.estado(str(m["id"]))
	var quien := str(m.get("la_da", ""))
	var l := pide(m)
	var s := _suma(l)
	var po: Dictionary = _prueba(str(m.get("prueba", ""))).get("o", {})
	f["que"] = Misiones.resumen(m)
	f["premio"] = _premio(m, po)
	f["pista"] = str(m.get("pista", ""))
	if s[1] > 0:
		f["llevas"] = s[0]
		f["de"] = s[1]
	var entrega := quien if quien != "" else str(m.get("prueba", ""))
	var listo: bool = e == "vuelta" or (s[1] > 0 and s[0] >= s[1]) or (m["tipo"] in ["vencer", "capturar"] and quien != "" and Misiones.cumplida(m))
	if listo and entrega != "":
		f["listo"] = true
		f["mapas"] = _de_quien(entrega)
		if s[1] > 1:
			f["pastilla"] = "¡Ya las tienes!"
			f["que"] = "Ya lo tienes todo: llévaselo %s." % Misiones._a(entrega)
		else:
			f["pastilla"] = "Vuelve con %s" % _corto(entrega)
			f["que"] = "Hecho lo difícil: vuelve a ver %s." % Misiones._a(entrega)
		return _cierra(f)
	if s[1] > 0:
		var clases: Array = []
		for p in l:
			if cuenta(p[0]) < p[1]:
				clases.append(p[0])
		f["mapas"] = _faltan(clases, str(_prueba(str(m.get("prueba", ""))).get("mapa", "")))
	else:
		# Dónde vive la que hay que capturar: lo más cerca de quien la pide, que es de donde habla (no de donde estés).
		var cerca := _de_quien(quien) if m["tipo"] == "capturar" else []
		var d: Dictionary = Misiones._paso_de(m, e, cerca[0] if not cerca.is_empty() else str(Partida.datos["mapa"]))
		if d.has("mapa"):
			f["mapas"] = [str(d["mapa"])]
	if (f["mapas"] as Array).is_empty():
		f["mapas"] = _de_quien(entrega)
	return _cierra(f)

static func _de_quien(id: String) -> Array:
	var d: Dictionary = Misiones._de_persona(id)  # donde está ahora, aunque ese id esté en dos mapas (Ulpiano)
	if d.has("mapa"):
		return [str(d["mapa"])]
	var p := _prueba(id)
	return [p["mapa"]] if not p.is_empty() else []

static func _con_ficha(id: String) -> bool:
	for m in Misiones.todas():
		if str(m["tipo"]) == "prueba" and str(m.get("prueba", "")) == id:
			return true
	return false

## Gente de los mapas que pide cosas y no tiene ficha de misión.
static func recados_de_mapa() -> Array:
	_indice()
	return _pruebas.filter(func(p): return not _con_ficha(str(p["o"].get("id", ""))))

static func recado_hecho(p: Dictionary) -> bool:
	return Partida.bandera(str(p["o"].get("bandera", "")))

## ¿Se ha cogido ya alguna de sus cosas? Cuentan las de su mapa o las que nadie más pide (las ovejas las piden dos).
static func _algo_cogido(p: Dictionary) -> bool:
	for c in _cosas:
		if str(c["o"].get("objeto_mision", "")) == p["clase"] and Partida.bandera(str(c["o"].get("bandera", ""))):
			var q := quien_pide(p["clase"], c["mapa"])
			if q.is_empty() or str(q["id"]) == str(p["o"]["id"]):
				return true
	return false

static func recado_en_marcha(p: Dictionary) -> bool:
	return not recado_hecho(p) and (Partida.bandera("recado_" + str(p["o"]["id"])) or _algo_cogido(p))

static func titulo_recado(p: Dictionary) -> String:
	return str(textos()["recados"].get(str(p["o"]["id"]), {}).get("titulo", "Un recado para %s" % str(p["o"].get("nombre", "alguien"))))

static func de_recado(p: Dictionary) -> Dictionary:
	var o: Dictionary = p["o"]
	var t: Dictionary = textos()["recados"].get(str(o["id"]), {})
	var f := _ficha("recado:" + str(o["id"]), titulo_recado(p), RECADOS)
	f["llevas"] = mini(cuenta(p["clase"]), p["cuantos"])
	f["de"] = p["cuantos"]
	f["premio"] = _premio({}, o)
	f["para"] = str(t.get("para", ""))
	f["que"] = str(t.get("que", "Reúne %d de «%s» y llévaselo a %s." % [p["cuantos"], nombre_cosa(p["clase"]), str(o.get("nombre", ""))]))
	if f["llevas"] >= f["de"]:
		f["listo"] = true
		f["pastilla"] = "¡Ya las tienes!" if int(f["de"]) > 1 else "¡Ya lo tienes!"
		f["que"] = str(t.get("listo", f["que"]))
		f["mapas"] = [p["mapa"]]
	else:
		f["mapas"] = _faltan([p["clase"]], p["mapa"])
		if (f["mapas"] as Array).is_empty():
			f["mapas"] = [p["mapa"]]
	return _cierra(f)

## La ficha de una misión de naturalista ya dada.
static func de_campo(m: Dictionary) -> Dictionary:
	_indice()
	var Campo = load("res://codigo/campo.gd")
	var id := str(m["id"])
	var f := _ficha("campo:" + id, str(m["titulo"]), RECADOS)
	var quien := str(m["da"][0] if m["da"] is Array else m["da"])
	f["que"] = str(m.get("resumen", ""))
	f["pista"] = str(m.get("pista", ""))
	if int(m.get("reputacion", 0)) > 0:
		f["premio"] = "+%d de reputación" % int(m["reputacion"])
	if str(m["tipo"]) == "contar":
		f["llevas"] = mini(Campo.contadas(m), int(m["cuantas"]))
		f["de"] = int(m["cuantas"])
	if Campo.es(id, "lista") or (str(m["tipo"]) == "bandera" and Partida.bandera(str(m["bandera"]))):
		f["listo"] = true
		if bool(m.get("de_noche", false)):
			f["pastilla"] = "Al anochecer"
		elif Tiempo.apuntada("campo_%s_espera" % id) and Campo._esperando(m):
			f["pastilla"] = "Dale tiempo"
			f["que"] = "Tu parte está hecha. Vete a otra cosa y, dentro de un rato, vuelve a ver %s." % Misiones._a(quien)
		else:
			f["pastilla"] = "Vuelve con %s" % _corto(quien)
			f["que"] = "Hecho lo difícil: vuelve a ver %s." % Misiones._a(quien)
		f["mapas"] = _de_quien(quien)
	else:
		for c in _campo:
			if str(c["o"].get("mision", "")) == id and not Campo.es(id, "c_" + str(c["o"].get("clave", "x"))) and not (f["mapas"] as Array).has(c["mapa"]):
				f["mapas"].append(c["mapa"])
		if (f["mapas"] as Array).is_empty():
			f["mapas"] = _de_quien(quien)
	return _cierra(f)

static func de_guardian(g: Dictionary) -> Dictionary:
	var G = load("res://codigo/guardianes.gd")
	var f := _ficha("guardian:" + str(g["id"]), str(g["nombre"]), RECADOS)
	var rep: int = load("res://codigo/reputacion.gd").valor()
	var falta: String = G.falta(g)
	f["de"] = int(g["reputacion"])
	f["llevas"] = mini(rep, int(g["reputacion"]))
	f["barra"] = "reputación"
	f["premio"] = "el poder «%s»" % str(g["poder_nombre"])
	if falta == "":
		f["que"] = "Ya puede salir a tu encuentro. Búscalo y gánale, que cogerlo no se puede."
	elif rep < int(g["reputacion"]):
		f["que"] = "Es uno de los cuatro guardianes. Para que salga, sube tu reputación a %d cuidando el campo." % int(g["reputacion"])
	else:
		f["que"] = "Es uno de los cuatro guardianes. Para que salga te falta %s." % falta
	f["donde"] = str(g["sitio"]).substr(0, 1).to_upper() + str(g["sitio"]).substr(1)
	return f

## Todo lo que hay en marcha, por pestañas, y los títulos de lo cumplido.
static func todo() -> Dictionary:
	_indice()
	var r := {"marcha": [[], []], "hechas": []}
	for m in Misiones.todas():
		match Misiones.estado(str(m["id"])):
			"activa", "vuelta":
				var f := de_mision(m)
				r["marcha"][f["pest"]].append(f)
			"hecha":
				r["hechas"].append([str(m["titulo"]), "Recado" if bool(m.get("secundaria", false)) else "Historia"])
	var Campo = load("res://codigo/campo.gd")
	for m in Campo.misiones():
		if Campo.es(str(m["id"]), "hecha"):
			r["hechas"].append([str(m["titulo"]), "Recado"])
		elif Campo.es(str(m["id"]), "dada"):
			r["marcha"][RECADOS].append(de_campo(m))
	for p in recados_de_mapa():
		if recado_hecho(p):
			r["hechas"].append([titulo_recado(p), "Recado"])
		elif recado_en_marcha(p):
			r["marcha"][RECADOS].append(de_recado(p))
	# Delante lo que ya se puede entregar y lo de este mapa; el resto, en su orden.
	var rec: Array = r["marcha"][RECADOS]
	var orden: Array = rec.filter(func(f): return f["listo"])
	orden.append_array(rec.filter(func(f): return not f["listo"] and f["pastilla"] == "Aquí"))
	orden.append_array(rec.filter(func(f): return not f["listo"] and f["pastilla"] != "Aquí"))
	r["n"] = r["marcha"][HISTORIA].size() + orden.size()
	var G = load("res://codigo/guardianes.gd")
	if G.abierta():
		for g in G.lista():
			if G.vencido(g):
				r["hechas"].append([str(g["nombre"]), "Guardián"])
			else:
				orden.append(de_guardian(g))
	r["marcha"][RECADOS] = orden
	return r

## Lo que está en marcha, por su nombre interno (para el globito rojo del menú).
static func en_marcha() -> Array:
	var r: Array = []
	for m in Misiones.todas():
		if Misiones.estado(str(m["id"])) in ["activa", "vuelta"]:
			r.append(str(m["id"]))
	var Campo = load("res://codigo/campo.gd")
	for m in Campo.misiones():
		if Campo.es(str(m["id"]), "dada") and not Campo.es(str(m["id"]), "hecha"):
			r.append("campo:" + str(m["id"]))
	for p in recados_de_mapa():
		if recado_en_marcha(p):
			r.append("recado:" + str(p["o"]["id"]))
	return r

## Quién pide las cosas de esa clase y cuántas: {"id", "nombre", "mapa", "cuantos"} ({} si ya nadie). Si las pide más de
## uno (las ovejas), quien esté en el mismo mapa.
static func quien_pide(clase: String, mapa: String) -> Dictionary:
	_indice()
	var r: Array = []
	for m in Misiones.todas():
		if str(m["tipo"]) != "recoger" or Misiones.estado(str(m["id"])) == "hecha":
			continue
		for p in pide(m):
			if p[0] == clase:
				var q := str(m.get("la_da", ""))
				var d := _de_quien(q)
				r.append({"id": q, "nombre": Misiones._persona(q), "mapa": d[0] if not d.is_empty() else "", "cuantos": p[1]})
	for p in _pruebas:
		if p["clase"] == clase and not recado_hecho(p):
			r.append({"id": str(p["o"]["id"]), "nombre": str(p["o"].get("nombre", "")), "mapa": p["mapa"], "cuantos": p["cuantos"]})
	for q in r:
		if q["mapa"] == mapa:
			return q
	return r[0] if not r.is_empty() else {}

## La ficha de «misión nueva» de un recado de mapa.
static func presentar_recado(P, id: String) -> void:
	await load("res://codigo/ficha_mision.gd").ver(P, de_recado(_prueba(id)), "MISIÓN NUEVA · RECADO")

# ---------------------------------------------------------------- aviso de «has recogido…»

## Lo pinta codigo/aviso_recogida.gd, arriba y sin parar el juego. Aquí queda lo último que se dijo.
static var aviso := {}        ## {"titulo", "cuenta", "para"}

static func recogido(M, clase: String) -> void:
	var q := quien_pide(clase, str(M.mapa_id))
	if q.is_empty():
		return
	var donde := pueblo(str(q["mapa"])) if str(q["mapa"]) != "" else ""
	aviso = {"titulo": nombre_cosa(clase), "cuenta": "%d de %d" % [mini(cuenta(clase), q["cuantos"]), q["cuantos"]], "para": "Para %s%s" % [str(q["nombre"]).get_slice(",", 0), (", en " + donde) if donde != "" else ""]}
	load("res://codigo/aviso_recogida.gd").ver(M.principal, aviso)
