extends Node
## Prueba del panel de la beta (Menú > Creador > «Panel de la beta», codigo/panel_beta.gd).
## NO toca la red ni el servidor de verdad: las llamadas del panel pasan por PanelBeta.servidor, y aquí se pone
## un servidor simulado en memoria (clase Servidor) con la MISMA lógica y las mismas respuestas que
## supabase/20261213231628_pkh_panel_beta.sql (y pkh_comprobar de 20261213140559), y también las notas del creador de
## 20261213231933_pkh_notas_creador.sql (pkh_nota_enviar, pkh_panel_notas, pkh_panel_nota_foto; las usa pruebas/nota_mal.gd,
## que coge esta misma clase). La cuenta «de creador» de la
## prueba solo existe en ese servidor de mentira y en la memoria de la partida de prueba.
## Parte de una partida con equipo (la que deja humo.gd).
## Uso: godot --headless --path . -- --prueba=res://pruebas/panel_beta.gd --guardado=<copia de la partida de humo> --semilla=7
## Con ventana y --cap=<carpeta> [--pref=<prefijo>] deja capturas (móvil: --resolution 540x1170 y --tactil=1).

const MenuPausa = preload("res://codigo/menu.gd")  ## el menú de pausa: lleva «opciones» y «sel» como un diálogo
const Dialogo = preload("res://codigo/dialogo.gd")
const Creador = preload("res://codigo/creador.gd")
const PanelBeta = preload("res://codigo/panel_beta.gd")

# ---------------------------------------------------------------- servidor simulado (como el SQL)

