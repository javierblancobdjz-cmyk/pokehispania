extends RefCounted
## Misiones sueltas de naturalista (15-12, solo beta; D-POKEHISPANIA-MISIONES-NATURALISTA). Diez secundarias cortas en
## mapas que ya existen: el jugador MIRA, AVISA y ARREGLA; nunca toca animales ni cebos. Los textos (aprobados por Javier
## el 14-12) están en datos/campo.json. Equivocarse nunca castiga para siempre: se explica y se repite.
## Marcas de cada misión: campo_<id>_dada, campo_<id>_c_<clave> (cada cosa contada), campo_<id>_lista y campo_<id>_hecha.
## En el mapa: quien la da es una persona con ese «id»; las cosas llevan «guion: campo», «mision:» y «clave:».

static var _cfg: Dictionary = {}

static func misiones() -> Array:
	if _cfg.is_empty():
		_cfg = JSON.parse_string(FileAccess.get_file_as_string("res://datos/campo.json"))
	return _cfg["misiones"]

static func mision(id: String) -> Dictionary:
	for m in misiones():
		if str(m["id"]) == id:
			return m
	return {}

static func _f(id: String, suf: String) -> String:
	return "campo_%s_%s" % [id, suf]

static func es(id: String, suf: String) -> bool:
	return Partida.bandera(_f(id, suf))

static var _mes_forzado := 0  ## solo para las pruebas

static func mes() -> int:
	return _mes_forzado if _mes_forzado > 0 else int(Time.get_date_dict_from_system()["month"])

static func disponible(m: Dictionary) -> bool:
	for b in m.get("necesita", []):
		if not Partida.bandera(str(b)):
			return false
	if m.has("meses") and not es(str(m["id"]), "dada"):  # las grullas: solo en invierno (calendario real)
		var esta := false
		for x in m["meses"]:
			if int(x) == mes():
				esta = true
		return esta
	return true

## ¿Es un personaje puesto solo para dar una de estas misiones? (lista «propios» de datos/campo.json)
static func propio(o: Dictionary) -> bool:
	misiones()
	return str(o.get("id", "")) in _cfg.get("propios", [])

static func la_da(m: Dictionary, quien: String) -> bool:
	if m["da"] is Array:
		return quien in m["da"]
	return str(m["da"]) == quien

## Cuántas misiones lleva cumplidas (de las de siempre y de estas): «vete a hacer otra cosa».
static func _cumplidas() -> int:
	var n := 0
	for m in Misiones.todas():
		if Misiones.estado(m["id"]) == "hecha":
			n += 1
	for m in misiones():
		if es(str(m["id"]), "hecha"):
			n += 1
	return n

## Aviso amarillo sobre la cabeza de quien tiene una que dar o que cerrar.
static func marca(quien: String) -> bool:
	for m in misiones():
		var id := str(m["id"])
		if not la_da(m, quien) or es(id, "hecha") or not disponible(m):
			continue
		if not es(id, "dada"):
			return true
		if es(id, "lista") and not bool(m.get("de_noche", false)) and not _esperando(m):
			return true
		if str(m["tipo"]) == "bandera" and Partida.bandera(str(m["bandera"])):
			return true
	return false

static func _esperando(m: Dictionary) -> bool:
	var id := str(m["id"])
	var marca_t := _f(id, "espera")
	if int(m.get("espera_pasos", 0)) > 0:
		return not Tiempo.apuntada(marca_t) or Tiempo.pasados(marca_t) < int(m["espera_pasos"])
	if bool(m.get("espera_mision", false)):
		if not Tiempo.apuntada(marca_t):
			return true
		return _cumplidas() <= int(Partida.datos.get(_f(id, "n"), 0)) and Tiempo.pasados(marca_t) < 400
	return false

## Páginas para el diario (Menú → Misiones).
static func diario() -> Array:
	var pags: Array = []
	var hechas: Array = []
	for m in misiones():
		var id := str(m["id"])
		if es(id, "hecha"):
			hechas.append(str(m["titulo"]))
		elif es(id, "dada"):
			pags.append("De naturalista, en marcha: «%s». %s" % [str(m["titulo"]), str(m.get("resumen", ""))])
	if not hechas.is_empty():
		pags.append("De naturalista, cumplidas (%d de %d): %s." % [hechas.size(), misiones().size(), ", ".join(hechas)])
	return pags

## Al dar un paso: en la cueva de los murciélagos no se corre.
static func al_pisar(M) -> void:
	for m in misiones():
		var id := str(m["id"])
		if str(m.get("sin_correr", "")) != M.mapa_id or not es(id, "dada") or es(id, "hecha") or es(id, "lista"):
			continue
		if M.modo_de_ir() == "despacio":
			continue
		var B: Dictionary = Partida.datos["banderas"]
		for k in B.keys():
			if str(k).begins_with(_f(id, "c_")):
				B.erase(k)
		print("CAMPO espanto ", id)
		M.bloqueado = true
		await M.principal.decir(str(m["texto_espanto"]))
		M.bloqueado = false
		Partida.datos["corriendo"] = false
		M.cargar_mapa(M.mapa_id, int(m.get("entrada_x", 2)), int(m.get("entrada_y", 12)), "derecha")

## La parcela del laboratorio: cinco bellotas devuelven +10 a quien quiso arrancar la orquídea. Se puede repetir.
static func guion_parcela(M, _o: Dictionary) -> void:
	var P = M.principal
	if not bool(Partida.datos.get("bellotas_deuda", false)):
		await P.decir("La parcela de las bellotas. Asoman cinco brotes de encina, cada uno con dos hojitas.")
		return
	await P.decir("Coges cinco bellotas del saco de la Profesora y las siembras una a una, a un dedo de hondo. | Riegas despacio. Dentro de muchos años, aquí habrá sombra.")
	Partida.datos["bellotas_deuda"] = false
	load("res://codigo/reputacion.gd").reputacion(10, "Has sembrado cinco bellotas")
	print("CAMPO bellotas sembradas")
	Partida.guardar_solo()

## Al querer arrancar la planta protegida (codigo/herbario.gd): lo que dice la Profesora y la tarea de las bellotas.
static func al_arrancar(P) -> void:
	Partida.poner_bandera("parcela_bellotas")
	Partida.datos["bellotas_deuda"] = true
	await P.decir(str(mision("orquidea")["texto_arrancar"]))

static func contadas(m: Dictionary) -> int:
	var n := 0
	for k in Partida.datos["banderas"]:
		if str(k).begins_with(_f(str(m["id"]), "c_")):
			n += 1
	return n

## Al hablar con alguien (mundo._guion, después de las misiones de siempre): si da una de estas y toca, la lleva.
static func al_hablar(M, o: Dictionary) -> bool:
	var quien := str(o.get("id", ""))
	if quien == "":
		return false
	var P = M.principal
	for m in misiones():
		var id := str(m["id"])
		if not la_da(m, quien) or es(id, "hecha") or not disponible(m):
			continue
		var tipo := str(m["tipo"])
		if not es(id, "dada"):
			await P.decir(str(m["texto_inicio"]))
			Partida.poner_bandera(_f(id, "dada"))
			print("CAMPO empieza ", id)
			await load("res://codigo/ficha_mision.gd").ver(P, load("res://codigo/diario.gd").de_campo(m), "MISIÓN NUEVA · RECADO")
			Partida.guardar_solo()
			if tipo != "emparejar":
				return true
		elif tipo == "emparejar":
			await P.decir(str(m["texto_pendiente"]))
		if tipo == "emparejar":  # a cada flor, su visitante: si fallas, otra pista y se repite
			for par in m["pares"]:
				while true:
					var k: int = await P.elegir(str(par[0]), m["opciones"], true, 0)
					if k < 0:
						return true
					if k == int(par[1]):
						break
					await P.decir(str(par[2]))
			await P.decir(str(m["texto_fin"]))
			await _cumplir(M, m)
			return true
		if tipo == "bandera" and Partida.bandera(str(m["bandera"])):
			Partida.poner_bandera(_f(id, "lista"))
		if not es(id, "lista"):
			await P.decir(str(m["texto_pendiente"]))
			return true
		if bool(m.get("de_noche", false)):
			await P.decir(str(m["texto_bien"]))  # se cumple en la cosa, al anochecer
			return true
		if int(m.get("espera_pasos", 0)) > 0:
			var marca := _f(id, "espera")
			if not Tiempo.apuntada(marca):
				Tiempo.apuntar(marca)
				await P.decir(str(m["texto_espera"]))
				Partida.guardar_solo()
				return true
			if Tiempo.pasados(marca) < int(m["espera_pasos"]):
				await P.decir(str(m["texto_espera"]))
				return true
		if bool(m.get("espera_mision", false)):
			var marca_m := _f(id, "espera")
			if not Tiempo.apuntada(marca_m):
				Tiempo.apuntar(marca_m)
				Partida.datos[_f(id, "n")] = _cumplidas()
				await P.decir(str(m["texto_espera"]))
				Partida.guardar_solo()
				return true
			if _esperando(m):
				await P.decir(str(m["texto_espera"]))
				return true
		await P.decir(str(m["texto_fin"]))
		await _cumplir(M, m)
		return true
	return false