class Servidor:
	var cuentas := {}        ## nombre -> {"pin", "creador", "fallos", "bloqueada"}   (tabla partidas, lo que hace falta)
	var cambios: Array = []  ## filas de pkh_cambios
	var decisiones: Array = []  ## filas de pkh_decisiones
	var notas: Array = []    ## filas de pkh_notas
	var notas_viejas := 0    ## de esas, cuántas son de hace más de un día (no cuentan para el tope de 200)
	var _id_nota := 0
	var instancias: Array = []  ## filas de pkh_instancias (supabase/20261214155020_pkh_instancias_ayuntamiento.sql)
	var inst_viejas := 0     ## de esas, cuántas son de hace más de un día (no cuentan para los topes)
	var _id_inst := 0
	var obras: Array = []    ## filas de pkh_obras (supabase/20261214172758_pkh_obras_lista.sql)
	var llamadas: Array = [] ## nombre de cada función llamada, en orden
	var cortado := false     ## sin conexión: no contesta
	var reloj := 0

	func ahora() -> String:
		reloj += 1
		return "2026-12-14T01:%02d:%02d+00:00" % [(reloj / 60) % 60, reloj % 60]

	## El único punto de entrada: lo que el panel usa en vez de la red.
	func llamar(funcion: String, cuerpo: Dictionary) -> Variant:
		llamadas.append(funcion)
		if cortado:
			return null
		var r: Variant = null
		match funcion:
			"pkh_panel_lista": r = panel_lista(cuerpo.get("p_nombre"), cuerpo.get("p_pin"))
			"pkh_panel_decidir": r = panel_decidir(cuerpo.get("p_nombre"), cuerpo.get("p_pin"), cuerpo.get("p_cambio"), cuerpo.get("p_veredicto"), cuerpo.get("p_nota"))
			"pkh_panel_pasar_a_todos": r = panel_pasar_a_todos(cuerpo.get("p_nombre"), cuerpo.get("p_pin"))
			"pkh_nota_enviar": r = nota_enviar(cuerpo.get("p_nombre"), cuerpo.get("p_pin"), cuerpo.get("p_tipo"), cuerpo.get("p_datos"))
			"pkh_panel_notas": r = panel_notas(cuerpo.get("p_nombre"), cuerpo.get("p_pin"))
			"pkh_panel_nota_foto": r = panel_nota_foto(cuerpo.get("p_nombre"), cuerpo.get("p_pin"), cuerpo.get("p_id"))
			"pkh_instancia_entregar": r = instancia_entregar(cuerpo.get("p_nombre"), cuerpo.get("p_pin"), cuerpo.get("p_asunto"), cuerpo.get("p_texto"), cuerpo.get("p_mapa"), cuerpo.get("p_sello"))
			"pkh_sugerencia_enviar": r = sugerencia_enviar(cuerpo.get("p_nombre"), cuerpo.get("p_pin"), cuerpo.get("p_datos"))
			"pkh_charla_nuevos": r = charla_nuevos(cuerpo.get("p_nombre"), cuerpo.get("p_pin"), cuerpo.get("p_desde"))
			"pkh_charla_leer": r = charla_leer(cuerpo.get("p_nombre"), cuerpo.get("p_pin"), cuerpo.get("p_desde"), cuerpo.get("p_antes"))
			"pkh_charla_ping": r = charla_ping(cuerpo.get("p_nombre"), cuerpo.get("p_pin"), cuerpo.get("p_datos"), cuerpo.get("p_desde"))
			"pkh_charla_reaccionar": r = charla_reaccionar(cuerpo.get("p_nombre"), cuerpo.get("p_pin"), cuerpo.get("p_id"), cuerpo.get("p_emoji"))
			"pkh_sala_crear", "pkh_sala_unirse", "pkh_sala_recibir", "pkh_sala_enviar", "pkh_sala_cerrar": r = sala(funcion, cuerpo)
			"pkh_charla_enviar": r = charla_enviar(cuerpo.get("p_nombre"), cuerpo.get("p_pin"), cuerpo.get("p_datos"))
			"pkh_charla_moderar": r = charla_moderar(cuerpo.get("p_nombre"), cuerpo.get("p_pin"), cuerpo.get("p_id"), cuerpo.get("p_accion"))
			"pkh_panel_instancias": r = panel_instancias(cuerpo.get("p_nombre"), cuerpo.get("p_pin"))
			"pkh_panel_instancia_marcar": r = panel_instancia_marcar(cuerpo.get("p_nombre"), cuerpo.get("p_pin"), cuerpo.get("p_id"), cuerpo.get("p_accion"))
			"pkh_panel_obras": r = panel_obras(cuerpo.get("p_nombre"), cuerpo.get("p_pin"))
			_: return null  # función que no existe: el servidor de verdad daría un error, y el juego lo toma como sin conexión
		return JSON.parse_string(JSON.stringify(r))  # como llega de verdad: pasado por JSON

	func _clave(nombre) -> String:
		return str(nombre if nombre != null else "").strip_edges().to_lower()

	## pkh_comprobar: 'datos', 'nuevo', 'bloqueada', 'ok' o 'pin' (a los 8 fallos, bloqueada).
	func comprobar(nombre, pin) -> String:
		var clave := _clave(nombre)
		var p := str(pin if pin != null else "")
		if clave.length() < 2 or clave.length() > 12 or p.length() != 4 or not p.is_valid_int() or p.begins_with("-") or p.begins_with("+"):
			return "datos"
		if not cuentas.has(clave):
			return "nuevo"
		var v: Dictionary = cuentas[clave]
		if v["bloqueada"]:
			return "bloqueada"
		if str(v["pin"]) == p:
			v["fallos"] = 0
			return "ok"
		v["fallos"] += 1
		if v["fallos"] >= 8:
			v["bloqueada"] = true
		return "pin"

	func panel_acceso(nombre, pin) -> String:
		var e := comprobar(nombre, pin)
		if e != "ok":
			return e
		if not bool(cuentas[_clave(nombre)]["creador"]):
			return "no_creador"
		return "ok"

	func panel_lista(nombre, pin) -> Dictionary:
		var e := panel_acceso(nombre, pin)
		if e != "ok":
			return {"estado": e}
		var filas: Array = []
		for c in _por_fecha():
			if c["estado"] != "pasado":
				filas.append({"id": c["id"], "titulo": c["titulo"], "resumen": c["resumen"], "aviso": c["aviso"], "sello_beta": c["sello_beta"],
					"en_beta_desde": c["en_beta_desde"], "estado": c["estado"], "vueltas": c["vueltas"], "nota": c["nota"], "decidido_en": c["decidido_en"]})
		var pendiente := false
		var ultimo = null
		for d in decisiones:
			if d["tipo"] == "pasar_a_todos" and d["atendida_en"] == null:
				pendiente = true
			if d["tipo"] == "pasar_a_todos" and d["resultado"] == "hecho" and (ultimo == null or str(d["atendida_en"]) > str(ultimo)):
				ultimo = d["atendida_en"]
		return {"estado": "ok", "cambios": filas, "paso_pendiente": pendiente, "ultimo_paso": ultimo}

	func panel_decidir(nombre, pin, cambio, veredicto, nota) -> Dictionary:
		var e := panel_acceso(nombre, pin)
		var quien := _clave(nombre)
		var v_nota := str(nota if nota != null else "").strip_edges().substr(0, 500)
		if e != "ok":
			return {"estado": e}
		if not (veredicto in ["vale", "a_corregir"]):
			return {"estado": "veredicto"}
		if veredicto == "a_corregir" and v_nota.length() < 3:
			return {"estado": "falta_nota"}
		var hallado := false
		for c in cambios:
			if c["id"] == cambio and c["estado"] != "pasado":
				c["estado"] = veredicto
				c["nota"] = v_nota if veredicto == "a_corregir" else ""
				c["decidido_por"] = quien
				c["decidido_en"] = ahora()
				hallado = true
		if not hallado:
			return {"estado": "no_existe"}
		decisiones.append({"tipo": veredicto, "cambio_id": cambio, "cambios": [], "nota": v_nota, "decidido_por": quien, "decidido_en": ahora(), "atendida_en": null, "resultado": null})
		return {"estado": "ok"}

	func panel_pasar_a_todos(nombre, pin) -> Dictionary:
		var e := panel_acceso(nombre, pin)
		var quien := _clave(nombre)
		if e != "ok":
			return {"estado": e}
		for d in decisiones:
			if d["tipo"] == "pasar_a_todos" and d["atendida_en"] == null:
				return {"estado": "ya_pedido"}
		for c in cambios:
			if c["estado"] in ["por_mirar", "a_corregir"]:
				return {"estado": "faltan_vales"}
		var ids: Array = []
		for c in _por_fecha():
			if c["estado"] == "vale":
				ids.append(c["id"])
		if ids.is_empty():
			return {"estado": "nada"}
		decisiones.append({"tipo": "pasar_a_todos", "cambio_id": null, "cambios": ids, "nota": "", "decidido_por": quien, "decidido_en": ahora(), "atendida_en": null, "resultado": null})
		return {"estado": "ok", "cambios": ids}

	# ---- notas del creador (como 20261213231933_pkh_notas_creador.sql)

	func nota_enviar(nombre, pin, tipo, datos) -> Dictionary:
		var e := panel_acceso(nombre, pin)
		var quien := _clave(nombre)
		var d: Dictionary = datos if typeof(datos) == TYPE_DICTIONARY else {}
		var texto := str(d.get("texto", "") if d.get("texto") != null else "").strip_edges().substr(0, 1000)
		var cambios_n = d.get("cambios", [])
		if e != "ok":
			return {"estado": e}
		if not (tipo in ["mal", "frase", "mapa"]):
			return {"estado": "tipo"}
		if tipo in ["mal", "frase"] and texto.length() < 3:
			return {"estado": "falta_texto"}
		if tipo == "mapa" and (typeof(cambios_n) != TYPE_ARRAY or cambios_n.is_empty() or cambios_n.size() > 400):
			return {"estado": "cambios"}
		var f = d.get("foto")
		if f != null and str(f).length() > 400000:
			return {"estado": "foto_grande"}
		if notas.size() - notas_viejas >= 200:
			return {"estado": "demasiadas"}
		_id_nota += 1
		notas.append({"id": _id_nota, "tipo": tipo, "mapa": str(d.get("mapa", "") if d.get("mapa") != null else "").substr(0, 60),
			"x": int(d["x"]) if typeof(d.get("x")) in [TYPE_INT, TYPE_FLOAT] else null,
			"y": int(d["y"]) if typeof(d.get("y")) in [TYPE_INT, TYPE_FLOAT] else null,
			"contexto": d["contexto"] if typeof(d.get("contexto")) == TYPE_DICTIONARY else {},
			"texto": texto, "cambios": cambios_n if tipo == "mapa" else [], "foto": f,
			"sello_beta": str(d.get("sello_beta", "") if d.get("sello_beta") != null else "").substr(0, 40),
			"decidido_por": quien, "decidido_en": ahora(), "estado": "enviada", "respuesta": "", "atendida_en": null, "atendida_por": null})
		return {"estado": "ok", "id": _id_nota}

	## pkh_instancia_entregar: cualquiera, con o sin partida. Topes al día: 5 por partida, 100 anónimas, 300 en total.
	func instancia_entregar(nombre, pin, asunto, texto, mapa, sello) -> Dictionary:
		var v_texto := str(texto if texto != null else "").strip_edges()
		if not (asunto in ["me_gusta", "algo_falla", "pido_algo"]):
			return {"estado": "asunto"}
		if v_texto.length() < 3:
			return {"estado": "corto"}
		if v_texto.length() > 500:
			return {"estado": "largo"}
		var firma = null
		var recientes: Array = instancias.slice(inst_viejas)
		if str(nombre if nombre != null else "").strip_edges() != "":
			var e := comprobar(nombre, pin)
			if e != "ok":
				return {"estado": e}
			firma = _clave(nombre)
			if recientes.filter(func(i): return i["firma"] == firma).size() >= 5:
				return {"estado": "cupo"}
		elif recientes.filter(func(i): return i["firma"] == null).size() >= 100:
			return {"estado": "cupo"}
		if recientes.size() >= 300:
			return {"estado": "cupo"}
		_id_inst += 1
		instancias.append({"id": _id_inst, "asunto": asunto, "texto": v_texto, "firma": firma, "firma_visible": firma,
			"mapa": str(mapa if mapa != null else "").substr(0, 60), "sello_version": str(sello if sello != null else "").substr(0, 40),
			"creada": ahora(), "leida": false, "al_mac_nota": null})
		return {"estado": "ok"}

	## pkh_sugerencia_enviar («Sugerir aquí» del acceso adelantado): solo partidas marcadas, con nombre y PIN.
	## 10 al día y 20 segundos entre una y otra. Se guarda en la misma tabla que las instancias, con sitio, casilla y canal.
	var adelantadas := {}      ## clave de la partida -> true (la columna partidas.adelantado)
	var espera_activa := false ## true = hace como si la anterior fuera de hace menos de 20 segundos
	func sugerencia_enviar(nombre, pin, datos) -> Dictionary:
		var e := comprobar(nombre, pin)
		if e != "ok":
			return {"estado": e}
		if not adelantadas.has(_clave(nombre)):
			return {"estado": "no_adelantado"}
		if typeof(datos) != TYPE_DICTIONARY or not (datos.get("asunto") in ["mapa", "algo_falla", "idea"]):
			return {"estado": "asunto"}
		var v_texto := str(datos.get("texto", "")).strip_edges()
		if v_texto.length() < 3:
			return {"estado": "corto"}
		if v_texto.length() > 500:
			return {"estado": "largo"}
		var firma = _clave(nombre)
		var mias: Array = instancias.slice(inst_viejas).filter(func(i): return i["firma"] == firma and str(i.get("canal", "")) == "adelantado")
		if mias.size() >= 10:
			return {"estado": "cupo"}
		if espera_activa and not mias.is_empty():
			return {"estado": "espera"}
		_id_inst += 1
		instancias.append({"id": _id_inst, "asunto": datos["asunto"], "texto": v_texto, "firma": firma, "firma_visible": firma,
			"mapa": str(datos.get("mapa", "")).substr(0, 60), "sello_version": str(datos.get("sello", "")).substr(0, 40),
			"sitio": str(datos.get("sitio", "")).substr(0, 60), "x": int(datos.get("x", 0)), "y": int(datos.get("y", 0)), "canal": "adelantado",
			"creada": ahora(), "leida": false, "al_mac_nota": null})
		return {"estado": "ok"}

	# ---- charla del acceso adelantado (migración pkh_charla_adelantado: tabla pkh_charla y partidas.callado_hasta)
	var charla: Array = []       ## filas de pkh_charla: {id, autor, autor_visible, texto, mapa, sitio, aviso, borrada, creada}
	var _id_charla := 0
	var callados := {}           ## clave de la partida -> hasta cuándo (partidas.callado_hasta, en el futuro)
	var visibles := {}           ## clave -> nombre tal como se escribió (partidas.nombre_visible)
	var reac := {}               ## id de mensaje -> {clave: emoji} (pkh_charla_reac)
	var reac_hace := {}          ## ids con reacción puesta en los últimos 2 minutos
	var pings := {}              ## clave -> lo último que dijo (p_datos)
	var jugando_ahora: Array = [] ## claves vistas en los últimos 60 s
	var escriben: Array = []     ## nombres que están escribiendo
	var salas := {}              ## código -> {a, b, cerrada}
	const EMOJIS := ["👍", "😂", "😮", "❤️", "🐗", "🦅"]

	func _visible(clave: String) -> String:
		return str(visibles.get(clave, clave))

	## pkh_charla_fila: un mensaje como lo ve esa partida.
	func charla_fila(m: Dictionary, yo: String) -> Dictionary:
		var resp = null
		for x in charla:
			if m.get("responde_a") == x["id"] and not x["borrada"]:
				resp = {"id": x["id"], "autor": x["autor_visible"], "texto": str(x["texto"]).left(60)}
		var cuenta_e := {}
		for a in reac.get(m["id"], {}):
			var e: String = reac[m["id"]][a]
			if not cuenta_e.has(e):
				cuenta_e[e] = {"emoji": e, "n": 0, "mia": false}
			cuenta_e[e]["n"] += 1
			cuenta_e[e]["mia"] = cuenta_e[e]["mia"] or a == yo
		return {"id": m["id"], "autor": m["autor_visible"], "yo": m["autor"] == yo, "texto": m["texto"], "mapa": m["mapa"], "sitio": m["sitio"], "aviso": m["aviso"], "creada": m["creada"], "adjunto": m.get("adjunto"), "responde": resp, "reacciones": cuenta_e.values()}

	func charla_ping(nombre, pin, datos, desde) -> Dictionary:
		var acc := charla_acceso(nombre, pin)
		if not (acc in ["ok", "creador"]):
			return {"estado": acc}
		var yo := _clave(nombre)
		pings[yo] = datos
		if not jugando_ahora.has(yo):
			jugando_ahora.append(yo)
		var n := 0
		for m in charla:
			if not m["borrada"] and int(m["id"]) > int(desde):
				n += 1
		return {"estado": "ok", "en_el_acceso": adelantadas.size() + 1, "nuevos": n, "escribiendo": escriben.filter(func(x): return x != _visible(yo)),
			"jugando": jugando_ahora.map(func(c): return {"nombre": c, "autor": _visible(c), "donde": pings.get(c)})}

	func charla_reaccionar(nombre, pin, id, emoji) -> Dictionary:
		var acc := charla_acceso(nombre, pin)
		if not (acc in ["ok", "creador"]):
			return {"estado": acc}
		if not EMOJIS.has(emoji):
			return {"estado": "emoji"}
		if not charla.any(func(m): return m["id"] == int(id) and not m["borrada"]):
			return {"estado": "no_existe"}
		var de: Dictionary = reac.get_or_add(int(id), {})
		if de.get(_clave(nombre)) == emoji:
			de.erase(_clave(nombre))
		else:
			de[_clave(nombre)] = emoji
			reac_hace[int(id)] = true
		return {"estado": "ok"}

	## pkh_charla_adjunto_limpio.
	func adjunto_limpio(p) -> Variant:
		if typeof(p) != TYPE_DICTIONARY:
			return null
		if p.get("tipo") == "alimana":
			return {"tipo": "alimana", "especie": str(p.get("especie", "")).left(30), "nivel": clampi(int(p.get("nivel", 1)), 1, 100), "mote": str(p.get("mote", "")).left(14)}
		if p.get("tipo") == "reto" and str(p.get("codigo", "")).length() == 4:
			return {"tipo": "reto", "codigo": p["codigo"], "para": _clave(p.get("para", "")).left(12)}
		return null

	## Las salas de amigos, lo justo para un reto: crear, unirse, recibir (sin mensajes), enviar y cerrar.
	func sala(funcion: String, c: Dictionary) -> Variant:
		var cod := str(c.get("p_codigo", ""))
		if funcion == "pkh_sala_crear":
			cod = ["AB2C", "AB3C", "AB4C", "AB5C"][salas.size() % 4]
			salas[cod] = {"a": str(c["p_nombre"]), "b": "", "cerrada": false}
			return {"estado": "ok", "codigo": cod, "token": "t"}
		if not salas.has(cod) or salas[cod]["cerrada"]:
			return {"estado": "no_existe"}
		match funcion:
			"pkh_sala_unirse":
				if salas[cod]["b"] != "":
					return {"estado": "llena"}
				salas[cod]["b"] = str(c["p_nombre"])
				return {"estado": "ok", "codigo": cod, "token": "t2", "rival": salas[cod]["a"]}
			"pkh_sala_recibir": return {"estado": "ok", "rival": salas[cod]["b"] if salas[cod]["b"] != "" else null, "hace": 0, "mensajes": []}
			"pkh_sala_cerrar": salas[cod]["cerrada"] = true
		return "ok"

	var charla_espera := false   ## true = hace como si el anterior de esa partida fuera de hace menos de 10 segundos

	## pkh_charla_acceso: lo de pkh_comprobar, o 'creador', 'ok' (marcada) o 'no_adelantado'.
	func charla_acceso(nombre, pin) -> String:
		var e := comprobar(nombre, pin)
		if e != "ok":
			return e
		if cuentas[_clave(nombre)]["creador"]:
			return "creador"
		return "ok" if adelantadas.has(_clave(nombre)) else "no_adelantado"

	func charla_enviar(nombre, pin, datos) -> Dictionary:
		var acc := charla_acceso(nombre, pin)
		if not (acc in ["ok", "creador"]):
			return {"estado": acc}
		var d: Dictionary = datos if typeof(datos) == TYPE_DICTIONARY else {}
		var v_texto := str(d.get("texto", "") if d.get("texto") != null else "").strip_edges()
		var v_adj = adjunto_limpio(d.get("adjunto"))
		if v_texto.length() < 1 and v_adj == null:
			return {"estado": "corto"}
		if v_texto.length() > 200:
			return {"estado": "largo"}
		var quien := _clave(nombre)
		var v_aviso: bool = d.get("aviso") == true and acc == "creador"
		if callados.has(quien):
			return {"estado": "callado", "hasta": callados[quien]}
		if acc != "creador":
			var mios: Array = charla.filter(func(m): return m["autor"] == quien)
			if charla_espera and not mios.is_empty():
				return {"estado": "espera"}
			if mios.size() >= 200:
				return {"estado": "cupo"}
		_id_charla += 1
		charla.append({"id": _id_charla, "autor": quien, "autor_visible": str(visibles.get(quien, quien)), "texto": v_texto,
			"mapa": str(d.get("mapa", "") if d.get("mapa") != null else "").substr(0, 60), "sitio": str(d.get("sitio", "") if d.get("sitio") != null else "").substr(0, 60),
			"aviso": v_aviso, "borrada": false, "creada": ahora(), "adjunto": v_adj, "responde_a": d.get("responde_a")})
		return {"estado": "ok", "id": _id_charla}

	func charla_leer(nombre, pin, desde, antes = 0) -> Dictionary:
		var acc := charla_acceso(nombre, pin)
		if not (acc in ["ok", "creador"]):
			return {"estado": acc}
		var yo := _clave(nombre)
		var d := int(desde) if typeof(desde) in [TYPE_INT, TYPE_FLOAT] else 0
		var an := int(antes) if typeof(antes) in [TYPE_INT, TYPE_FLOAT] else 0
		var mensajes: Array = []
		var cambios: Array = []
		var borrados: Array = []
		for m in charla:
			var id := int(m["id"])
			if m["borrada"]:
				if id <= d:
					borrados.append(id)
			elif (id < an) if an > 0 else (id > d):
				mensajes.append(charla_fila(m, yo))
			elif id <= d and reac_hace.has(id) and not (reac.get(id, {}) as Dictionary).is_empty():
				cambios.append(charla_fila(m, yo))
		var avisos: Array = []
		for i in range(charla.size() - 1, -1, -1):
			var m: Dictionary = charla[i]
			if m["aviso"] and not m["borrada"] and avisos.size() < 3:
				avisos.append({"id": m["id"], "autor": m["autor_visible"], "texto": m["texto"], "creada": m["creada"]})
		return {"estado": "ok", "creador": acc == "creador", "ultimo_id": _id_charla, "mensajes": mensajes.slice(maxi(0, mensajes.size() - (50 if an > 0 else 100))), "cambios": cambios, "borrados": borrados, "avisos": avisos}

	func charla_nuevos(nombre, pin, desde) -> Dictionary:
		var acc := charla_acceso(nombre, pin)
		if not (acc in ["ok", "creador"]):
			return {"estado": acc}
		var d := int(desde) if typeof(desde) in [TYPE_INT, TYPE_FLOAT] else 0
		var n := 0
		var aviso = null
		for m in charla:
			if not m["borrada"] and int(m["id"]) > d:
				n += 1
				if m["aviso"]:
					aviso = {"id": m["id"], "texto": m["texto"]}
		return {"estado": "ok", "nuevos": n, "aviso": aviso}

	func charla_moderar(nombre, pin, id, accion) -> Dictionary:
		var acc := charla_acceso(nombre, pin)
		if acc != "creador":
			return {"estado": "no_creador" if acc == "ok" else acc}
		var m := {}
		for una in charla:
			if typeof(id) in [TYPE_INT, TYPE_FLOAT] and int(una["id"]) == int(id):
				m = una
		if m.is_empty():
			return {"estado": "no_existe"}
		match str(accion):
			"borrar": m["borrada"] = true
			"desfijar": m["aviso"] = false
			"callar": callados[m["autor"]] = "2026-12-16T00:50:00+00:00"
			"descallar": callados.erase(m["autor"])
			"a_sugerencias":
				_id_inst += 1
				instancias.append({"id": _id_inst, "asunto": "idea", "texto": str(m["texto"]).substr(0, 500), "firma": m["autor"], "firma_visible": m["autor_visible"],
					"mapa": m["mapa"], "sello_version": "", "sitio": m["sitio"], "x": null, "y": null, "canal": "charla", "creada": ahora(), "leida": false, "al_mac_nota": null})
			_: return {"estado": "accion"}
		return {"estado": "ok"}

	func panel_instancias(nombre, pin) -> Dictionary:
		var e := panel_acceso(nombre, pin)
		if e != "ok":
			return {"estado": e}
		var r := instancias.duplicate()
		r.sort_custom(func(a, b): return str(a["creada"]) > str(b["creada"]))
		var filas: Array = []
		for i in r.slice(0, 60):
			filas.append({"id": i["id"], "asunto": i["asunto"], "texto": i["texto"], "firma": i["firma_visible"] if i["firma_visible"] != null else "Anónimo",
				"mapa": i["mapa"], "sello_version": i["sello_version"], "creada": i["creada"], "leida": i["leida"], "al_mac_nota": i["al_mac_nota"],
				"sitio": i.get("sitio"), "x": i.get("x"), "y": i.get("y"), "canal": i.get("canal")})
		return {"estado": "ok", "nuevas": instancias.filter(func(i): return not i["leida"]).size(), "instancias": filas}

	func panel_instancia_marcar(nombre, pin, id, accion) -> Dictionary:
		var e := panel_acceso(nombre, pin)
		if e != "ok":
			return {"estado": e}
		for i in instancias:
			if typeof(id) in [TYPE_INT, TYPE_FLOAT] and int(i["id"]) == int(id):
				if accion == "leido":
					i["leida"] = true
				elif accion == "al_mac":
					if i["al_mac_nota"] != null:
						return {"estado": "ya_mandada"}
					_id_nota += 1
					notas.append({"id": _id_nota, "tipo": "instancia", "mapa": i["mapa"], "x": null, "y": null,
						"contexto": {"instancia_id": i["id"], "asunto": i["asunto"], "firma": i["firma_visible"] if i["firma_visible"] != null else "Anónimo", "sello_version": i["sello_version"]},
						"texto": ("Instancia de un jugador (%s): %s" % [i["asunto"], i["texto"]]).substr(0, 1000), "cambios": [], "foto": null, "sello_beta": "",
						"decidido_por": _clave(nombre), "decidido_en": ahora(), "estado": "enviada", "respuesta": "", "atendida_en": null, "atendida_por": null})
					i["leida"] = true
					i["al_mac_nota"] = _id_nota
				else:
					return {"estado": "accion"}
				return {"estado": "ok"}
		return {"estado": "no_existe"}

	func panel_obras(nombre, pin) -> Dictionary:
		var e := panel_acceso(nombre, pin)
		if e != "ok":
			return {"estado": e}
		var orden := ["parado", "en_beta", "en_marcha", "pedido", "para_todos"]
		var r := obras.duplicate()
		r.sort_custom(func(a, b): return orden.find(a["estado"]) < orden.find(b["estado"]) if a["estado"] != b["estado"] else str(a["estado_desde"]) > str(b["estado_desde"]))
		var al_dia = null
		for o in obras:
			if al_dia == null or str(o["actualizado"]) > str(al_dia):
				al_dia = o["actualizado"]
		var filas: Array = []
		for o in r:
			filas.append({"id": o["id"], "titulo": o["titulo"], "resumen": o["resumen"], "estado": o["estado"], "motivo": o["motivo"], "pedido_en": o["pedido_en"], "estado_desde": o["estado_desde"]})
		return {"estado": "ok", "puesto_al_dia": al_dia, "obras": filas}

	func panel_notas(nombre, pin) -> Dictionary:
		var e := panel_acceso(nombre, pin)
		if e != "ok":
			return {"estado": e}
		var r := notas.duplicate()
		r.sort_custom(func(a, b): return str(a["decidido_en"]) > str(b["decidido_en"]))
		var filas: Array = []
		for n in r.slice(0, 40):
			filas.append({"id": n["id"], "tipo": n["tipo"], "mapa": n["mapa"], "x": n["x"], "y": n["y"], "contexto": n["contexto"], "texto": n["texto"],
				"n_cambios": n["cambios"].size(), "tiene_foto": n["foto"] != null, "decidido_en": n["decidido_en"], "estado": n["estado"],
				"respuesta": n["respuesta"], "atendida_en": n["atendida_en"]})
		return {"estado": "ok", "notas": filas}

	func panel_nota_foto(nombre, pin, id) -> Dictionary:
		var e := panel_acceso(nombre, pin)
		if e != "ok":
			return {"estado": e}
		for n in notas:
			if typeof(id) in [TYPE_INT, TYPE_FLOAT] and int(n["id"]) == int(id):
				return {"estado": "ok", "foto": n["foto"]}
		return {"estado": "ok", "foto": null}

	## Lo que hace el Mac al atender una nota (para montar la prueba).
	func atender(id: int, estado: String, respuesta: String) -> void:
		for n in notas:
			if int(n["id"]) == id:
				n["estado"] = estado
				n["respuesta"] = respuesta
				n["atendida_en"] = ahora()
				n["atendida_por"] = "mac"

	func nota(id: int) -> Dictionary:
		for n in notas:
			if int(n["id"]) == id:
				return n
		return {}

	func _por_fecha() -> Array:
		var r := cambios.duplicate()
		r.sort_custom(func(a, b): return str(a["en_beta_desde"]) < str(b["en_beta_desde"]))
		return r

	# Lo que hace el Mac con su acceso de administrador (para montar la prueba).
	func alta(id: String, titulo: String, resumen: String, aviso: String, desde: String, vueltas: int = 0) -> void:
		cambios.append({"id": id, "titulo": titulo, "resumen": resumen, "aviso": aviso, "sello_beta": "14-12 00:08", "en_beta_desde": desde,
			"estado": "por_mirar", "vueltas": vueltas, "nota": "", "decidido_por": null, "decidido_en": null})

	func cuenta(nombre: String, pin: String, creador: bool) -> void:
		cuentas[nombre] = {"pin": pin, "creador": creador, "fallos": 0, "bloqueada": false}

	func fila(id: String) -> Dictionary:
		for c in cambios:
			if c["id"] == id:
				return c
		return {}

# ---------------------------------------------------------------- la prueba

const NOMBRE := "probeta"   ## cuenta de mentira: solo existe en el servidor simulado
const PIN := "4821"

var P
var M
var S: Servidor
var fallos := 0
var largo_titulo := ""
var largo_resumen := ""
var largo_aviso := ""

func _ready() -> void:
	P = get_parent()
	M = P.mundo
	_correr.call_deferred()

func cuadros(n: int = 2) -> void:
	for i in n:
		await get_tree().process_frame

func comprobar(cond: bool, que: String) -> void:
	print(("OK     " if cond else "FALLO  ") + que)
	if not cond:
		fallos += 1

func foto(nombre: String) -> void:
	if not Partida.args.has("cap") or DisplayServer.get_name() == "headless":
		return
	await cuadros(5)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(str(Partida.args["cap"]).path_join(str(Partida.args.get("pref", "")) + nombre + ".png"))

func arriba() -> Variant:
	return P.pila.back() if not P.pila.is_empty() else null

func pulsar(a: String) -> void:
	P.pulsar(a)
	await cuadros()

func en_lista() -> bool:
	var t = arriba()
	return (t is Dialogo or t is MenuPausa) and not t.opciones.is_empty() and t._ultima()

func pasar_textos() -> void:
	for i in 100:
		var t = arriba()
		if t == null or not ((t is Dialogo or t is MenuPausa)) or en_lista():
			return
		await pulsar("aceptar")