## Una cosa de la misión («guion: campo»).
static func guion(M, o: Dictionary) -> void:
	var P = M.principal
	var m := mision(str(o.get("mision", "")))
	if m.is_empty():
		return
	var id := str(m["id"])
	var clave := str(o.get("clave", "x"))
	await P.decir(str(o.get("texto", "...")))
	if es(id, "hecha"):
		return
	if str(m["tipo"]) == "contar":
		if es(id, "c_" + clave):
			return
		if m.has("botones"):
			var k: int = await P.elegir("¿Qué haces?", m["botones"], true, 0)
			if k != 0:
				if k == 1:
					await P.decir(str(m["texto_mal"]))
				return
		Partida.poner_bandera(_f(id, "c_" + clave))
		var n := contadas(m)
		if str(o.get("texto_hecho", "")) != "":
			await P.decir(str(o["texto_hecho"]))
		if n >= int(m["cuantas"]):
			Partida.poner_bandera(_f(id, "lista"))
			await P.decir(str(m.get("texto_lista", "Ya están todos. Toca volver a contarlo.")))
		else:
			await P.decir("%s: %d de %d." % [str(m.get("cuenta", "Llevas")), n, int(m["cuantas"])])
		Partida.guardar_solo()
		return
	if str(m["tipo"]) == "puesto":  # contar desde el puesto sin asomarse
		if es(id, "lista"):
			return
		var bandos: Array = m["bandos"]
		for i in bandos.size():
			await P.decir(str(bandos[i]))
			if i < bandos.size() - 1:
				var q: int = await P.elegir("¿Qué haces?", m["botones"], false, 0)
				if q != 0:
					await P.decir(str(m["texto_mal"]))
					print("CAMPO error sin castigo ", id)
					return
		Partida.poner_bandera(_f(id, "lista"))
		await P.decir(str(m["texto_lista"]))
		Partida.guardar_solo()
		return
	# tipo «elegir»: dos botones; el primero es el bueno
	if es(id, "lista"):
		if bool(m.get("de_noche", false)):
			if Datos.es_de_noche():
				await P.decir(str(m["texto_fin"]))
				await _cumplir(M, m)
			else:
				await P.decir(str(m["texto_de_dia"]))
		return
	var e: int = await P.elegir("¿Qué haces?", m["botones"], true, 0)
	if e == 1:
		await P.decir(str(m["texto_mal"]))  # sin castigo: se explica y se repite
		print("CAMPO error sin castigo ", id)
	elif e == 0:
		Partida.poner_bandera(_f(id, "lista"))
		await P.decir(str(m["texto_bien"]))
		Partida.guardar_solo()

static func _cumplir(M, m: Dictionary) -> void:
	var id := str(m["id"])
	Partida.poner_bandera(_f(id, "hecha"))
	if str(m.get("bandera_fin", "")) != "":
		Partida.poner_bandera(str(m["bandera_fin"]))
	for esp in m.get("ve", []):
		Partida.marcar_vista(str(esp))
	if int(m.get("reputacion", 0)) != 0:
		load("res://codigo/reputacion.gd").reputacion(int(m["reputacion"]), str(m.get("motivo", str(m["titulo"]))))
	print("CAMPO cumplida ", id)
	await load("res://codigo/reputacion.gd").presentar(M.principal)
	Partida.guardar_solo()