func opciones() -> Array:
	return arriba().opciones if en_lista() else []

func elige(empieza: String) -> bool:
	await pasar_textos()
	if not en_lista():
		return false
	var t = arriba()
	for k in t.opciones.size():
		if str(t.opciones[k]).begins_with(empieza):
			t.sel = k
			await pulsar("aceptar")
			await cuadros(3)
			return true
	return false

func panel() -> Variant:
	var t = arriba()
	return t if t != null and t.get_script() == PanelBeta else null

func zona(p, id: String) -> bool:
	if id.contains(":") and p.fase == "lista" and not ids_zonas(p).has(id):
		await _a_la_vista(p, int(id.split(":")[1]))  # como haría la persona: corre la lista hasta ver esos botones
	var r: bool = p.pulsar_zona(id)
	await cuadros(3)
	return r

func ids_zonas(p) -> Array:
	var r: Array = []
	for z in p.zonas():
		r.append(str(z["id"]))
	return r

func montar() -> void:
	S = Servidor.new()
	S.cuenta(NOMBRE, PIN, true)
	S.cuenta("normal", "1111", false)
	largo_titulo = "Título de sesenta letras para ver que cabe en la tarjeta ya"
	while largo_titulo.length() < 60:
		largo_titulo += "!"
	largo_resumen = ""
	while largo_resumen.length() < 400:
		largo_resumen += "Resumen largo de cuatrocientas letras para ajustar líneas. "
	largo_resumen = largo_resumen.substr(0, 400)
	largo_aviso = ""
	while largo_aviso.length() < 300:
		largo_aviso += "Aviso largo de trescientas letras, también ajustado. "
	largo_aviso = largo_aviso.substr(0, 300)
	S.alta("laboratorio-combates", "Laboratorio de combates", "Menú > Creador: equipo y rival de prueba, combates fijos, números de cada golpe.", "", "2026-12-13T22:16:00+00:00")
	S.alta("casas-caceres", "Casas de Cáceres", "Tres casas menos; cinco con interior y misión secundaria (frutería, Petra, posada, palacio, halconera).", "Aldonza sale en dos sitios tras ganarle.", "2026-12-13T23:08:00+00:00")
	S.alta("dibujos-normales", "Dibujos normales", "Alimañas con los dibujos nuevos en combate y en el equipo.", "", "2026-12-13T23:09:00+00:00")
	S.alta("textos-maximos", largo_titulo, largo_resumen, largo_aviso, "2026-12-13T23:20:00+00:00")
	S.alta("obstaculos", "Obstáculos sólidos", "Lo que parece sólido lo es: las piedras de adorno ya no se pisan.", "", "2026-12-13T23:30:00.123456+00:00", 1)
	S.alta("ruta-alcantara", "Ruta de Alcántara", "Mapas con barreras, entrenadores que te ven y el barquero en el puente.", "El Mac avisa: los textos de la ruta son provisionales.", "2026-12-13T23:40:00+00:00")
	S.alta("sin-resumen", "Cambio sin resumen", "", "", "2026-12-13T23:50:00+00:00")
	PanelBeta.servidor = S.llamar
	PanelBeta.desfase_min = 60  # hora de Madrid en invierno, fija para la prueba

func _correr() -> void:
	await cuadros(6)
	await pulsar("aceptar")  # Continuar
	await pasar_textos()
	await cuadros(4)
	comprobar(P.pila.is_empty() and M.visible, "partida cargada, en el mundo")
	comprobar(not Nube.activa(), "la prueba no tiene red: Nube.activa() es falso")
	var nube_antes = Partida.datos.get("nube")
	montar()
	await _sin_marca()
	await _con_marca()
	await _errores()
	await _reparto()
	# Deja todo como estaba.
	PanelBeta.servidor = Callable()
	PanelBeta.desfase_min = PanelBeta.NADA
	Nube.creador = false
	if nube_antes == null:
		Partida.datos.erase("nube")
	else:
		Partida.datos["nube"] = nube_antes
	print("RESULTADO: %s (%d fallos)" % ["BIEN" if fallos == 0 else "MAL", fallos])
	get_tree().quit(0 if fallos == 0 else 1)

# ---------------------------------------------------------------- sin la marca: ni opción ni llamadas

func _sin_marca() -> void:
	Nube.creador = false
	Partida.datos["nube"] = {"nombre": NOMBRE, "pin": PIN}  # aunque tuviera el nombre y el PIN buenos en memoria
	P.abrir_menu()
	await cuadros(4)
	var ops: Array = opciones()
	comprobar(not ops.is_empty() and not ops.has("Creador") and not ops.has("Panel de la beta"), "sin la marca, el menú no tiene «Creador» ni «Panel de la beta»: %s" % str(ops))
	await pulsar("cancelar")
	await cuadros(3)
	var r: bool = await Creador.menu(P)
	comprobar(not r and P.pila.is_empty(), "sin la marca, el menú del creador no se abre aunque se le llame")
	await PanelBeta.abrir(P)
	comprobar(P.pila.is_empty() and panel() == null, "sin la marca, el panel no se abre aunque se le llame")
	var l: Dictionary = await PanelBeta.lista()
	var d: String = await PanelBeta.decidir("casas-caceres", "vale")
	var d2: String = await PanelBeta.decidir("casas-caceres", "a_corregir", "una nota cualquiera")
	var t: String = await PanelBeta.pasar_a_todos()
	var c: Dictionary = await PanelBeta.llamar("lista")
	comprobar(l["estado"] == "apagado" and l["cambios"].is_empty() and d == "apagado" and d2 == "apagado" and t == "apagado" and c["estado"] == "apagado", "sin la marca, lista, decidir y pasar a todos contestan «apagado»")
	comprobar(S.llamadas.size() == 0, "sin la marca no se ha hecho NINGUNA llamada al servidor (%d)" % S.llamadas.size())
	comprobar(S.fila("casas-caceres")["estado"] == "por_mirar" and S.decisiones.is_empty(), "y en el servidor no ha cambiado nada")
	# Con la marca pero con una sala de amigos abierta: apagado también.
	Nube.creador = true
	Red.activo = true
	await PanelBeta.abrir(P)
	var l2: Dictionary = await PanelBeta.lista()
	var t2: String = await PanelBeta.pasar_a_todos()
	comprobar(P.pila.is_empty() and l2["estado"] == "apagado" and t2 == "apagado" and S.llamadas.size() == 0, "con una sala de amigos abierta el panel está apagado y no llama (%d llamadas)" % S.llamadas.size())
	Red.activo = false
	# Con la marca pero sin nombre y PIN en la partida: no hay con qué llamar.
	Partida.datos.erase("nube")
	var l3: Dictionary = await PanelBeta.lista()
	comprobar(l3["estado"] == "sin_cuenta" and S.llamadas.size() == 0 and PanelBeta.mensaje("sin_cuenta").contains("nombre y PIN"), "con la marca pero sin nombre y PIN guardados: «sin_cuenta», sin llamar")
	Nube.creador = false

# ---------------------------------------------------------------- con la marca

func _con_marca() -> void:
	Nube.creador = true
	Creador.preparar()
	Partida.datos["nube"] = {"nombre": NOMBRE, "pin": PIN}
	P.abrir_menu()
	await cuadros(4)
	comprobar(opciones().has("Creador"), "con la marca, el menú tiene «Creador»")
	await elige("Creador")
	comprobar(opciones().has("Panel de la beta") and opciones().size() <= 13, "el menú del creador tiene «Panel de la beta» (%d opciones)" % opciones().size())
	await foto("0_menu_creador")
	await elige("Panel de la beta")
	await cuadros(4)
	var p = panel()
	comprobar(p != null and p.fase == "lista", "se abre el panel y enseña la lista")
	if p == null:
		return
	comprobar(S.llamadas.filter(func(x): return x != "pkh_charla_ping") == ["pkh_panel_lista", "pkh_panel_instancias"], "abrirlo pide la lista y las instancias nuevas, nada más: %s" % str(S.llamadas))
	comprobar(p.cambios.size() == 7 and p.plan()["tarjetas"].size() == 7, "la lista trae los 7 cambios, una tarjeta por cambio")
	comprobar(str(p.cambios[0]["id"]) == "laboratorio-combates" and str(p.cambios[6]["id"]) == "sin-resumen", "en el orden en que entraron en la beta")
	var sello := PanelBeta.sello_propio()
	comprobar(sello != "" and p.texto_version.contains(sello) and p.texto_version.contains("Todos tienen: —"), "arriba, el sello de esta versión (%s) y, en ordenador, «Todos tienen: —»: «%s»" % [sello, p.texto_version])
	comprobar(PanelBeta.sello_legible("12132259") == "13-12 22:59" and PanelBeta.sello_legible("x") == "" and PanelBeta.sello_de_todos() == "", "el sello de la estable se lee del nombre del paquete (12132259 -> 13-12 22:59); fuera del navegador no hay")
	comprobar(PanelBeta.fecha("2026-12-13T22:16:00+00:00") == "13-12 23:16" and PanelBeta.fecha("2026-12-13T23:30:00.123456+00:00") == "14-12 00:30" and PanelBeta.fecha("2026-12-14T00:16:00+01:00") == "14-12 00:16", "las fechas del servidor salen en hora local: 13-12 23:16")
	var textos0 := _textos_tarjeta(p, 1)
	comprobar(textos0.has("Casas de Cáceres") and textos0.has("POR MIRAR") and textos0.has("En beta desde el 14-12 00:08") and textos0.has("El Mac avisa: Aldonza sale en dos sitios tras ganarle."), "la tarjeta lleva título, chapa, «en beta desde», resumen y el aviso: %s" % str(textos0))
	comprobar(_color_de(p, 1, "El Mac avisa: Aldonza sale en dos sitios tras ganarle.") == PanelBeta.TEMA["aviso"], "el aviso va en teja oscuro (rojo)")
	comprobar(_textos_tarjeta(p, 5).has("El Mac avisa: los textos de la ruta son provisionales."), "si el aviso ya empieza por «El Mac avisa», no se repite")
	comprobar(_textos_tarjeta(p, 4).has("El Mac lo ha corregido (1). Míralo y vuelve a decidir."), "un cambio que vuelve corregido lo dice")
	comprobar(not p.encendido() and PanelBeta.cuenta(p.cambios) == {"total": 7, "vale": 0, "por_mirar": 7, "a_corregir": 0}, "botón grande apagado: 0 de 7 con «Vale»")
	comprobar(p.texto_pie() == "0 de 7 con «Vale». Se enciende cuando estén todos.", "y lo dice debajo: «%s»" % p.texto_pie())
	await foto("1_lista")

	# «Vale» en uno
	var antes := S.llamadas.size()
	comprobar(await zona(p, "vale:0"), "se toca «Vale» en el primero")
	comprobar(S.llamadas.size() == antes + 1 and S.llamadas[-1] == "pkh_panel_decidir", "una llamada a pkh_panel_decidir")
	comprobar(S.fila("laboratorio-combates")["estado"] == "vale" and S.fila("laboratorio-combates")["decidido_por"] == NOMBRE and S.decisiones.size() == 1 and S.decisiones[0]["tipo"] == "vale" and S.decisiones[0]["cambio_id"] == "laboratorio-combates", "el servidor lo tiene en «vale», decidido por la cuenta, y hay una decisión apuntada")
	comprobar(p.cambios[0]["estado"] == "vale" and _textos_tarjeta(p, 0).has("VALE") and p.fase == "lista", "la tarjeta pasa a VALE")
	comprobar(not p.encendido() and p.texto_pie().begins_with("1 de 7"), "botón grande sigue apagado: «%s»" % p.texto_pie())

	# «A corregir» sin nota y con nota corta: no se manda
	comprobar(await zona(p, "corregir:1") and p.fase == "nota" and p.nota_de == 1, "«A corregir» abre el cuadro de la nota")
	comprobar(ids_zonas(p).has("mandar") and ids_zonas(p).has("cancelar") and not ids_zonas(p).has("vale:0"), "con el cuadro abierto solo se tocan «Mandar al Mac» y «Cancelar»: %s" % str(ids_zonas(p)))
	await foto("2_nota_vacia")
	antes = S.llamadas.size()
	await zona(p, "mandar")
	comprobar(S.llamadas.size() == antes and p.fase == "nota" and p.nota_error != "" and S.fila("casas-caceres")["estado"] == "por_mirar", "sin nota no se manda nada y el cuadro lo dice: «%s»" % p.nota_error)
	p.poner_nota("  ab  ")
	await zona(p, "mandar")
	comprobar(S.llamadas.size() == antes and p.fase == "nota" and p.nota_error != "", "con dos letras tampoco se manda")
	await foto("2b_nota_falta")
	var crudo: Dictionary = await PanelBeta.llamar("decidir", {"p_cambio": "casas-caceres", "p_veredicto": "a_corregir", "p_nota": " ab "})
	comprobar(crudo["estado"] == "falta_nota" and S.fila("casas-caceres")["estado"] == "por_mirar", "y si llegara al servidor, este contesta «falta_nota» y no cambia nada")
	await zona(p, "cancelar")
	comprobar(p.fase == "lista" and p.cambios[1]["estado"] == "por_mirar", "«Cancelar» cierra el cuadro sin decidir nada")

	# «A corregir» con nota
	await zona(p, "corregir:1")
	var nota := "Aldonza sale dos veces: que se quede solo en la halconera. La frutera habla demasiado."
	p.poner_nota(nota)
	await foto("3_nota_escrita")
	antes = S.llamadas.size()
	await zona(p, "mandar")
	comprobar(S.llamadas.size() == antes + 1 and S.fila("casas-caceres")["estado"] == "a_corregir" and S.fila("casas-caceres")["nota"] == nota, "con nota, el servidor lo tiene «a_corregir» con la nota")
	comprobar(S.decisiones[-1]["tipo"] == "a_corregir" and S.decisiones[-1]["nota"] == nota and S.decisiones[-1]["decidido_por"] == NOMBRE, "y la decisión queda apuntada con la nota y la cuenta")
	comprobar(p.fase == "lista" and p.cambios[1]["estado"] == "a_corregir" and _textos_tarjeta(p, 1).has("A CORREGIR") and _textos_tarjeta(p, 1).has("Tu nota: " + nota), "la tarjeta pasa a A CORREGIR y enseña la nota")
	await foto("4_tres_estados")
	# Nota de más de 500 letras: se manda recortada a 500
	var larga := ""
	while larga.length() < 620:
		larga += "Nota muy larga que pasa de quinientas letras. "
	await _a_la_vista(p, 2)
	await zona(p, "corregir:2")
	p.poner_nota(larga)
	await zona(p, "mandar")
	var guardada := str(S.fila("dibujos-normales")["nota"])
	comprobar(guardada.length() in [499, 500] and larga.begins_with(guardada) and str(p.cambios[2]["nota"]) == guardada, "una nota de %d letras se queda en 500" % larga.length())
	await _a_la_vista(p, 2)
	await zona(p, "vale:2")
	comprobar(S.fila("dibujos-normales")["estado"] == "vale" and S.fila("dibujos-normales")["nota"] == "" and p.cambios[2]["nota"] == "", "cambiar de idea a «Vale» borra la nota")

	# Botón grande apagado mientras quede algo por mirar o a corregir
	for i in [3, 4, 5, 6]:
		await _a_la_vista(p, i)
		await zona(p, "vale:%d" % i)
	var n: Dictionary = PanelBeta.cuenta(p.cambios)
	comprobar(n["vale"] == 6 and n["a_corregir"] == 1 and not p.encendido(), "con 6 en «Vale» y 1 a corregir, el botón grande sigue apagado")
	antes = S.llamadas.size()
	await zona(p, "pasar")
	await pulsar("abajo")
	comprobar(p.fase == "lista" and S.llamadas.size() == antes, "tocar el botón apagado no hace nada ni llama")
	var directo: String = await PanelBeta.pasar_a_todos()
	comprobar(directo == "faltan_vales" and S.decisiones[-1]["tipo"] != "pasar_a_todos", "y si se pidiera igualmente, el servidor contesta «faltan_vales»")
	await _a_la_vista(p, 1)
	await foto("5_boton_apagado")
	await zona(p, "vale:1")
	comprobar(p.encendido() and p.texto_pie() == "7 de 7 con «Vale»", "todo en «Vale»: el botón grande se enciende («%s»)" % p.texto_pie())
	await foto("6_boton_encendido")

	# Confirmación
	antes = S.llamadas.size()
	comprobar(await zona(p, "pasar") and p.fase == "confirmar", "el botón grande pide confirmación")
	comprobar(PanelBeta.TEXTOS["confirmar_texto"] == "Esto lo verán todas las partidas, también tu «blanco»." and S.llamadas.size() == antes, "con el texto «Esto lo verán todas las partidas, también tu «blanco».», sin llamar todavía")
	await foto("7_confirmacion")
	await zona(p, "no")
	comprobar(p.fase == "lista" and S.llamadas.size() == antes and p.encendido(), "«Todavía no» lo deja como estaba, sin llamar")
	await zona(p, "pasar")
	await zona(p, "si")
	var ultima: Dictionary = S.decisiones[-1]
	comprobar(S.llamadas.size() == antes + 1 and ultima["tipo"] == "pasar_a_todos" and ultima["cambios"].size() == 7 and ultima["decidido_por"] == NOMBRE, "«Sí, a todos» deja en el servidor la petición con los 7 cambios")
	comprobar(p.fase == "aviso" and p.aviso_titulo == "Pedido: el Mac lo pasa en su próxima vuelta", "y enseña «%s»" % p.aviso_titulo)
	await foto("8_pedido")
	await zona(p, "cerrar_aviso")
	comprobar(p.fase == "lista" and p.paso_pendiente and not p.encendido() and p.texto_pie() == "Pedido: el Mac lo pasa en su próxima vuelta", "después el botón grande queda apagado con «Pedido…» debajo")
	await foto("9_pedido_pie")
	var otra: String = await PanelBeta.pasar_a_todos()
	comprobar(otra == "ya_pedido" and _cuantas("pasar_a_todos") == 1, "pedirlo otra vez contesta «ya_pedido» y no apunta otra petición")

	# Volver
	await pulsar("cancelar")
	await cuadros(4)
	comprobar(panel() == null and en_lista() and opciones().has("Panel de la beta"), "«Volver» cierra el panel y vuelve al menú del creador")
	comprobar(P.tactil == null or _pies() == 0, "y no deja nada puesto en la franja de abajo")
	# Al volver a entrar, la lista sale del servidor con lo decidido.
	await elige("Panel de la beta")
	await cuadros(4)
	p = panel()
	comprobar(p != null and p.fase == "lista" and PanelBeta.cuenta(p.cambios)["vale"] == 7 and p.paso_pendiente and not p.encendido(), "al volver a entrar: 7 en «Vale» y el paso pedido, botón apagado")
	# El Mac atiende la petición: los cambios pasan y la lista queda vacía.
	for c in S.cambios:
		c["estado"] = "pasado"
	S.decisiones[-1]["atendida_en"] = "2026-12-14T01:30:00+00:00"
	S.decisiones[-1]["resultado"] = "hecho"
	await p.cargar()
	await cuadros(3)
	comprobar(p.cambios.is_empty() and not p.paso_pendiente and not p.encendido() and p.texto_pie() == "No hay nada pendiente en la beta. Último paso a todos: 14-12 02:30.", "cuando el Mac lo ha pasado: lista vacía y «%s»" % p.texto_pie())
	await foto("10_pasado")
	var nada: String = await PanelBeta.pasar_a_todos()
	comprobar(nada == "nada", "sin cambios, pedir el paso contesta «nada»")
	await pulsar("cancelar")
	await cuadros(3)
	await pulsar("cancelar")
	await pulsar("cancelar")
	await cuadros(4)
	comprobar(P.pila.is_empty() and not M.bloqueado, "se cierra todo y se vuelve al mundo")

func _cuantas(tipo: String) -> int:
	var n := 0
	for d in S.decisiones:
		if d["tipo"] == tipo:
			n += 1
	return n

func _pies() -> int:
	var n := 0
	for h in P.tactil.get_children():
		if h != P.panel and h is Control and not h.is_queued_for_deletion() and h.get_script() == null and h.draw.get_connections().size() > 0:
			n += 1
	return n

func _textos_tarjeta(p, i: int) -> Array:
	var r: Array = []
	for pz in p.plan()["tarjetas"][i]["piezas"]:
		r.append(str(pz["texto"]))
	return r

func _color_de(p, i: int, texto: String) -> Variant:
	for pz in p.plan()["tarjetas"][i]["piezas"]:
		if str(pz["texto"]) == texto:
			return pz.get("color")
	return null

## Corre la lista hasta que los botones de esa tarjeta se ven.
func _a_la_vista(p, i: int) -> void:
	var pl: Dictionary = p.plan()
	var r: Rect2 = pl["tarjetas"][i]["r"]
	var alto: float = pl["vista"].size.y
	p.desplazo = clampf(r.end.y - alto + 4.0, 0.0, maxf(0.0, float(pl["alto_contenido"]) - alto))
	p._repintar()
	await cuadros(2)

# ---------------------------------------------------------------- cada estado de error

func _abrir_panel() -> Variant:
	P.abrir_menu()
	await cuadros(4)
	await elige("Creador")
	await elige("Panel de la beta")
	await cuadros(4)
	return panel()

func _cerrar_todo() -> void:
	for i in 8:
		if P.pila.is_empty():
			break
		await pulsar("cancelar")
		await cuadros(2)

func _errores() -> void:
	montar()  # servidor nuevo, con sus 7 cambios por mirar
	Nube.creador = true
	# Todos los estados tienen un mensaje propio, en español, que no es el nombre del estado.
	var vistos := {}
	var bien := true
	for e in ["pin", "bloqueada", "nuevo", "datos", "no_creador", "falta_nota", "no_existe", "ya_pedido", "faltan_vales", "nada", "veredicto", "sin_conexion", "sin_cuenta", "apagado"]:
		var m := PanelBeta.mensaje(e)
		bien = bien and m.length() > 25 and m != e and not vistos.has(m) and PanelBeta.MENSAJES.has(e)
		vistos[m] = true
	comprobar(bien and PanelBeta.mensaje("otra_cosa").contains("otra_cosa"), "cada estado (ok aparte) tiene su mensaje en español, distinto de los demás; uno desconocido también se explica")

	# Al abrir: la lista no se puede pedir -> cuadro de error, sin romperse. Uno por cada estado de acceso.
	var casos := [
		["pin", {"nombre": NOMBRE, "pin": "0000"}, false],
		["nuevo", {"nombre": "nadie", "pin": PIN}, false],
		["datos", {"nombre": NOMBRE, "pin": "12"}, false],
		["no_creador", {"nombre": "normal", "pin": "1111"}, false],
		["sin_conexion", {"nombre": NOMBRE, "pin": PIN}, true],
	]
	for caso in casos:
		Partida.datos["nube"] = caso[1]
		S.cortado = caso[2]
		var p = await _abrir_panel()
		var ok: bool = p != null and p.fase == "error" and p.error_estado == caso[0] and p.cambios.is_empty() and not p.encendido()
		var antes := S.llamadas.size()
		if p != null:
			await zona(p, "vale:0")
			await zona(p, "pasar")
			ok = ok and S.llamadas.size() == antes and ids_zonas(p) == ["reintentar", "volver"]
			if caso[0] == "sin_conexion":
				await foto("11_sin_conexion")
				S.cortado = false
				await zona(p, "reintentar")
				ok = ok and p.fase == "lista" and p.cambios.size() == 7
		comprobar(ok, "al abrir con «%s»: cuadro con «%s» y nada que decidir%s" % [caso[0], PanelBeta.mensaje(caso[0]), "; «Reintentar» lo arregla al volver la conexión" if caso[0] == "sin_conexion" else ""])
		await _cerrar_todo()
	S.cortado = false
	# Bloqueada: ocho PIN malos seguidos bloquean la cuenta en el servidor (como pkh_comprobar).
	Partida.datos["nube"] = {"nombre": NOMBRE, "pin": "0000"}
	var ultimo := ""
	for i in 8:
		ultimo = (await PanelBeta.lista())["estado"]
	Partida.datos["nube"] = {"nombre": NOMBRE, "pin": PIN}
	var bloq: Dictionary = await PanelBeta.lista()
	var bloq2: String = await PanelBeta.decidir("casas-caceres", "vale")
	var bloq3: String = await PanelBeta.pasar_a_todos()
	comprobar(ultimo == "pin" and bloq["estado"] == "bloqueada" and bloq2 == "bloqueada" and bloq3 == "bloqueada" and S.fila("casas-caceres")["estado"] == "por_mirar", "tras 8 PIN equivocados la cuenta queda «bloqueada» también con el PIN bueno, y no se decide nada")
	var pb = await _abrir_panel()
	comprobar(pb != null and pb.fase == "error" and pb.error_estado == "bloqueada", "y el panel lo dice: «%s»" % PanelBeta.mensaje("bloqueada"))
	await _cerrar_todo()
	S.cuentas[NOMBRE]["bloqueada"] = false
	S.cuentas[NOMBRE]["fallos"] = 0

	# Con la lista abierta, errores al decidir: aviso claro y la pantalla sigue.
	var p2 = await _abrir_panel()
	comprobar(p2 != null and p2.fase == "lista" and p2.cambios.size() == 7, "panel abierto otra vez con sus 7 cambios")
	if p2 == null:
		return
	# no_existe: el cambio se ha pasado o retirado mientras tanto
	S.fila("laboratorio-combates")["estado"] = "pasado"
	await zona(p2, "vale:0")
	comprobar(p2.fase == "aviso" and p2.aviso_texto == PanelBeta.mensaje("no_existe") and p2.cambios.size() == 6 and str(p2.cambios[0]["id"]) == "casas-caceres", "«no_existe»: lo avisa y pone la lista al día (quedan %d)" % p2.cambios.size())
	await foto("12_aviso_no_existe")
	await pulsar("aceptar")
	comprobar(p2.fase == "lista", "el aviso se cierra con aceptar")
	# sin conexión al decidir
	S.cortado = true
	await zona(p2, "vale:0")
	comprobar(p2.fase == "aviso" and p2.aviso_texto == PanelBeta.mensaje("sin_conexion") and p2.cambios[0]["estado"] == "por_mirar" and S.fila("casas-caceres")["estado"] == "por_mirar", "sin conexión al decidir: lo avisa y la tarjeta no cambia")
	await zona(p2, "cerrar_aviso")
	# sin conexión al mandar una nota: el cuadro de la nota se cierra con aviso, sin romperse
	await zona(p2, "corregir:0")
	p2.poner_nota("No se ve la puerta de la posada.")
	await zona(p2, "mandar")
	comprobar(p2.fase == "aviso" and p2.aviso_texto == PanelBeta.mensaje("sin_conexion") and p2.cambios[0]["estado"] == "por_mirar", "sin conexión al mandar la nota: lo avisa y no cambia nada")
	await zona(p2, "cerrar_aviso")
	S.cortado = false
	# pin / no_creador a media sesión (la cuenta cambia en el servidor)
	S.cuentas[NOMBRE]["creador"] = false
	await zona(p2, "vale:0")
	comprobar(p2.fase == "aviso" and p2.aviso_texto == PanelBeta.mensaje("no_creador") and S.fila("casas-caceres")["estado"] == "por_mirar", "si el servidor ya no da la marca: «no_creador» y no se decide nada, aunque el juego crea que es creador")
	await zona(p2, "cerrar_aviso")
	S.cuentas[NOMBRE]["creador"] = true
	S.cuentas[NOMBRE]["pin"] = "9999"
	await zona(p2, "vale:0")
	comprobar(p2.fase == "aviso" and p2.aviso_texto == PanelBeta.mensaje("pin") and S.fila("casas-caceres")["estado"] == "por_mirar", "con el PIN cambiado en el servidor: «pin» y no se decide nada")
	await zona(p2, "cerrar_aviso")
	S.cuentas[NOMBRE]["pin"] = PIN
	# veredicto raro: ni se manda; y el servidor lo rechazaría
	var antes := S.llamadas.size()
	var raro: String = await PanelBeta.decidir("casas-caceres", "publicar")
	var raro2: Dictionary = await PanelBeta.llamar("decidir", {"p_cambio": "casas-caceres", "p_veredicto": "publicar", "p_nota": ""})
	comprobar(raro == "veredicto" and S.llamadas.size() == antes + 1 and raro2["estado"] == "veredicto", "un veredicto que no es vale ni a_corregir no se manda; el servidor contestaría «veredicto»")
	# faltan_vales: la pantalla cree que está todo en vale, pero en el servidor ha entrado un cambio nuevo
	for i in p2.cambios.size():
		await _a_la_vista(p2, i)
		await zona(p2, "vale:%d" % i)
	comprobar(p2.encendido(), "todo en «Vale»: botón encendido")
	S.alta("nuevo-de-ultima-hora", "Cambio de última hora", "Ha entrado en la beta mientras mirabas.", "", "2026-12-14T00:50:00+00:00")
	await zona(p2, "pasar")
	await zona(p2, "si")
	comprobar(p2.fase == "aviso" and p2.aviso_texto == PanelBeta.mensaje("faltan_vales") and p2.cambios.size() == 7 and not p2.encendido() and _cuantas("pasar_a_todos") == 0, "«faltan_vales»: lo avisa, la lista se pone al día (7) y el botón se apaga; no hay petición")
	await zona(p2, "cerrar_aviso")
	# ya_pedido: otra sesión lo pidió antes
	await _a_la_vista(p2, 6)
	await zona(p2, "vale:6")
	S.decisiones.append({"tipo": "pasar_a_todos", "cambio_id": null, "cambios": [], "nota": "", "decidido_por": NOMBRE, "decidido_en": S.ahora(), "atendida_en": null, "resultado": null})
	await zona(p2, "pasar")
	await zona(p2, "si")
	comprobar(p2.fase == "aviso" and p2.aviso_texto == PanelBeta.mensaje("ya_pedido") and p2.paso_pendiente and _cuantas("pasar_a_todos") == 1, "«ya_pedido»: lo avisa y queda como pedido, sin duplicar la petición")
	await zona(p2, "cerrar_aviso")
	comprobar(p2.fase == "lista" and not p2.encendido() and p2.texto_pie().begins_with("Pedido"), "y el botón queda apagado con «Pedido…»")
	# Si la marca se apaga con el panel abierto, deja de llamar.
	Nube.creador = false
	antes = S.llamadas.size()
	await _a_la_vista(p2, 0)
	await zona(p2, "corregir:0")
	p2.poner_nota("Esto no debe salir del aparato.")
	await zona(p2, "mandar")
	comprobar(S.llamadas.size() == antes and p2.fase == "aviso" and p2.aviso_texto == PanelBeta.mensaje("apagado"), "si la marca se apaga con el panel abierto, ya no llama (%d llamadas nuevas)" % (S.llamadas.size() - antes))
	Nube.creador = true
	await _cerrar_todo()
	comprobar(P.pila.is_empty() and not M.bloqueado, "tras todos los errores, el juego sigue en pie y en el mundo")

# ---------------------------------------------------------------- reparto, lista larga, teclado y dedo

func _reparto() -> void:
	montar()
	for i in 14:  # lista larga: 21 cambios
		S.alta("extra-%02d" % i, "Cambio de relleno %d" % (i + 1), "Otro cambio más para ver que la lista se corre.", "", "2026-12-14T00:%02d:00+00:00" % i)
	S.fila("textos-maximos")["estado"] = "a_corregir"
	S.fila("textos-maximos")["nota"] = "n".repeat(500)
	Partida.datos["nube"] = {"nombre": NOMBRE, "pin": PIN}
	Nube.creador = true
	var p = await _abrir_panel()
	comprobar(p != null and p.cambios.size() == 21, "lista larga: 21 cambios")
	if p == null:
		return
	var pl: Dictionary = p.plan()
	var vista: Rect2 = pl["vista"]
	comprobar(float(pl["alto_contenido"]) > vista.size.y, "la lista no cabe entera (%d de alto en %d): se corre" % [int(pl["alto_contenido"]), int(vista.size.y)])
	# Textos máximos (60, 400 y 300 letras): la tarjeta cabe en el móvil en vertical, sin salirse de ancho.
	var movil: bool = pl["alta"]
	if not movil:
		p.zona_forzada = Rect2(0, -451, 960, 1623)  # el móvil de 540 x 1170 de la prueba con ventana
		p.pie_fuera_forzado = true
		pl = p.plan()
	var con_nota: float = pl["tarjetas"][3]["alto"]
	p.cambios[3]["estado"] = "por_mirar"
	pl = p.plan()
	var m: Dictionary = pl["tarjetas"][3]
	var dentro := true
	for pz in m["piezas"]:
		dentro = dentro and pz["r"].position.x >= 0.0 and pz["r"].end.x <= float(m["r"].size.x) + 0.5 and pz["r"].end.y <= float(m["alto"])
	comprobar(pl["alta"] and str(p.cambios[3]["titulo"]).length() == 60 and str(p.cambios[3]["resumen"]).length() >= 398 and str(p.cambios[3]["aviso"]).length() >= 298, "tarjeta con título de 60, resumen de 400 y aviso de 300 letras")
	comprobar(dentro and float(m["alto"]) <= pl["vista"].size.y, "cabe entera en el móvil en vertical%s: %d de alto en una lista de %d, y nada se sale de ancho" % ["" if movil else " (reparto forzado a 540 x 1170)", int(m["alto"]), int(pl["vista"].size.y)])
	print("NOTA   la misma tarjeta, a corregir y con una nota de 500 letras, mide %d de alto (lista de %d): %s" % [int(con_nota), int(pl["vista"].size.y), "cabe" if con_nota <= pl["vista"].size.y else "no cabe entera; se corre"])
	p.cambios[3]["estado"] = "a_corregir"
	var sin_espacios := {"id": "x", "titulo": "T".repeat(60), "resumen": "R".repeat(400), "aviso": "A".repeat(300), "estado": "por_mirar", "vueltas": 0, "nota": "", "en_beta_desde": ""}
	var m2: Dictionary = p._medir(sin_espacios, pl["vista"].size.x, pl["k"])
	var lineas_r := 0.0
	for pz in m2["piezas"]:
		if str(pz["texto"]) == "R".repeat(400):
			lineas_r = pz["r"].size.y / PanelBeta.UI.fuente().get_height(int(pz["tam"]))
	# Con los controles v3 el juego ocupa el 58 % de arriba: una tarjeta de textos máximos SIN espacios ya no cabe entera
	# en el móvil vertical y se corre la lista (como la de la nota de 500 letras). Lo que se exige es que se parta en líneas.
	comprobar(lineas_r > 3.0, "un texto sin espacios también se parte en líneas (%d)" % int(round(lineas_r)))
	print("NOTA   esa tarjeta sin espacios mide %d de alto (lista de %d): %s" % [int(m2["alto"]), int(pl["vista"].size.y), "cabe" if float(m2["alto"]) <= pl["vista"].size.y else "no cabe entera; se corre"])
	p.zona_forzada = Rect2()
	if movil:
		await _a_la_vista(p, 3)
		await foto("13_textos_maximos")
		p.desplazo = 0.0
	# Teclado: flechas, aceptar y cancelar.
	p.sel = 0
	p.sel_boton = 0
	p.desplazo = 0.0
	await pulsar("derecha")
	comprobar(p.sel == 0 and p.sel_boton == 1, "teclado: derecha señala «A corregir»")
	await pulsar("aceptar")
	comprobar(p.fase == "nota" and p.nota_de == 0, "aceptar abre el cuadro de la nota")
	if p._editor != null:
		p._editor.text = "Escrito en el campo de texto del ordenador."
		p._editor.text_changed.emit()
		comprobar(p._nota_escrita() == "Escrito en el campo de texto del ordenador.", "fuera del móvil con navegador, la nota se escribe en un campo de texto")
		p._editor.text = "x".repeat(700) + "\nmás"
		p._editor.text_changed.emit()
		comprobar(p._editor.text.length() == 500 and not p._editor.text.contains("\n"), "el campo no deja pasar de 500 letras ni meter saltos de línea")
		await foto("14_nota_campo")
	await pulsar("cancelar")
	comprobar(p.fase == "lista" and S.fila("laboratorio-combates")["estado"] == "por_mirar", "cancelar cierra el cuadro sin mandar nada")
	await pulsar("izquierda")
	await pulsar("aceptar")
	comprobar(S.fila("laboratorio-combates")["estado"] == "vale" and p.cambios[0]["estado"] == "vale", "teclado: izquierda y aceptar = «Vale»")
	var tope := 0.0
	for i in 60:
		await pulsar("abajo")
		tope = maxf(tope, p.desplazo)
	comprobar(p.sel == 21 and tope > 0.0 and is_equal_approx(p.desplazo, float(p.plan()["alto_contenido"]) - p.plan()["vista"].size.y), "flecha abajo recorre toda la lista (la corre %d) y acaba en el botón grande" % int(p.desplazo))
	await foto("15_lista_al_final")
	var visto_boton := false
	for z in p.zonas():
		if str(z["id"]) == "vale:20":
			visto_boton = true
	comprobar(visto_boton, "al final de la lista se ven los botones de la última tarjeta")
	for i in 60:
		await pulsar("arriba")
	comprobar(p.sel == 0 and p.desplazo == 0.0, "flecha arriba vuelve al principio")
	# Dedo y ratón de verdad: un toque en «Vale» de la segunda tarjeta, arrastrar la lista y la rueda.
	var r_vale := Rect2()
	await _a_la_vista(p, 1)
	for z in p.zonas():
		if str(z["id"]) == "vale:1":
			r_vale = z["r"]
	var a_ventana: Transform2D = p.get_viewport().get_final_transform() * p.get_global_transform()  # de la pantalla del panel a píxeles de ventana
	var donde: Vector2 = a_ventana * r_vale.get_center()
	await _toque(donde, donde)
	comprobar(r_vale.has_area() and S.fila("casas-caceres")["estado"] == "vale", "un toque de verdad en «Vale» de la segunda tarjeta la deja en «vale»")
	var centro: Vector2 = a_ventana * p.plan()["vista"].get_center()
	var estado_antes := JSON.stringify(S.cambios)
	p.desplazo = 0.0
	await _toque(centro, a_ventana * (p.plan()["vista"].get_center() - Vector2(0, 200)))
	comprobar(is_equal_approx(p.desplazo, 200.0) and JSON.stringify(S.cambios) == estado_antes, "arrastrar el dedo corre la lista (%d) y no pulsa nada" % int(p.desplazo))
	var rueda := InputEventMouseButton.new()
	rueda.button_index = MOUSE_BUTTON_WHEEL_DOWN
	rueda.pressed = true
	rueda.position = centro
	rueda.global_position = centro
	Input.parse_input_event(rueda)
	await cuadros(3)
	comprobar(p.desplazo > 200.0, "la rueda del ratón también la corre (%d)" % int(p.desplazo))
	# Todas las zonas que se tocan están dentro de la pantalla y son de buen tamaño para el dedo.
	p.desplazo = 0.0
	var z_pl: Rect2 = p.plan()["z"]
	var bien := true
	var minimo := 9999.0
	for z in p.zonas():
		if z.get("fuera", false):
			continue
		bien = bien and z_pl.encloses(z["r"])
		minimo = minf(minimo, z["r"].size.y)
	comprobar(bien and minimo >= (60.0 if p.plan()["alta"] else 36.0), "lo que se toca está dentro de la pantalla y mide al menos %d de alto" % int(minimo))
	if P.tactil != null and P.panel.visible:
		comprobar(_pies() == 1 and p._pie.visible and p._pie.size == P.panel.size and p._pie.position == P.panel.position, "en el móvil en vertical el botón grande ocupa la franja de debajo del juego")
		var antes := S.llamadas.size()
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = false
		ev.position = p._pie.size / 2.0
		p._toque_pie(ev)
		await cuadros(2)
		comprobar(p.fase == "lista" and S.llamadas.size() == antes, "tocarlo apagado no hace nada")
	await _cerrar_todo()
	comprobar(P.pila.is_empty() and not M.bloqueado, "fin: todo cerrado, en el mundo")

func _toque(desde: Vector2, hasta: Vector2) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = true
	ev.position = desde
	ev.global_position = desde
	Input.parse_input_event(ev)
	await cuadros(2)
	if hasta != desde:
		for i in 4:
			var mv := InputEventMouseMotion.new()
			mv.position = desde.lerp(hasta, (i + 1) / 4.0)
			mv.global_position = mv.position
			mv.button_mask = MOUSE_BUTTON_MASK_LEFT
			Input.parse_input_event(mv)
			await cuadros(1)
	var ev2 := InputEventMouseButton.new()
	ev2.button_index = MOUSE_BUTTON_LEFT
	ev2.pressed = false
	ev2.position = hasta
	ev2.global_position = hasta
	Input.parse_input_event(ev2)
	await cuadros(3)
