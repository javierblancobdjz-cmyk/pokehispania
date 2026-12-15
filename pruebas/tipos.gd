extends Node
## Prueba de los TIPOS, pieza 1 (15-12, solo beta; D-POKEHISPANIA-TIPOS-POR-ZONA): tipo Bicho en la tabla, flechas ▲▼ en los
## botones de ataque, «Tabla de tipos» en el Cuaderno y la explicación de la Profesora Encina.
## Uso: godot --headless --path . -- --prueba=res://pruebas/tipos.gd --guardado=<copia de la partida de humo> [--cap=carpeta]

const UI = preload("res://codigo/ui.gd")
const Dialogo = preload("res://codigo/dialogo.gd")
const Combate = preload("res://codigo/combate.gd")
const Alimana = preload("res://codigo/alimana.gd")

var P
var M
var fallos := 0
var vistos: Array = []
var _apuntadas := {}

func ok(c: bool, t: String) -> void:
	print(("OK     " if c else "FALLO  ") + t)
	if not c:
		fallos += 1

func _ready() -> void:
	P = get_parent()
	_correr.call_deferred()

func cuadros(n: int = 2) -> void:
	for i in n:
		await get_tree().process_frame

func foto(nombre: String) -> void:
	if not Partida.args.has("cap") or DisplayServer.get_name() == "headless":
		return
	await cuadros(6)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(str(Partida.args["cap"]).path_join(nombre + ".png"))

func arriba():
	return P.pila.back() if not P.pila.is_empty() else null

func con_opciones() -> bool:
	var t = arriba()
	return t is Dialogo and not t.opciones.is_empty() and t._ultima()

func _apuntar() -> void:
	var t = arriba()
	if t is Dialogo and not t.paginas.is_empty():
		var clave := "%d:%d" % [t.get_instance_id(), t.i]
		if not _apuntadas.has(clave):
			_apuntadas[clave] = true
			vistos.append(str(t.paginas[t.i]))

func dicho(trozo: String, desde: int = 0) -> bool:
	for k in range(desde, vistos.size()):
		if str(vistos[k]).contains(trozo):
			return true
	return false

func el_combate():
	for n in P.pila:
		if n is Combate:
			return n
	return null

## Pasa textos hasta que no quede nada, haya que elegir o se abra un combate. foto_en: trozo de texto ante el que sacar foto.
func pasar_textos(foto_en: String = "", nombre_foto: String = "") -> void:
	for i in 900:
		await cuadros(2)
		_apuntar()
		if foto_en != "" and not vistos.is_empty() and str(vistos.back()).contains(foto_en):
			await foto(nombre_foto)
			foto_en = ""
		if con_opciones() or el_combate() != null:
			return
		if P.pila.is_empty() and not M.bloqueado and not M.moviendo:
			return
		if not P.pila.is_empty():
			P.pulsar("aceptar")

func elige(k: int) -> void:
	var t = arriba()
	t.sel = k
	t.cerrado.emit(k)
	await cuadros(3)

## Habla hacia d desde donde está.
func hablar(d: String) -> void:
	M.dir = d
	await cuadros(1)
	P.pulsar("aceptar")
	await pasar_textos()

## Lleva el combate abierto hasta el final. acciones: opciones del menú del combate que se prueban antes de luchar
## (1 = red, 4 = huir); después siempre Luchar con el primer ataque. Devuelve el resultado.
func combatir(acciones: Array = [], fotos: Dictionary = {}) -> String:
	var c = el_combate()
	if c == null:
		return "sin_combate"
	var res := [""]
	c.terminado.connect(func(r): res[0] = r)
	var pendientes := acciones.duplicate()
	for i in 8000:
		if res[0] != "":
			break
		_apuntar()
		for trozo in fotos.keys():
			if not vistos.is_empty() and str(vistos.back()).contains(trozo):
				await foto(fotos[trozo])
				fotos.erase(trozo)
		if c.intro != "":
			c.saltar_entrada()
			await cuadros(1)
			continue
		if con_opciones():
			var t = arriba()
			if str(t.opciones[0]) == "Luchar" and not pendientes.is_empty():
				await elige(int(pendientes.pop_front()))
			else:
				await elige(0)
		else:
			P.pulsar("aceptar")
			await cuadros(2)
	for i in 900:
		await cuadros(2)
		_apuntar()
		for trozo in fotos.keys():
			if not vistos.is_empty() and str(vistos.back()).contains(trozo):
				await foto(fotos[trozo])
				fotos.erase(trozo)
		if P.pila.is_empty() and not M.bloqueado and not M.moviendo:
			break
		if not P.pila.is_empty():
			P.pulsar("aceptar")
	return res[0]

func andar(d: String, n: int = 1) -> void:
	for i in n:
		var mapa_antes: String = M.mapa_id
		M.mover(d)
		for k in 60:
			await cuadros(1)
			if not M.moviendo:
				break
		await pasar_textos()
		if M.mapa_id != mapa_antes:
			await cuadros(3)
			return

func cerrar_todo() -> void:
	for i in 40:
		if P.pila.is_empty() and not M.bloqueado:
			break
		P.pulsar("aceptar")
		await cuadros(3)

func en(mapa: String, x: int, y: int, d: String) -> void:
	M.cargar_mapa(mapa, x, y, d)
	await cuadros(3)
	await cerrar_todo()

func habla(d: String) -> int:
	var marca := vistos.size()
	await hablar(d)
	await cerrar_todo()
	return marca

func aqui(mapa: String, x: int, y: int) -> bool:
	return M.mapa_id == mapa and M.jx == x and M.jy == y

func donde() -> String:
	return "%s %d,%d" % [M.mapa_id, M.jx, M.jy]


const PantallaCuaderno = preload("res://codigo/pantalla_cuaderno.gd")
const PanelT = preload("res://codigo/panel_tactil.gd")

func _correr() -> void:
	await cuadros(5)
	P.pulsar("aceptar")  # Continuar
	await cuadros(5)
	M = P.mundo
	Datos._noche_forzada = 0
	M.sin_encuentros = 99999

	# ---------------- 1. La tabla, con el tipo Bicho
	var T: Dictionary = Datos.tipos
	ok(Datos.nombre_tipo("bicho") == "Bicho" and Datos.color_tipo("bicho") == Color("9aa83a") and T["orden"] == ["fuego", "agua", "planta", "tierra", "aire", "noche", "bicho"], "hay tipo Bicho, con su nombre y su color")
	ok(Datos.eficacia("bicho", "planta") == 2.0 and Datos.eficacia("bicho", "noche") == 2.0 and Datos.eficacia("bicho", "fuego") == 0.5 and Datos.eficacia("bicho", "aire") == 0.5 and Datos.eficacia("bicho", "bicho") == 0.5 and Datos.eficacia("bicho", "agua") == 1.0, "el bicho pega el doble a planta y noche y la mitad a fuego, aire y bicho")
	ok(Datos.eficacia("fuego", "bicho") == 2.0 and Datos.eficacia("aire", "bicho") == 2.0 and Datos.eficacia("planta", "bicho") == 0.5 and Datos.eficacia("agua", "bicho") == 1.0, "fuego y aire pegan el doble al bicho; la planta, la mitad")
	ok(Datos.eficacia("agua", "fuego") == 2.0 and Datos.eficacia("fuego", "planta") == 2.0 and Datos.eficacia("planta", "agua") == 2.0 and Datos.eficacia("noche", "aire") == 2.0 and Datos.eficacia("tierra", "fuego") == 2.0, "lo que ya había no cambia")
	ok(not str(T["_leeme"]).contains("no la ha confirmado"), "la tabla ya no dice que está sin confirmar")

	# ---------------- 2. Las flechas de los botones de ataque
	var fuego := ""
	var agua := ""
	var sin_danio := ""
	for id in Datos.ataques:
		var a: Dictionary = Datos.ataques[id]
		if int(a["potencia"]) > 0 and str(a["tipo"]) == "fuego" and fuego == "":
			fuego = str(id)
		if int(a["potencia"]) > 0 and str(a["tipo"]) == "agua" and agua == "":
			agua = str(id)
		if int(a["potencia"]) <= 0 and sin_danio == "":
			sin_danio = str(id)
	ok(fuego != "" and PanelT.flecha_de(fuego, "planta") == 1 and PanelT.flecha_de(fuego, "bicho") == 1 and PanelT.flecha_de(fuego, "agua") == -1 and PanelT.flecha_de(fuego, "aire") == 0, "un ataque de fuego lleva ▲ contra planta y bicho, ▼ contra agua y nada contra aire (%s)" % fuego)
	ok(agua != "" and PanelT.flecha_de(agua, "fuego") == 1 and PanelT.flecha_de(agua, "planta") == -1 and PanelT.flecha_de(agua, "") == 0 and PanelT.flecha_de(sin_danio, "fuego") == 0, "sin rival delante o sin daño, no hay flecha (%s, %s)" % [agua, sin_danio])

	# ---------------- 3. El Cuaderno: «Tabla de tipos»
	var cua := PantallaCuaderno.new()
	P.abrir(cua)
	await cuadros(2)
	var fila: int = cua._fila_tipos()
	ok(cua.sel == cua._extra() and fila == (1 if cua._hay_leyendas() else 0) and fila < cua._extra(), "el Cuaderno se abre en la primera alimaña y la «Tabla de tipos» queda arriba, debajo de «Leyendas»")
	while cua.sel > fila:
		P.pulsar("arriba")
		await cuadros(1)
	ok(cua._en_tipos() and not cua._en_leyendas(), "subiendo se llega a la «Tabla de tipos»")
	ok(PantallaCuaderno.tipos_que("fuego", true) == ["Planta", "Noche", "Bicho"] and PantallaCuaderno.tipos_que("fuego", false) == ["Fuego", "Agua", "Tierra"] and PantallaCuaderno.tipos_que("bicho", true) == ["Planta", "Noche"] and PantallaCuaderno.tipos_que("tierra", true) == ["Fuego"], "la tabla dice a quién pega mucho y a quién pega poco cada tipo")
	await foto("tipos_1_tabla_cuaderno")
	P.pulsar("arriba")
	await cuadros(1)
	ok(cua.sel == max(0, fila - 1), "y encima sigue «Leyendas»")
	P.cerrar(cua)
	await cuadros(3)

	# ---------------- 3 bis. Las diez alimañas nuevas, sus ataques y el reparto por zonas
	var nuevas := {"juncalina": "planta", "corzuelo": "planta", "fuegandra": "fuego", "chispero": "fuego", "alacranzo": "bicho", "bolotero": "bicho", "santateresa": "bicho", "chicharrona": "bicho", "procesiona": "bicho", "cornudin": "bicho"}
	var mal: Array = []
	for id in nuevas:
		var fa: Dictionary = Datos.alimanas.get(id, {})
		if fa.is_empty() or str(fa["tipo"]) != nuevas[id] or Arte.textura("alimanas/" + id) == null or str(fa.get("dato", "")).length() < 20 or str(fa.get("fuente", "")).length() < 10:
			mal.append(id)
			continue
		var ind: Dictionary = Alimana.crear(id, 15)
		if (ind["ataques"] as Array).is_empty() or (ind["ataques"] as Array).size() > 4:
			mal.append(id + " (ataques)")
		for par in fa["aprende"]:
			var atq: Dictionary = Datos.ataques.get(str(par["id"]), {})
			var niv: int = int(par["nivel"])
			if atq.is_empty() or (int(atq["potencia"]) >= 70 and niv < 16):
				mal.append("%s (%s al nivel %d)" % [id, str(par), niv])
	ok(mal.is_empty() and Datos.orden_alimanas.size() == 65, "las diez alimañas nuevas tienen tipo, dibujo, ficha con fuente y ataques, y ninguno de fuerza 70 o más antes del nivel 16 %s" % str(mal))
	var at_bien := true
	for par in [["picadura", "bicho", 45, ""], ["chirrido", "bicho", 0, "baja_precision"], ["bola_estiercol", "bicho", 60, ""], ["rezo_mantis", "bicho", 0, "sube_ataque"], ["pelos_urticantes", "bicho", 55, "baja_defensa"], ["pinzas", "bicho", 75, ""], ["aguijon_alacran", "bicho", 80, "aturde"], ["plumas_fuego", "fuego", 60, "primero"], ["piel_salamandra", "fuego", 0, "sube_defensa"]]:
		var q: Dictionary = Datos.ataques.get(par[0], {})
		at_bien = at_bien and not q.is_empty() and str(q["tipo"]) == par[1] and int(q["potencia"]) == par[2] and Alimana.efecto_de(par[0]) == par[3] and str(q.get("descripcion", "")).length() > 10
	ok(at_bien and Datos.ataques.size() == 77, "los nueve ataques nuevos, con su tipo, su fuerza, su efecto y su texto")
	var partes: Array = []
	var reparto := true
	for par in [["badajoz_rio", "agua"], ["vegas_rio", "agua"], ["siberia_jaras", "planta"], ["jaral", "planta"], ["sierra_san_pedro", "planta"], ["llanos", "aire"], ["dehesa", "tierra"]]:
		var del_tipo := 0.0
		var todo := 0.0
		for en in Datos.encuentros[par[0]]:
			if en.get("solo_noche", false):
				continue
			todo += float(en["peso"])
			if str(Datos.alimanas[en["id"]]["tipo"]) == par[1]:
				del_tipo += float(en["peso"])
		partes.append("%s %d %%" % [par[0], int(round(100.0 * del_tipo / todo))])
		reparto = reparto and del_tipo / todo >= 0.58 and del_tipo / todo <= 0.72
	ok(reparto, "de día, unas 6 de cada 10 alimañas de cada zona son de su tipo %s" % str(partes))
	var donde := {}
	for z in Datos.encuentros:
		if typeof(Datos.encuentros[z]) != TYPE_ARRAY:
			continue
		for en in Datos.encuentros[z]:
			if nuevas.has(en["id"]):
				donde[en["id"]] = donde.get(en["id"], []) + [z]
	# Desde la revisión biológica (15-12) la salamandra y el ciervo volante salen en su forma joven (Salamandrín, Gusarrón).
	var sierra_ids: Array = []
	for en in Datos.encuentros["sierra_san_pedro"]:
		sierra_ids.append(str(en["id"]))
	ok(donde.size() == 7 and not donde.has("alacranzo") and not donde.has("fuegandra") and not donde.has("cornudin") and sierra_ids.has("salamandrin") and sierra_ids.has("gusarron") and (donde["chispero"] as Array).has("vegas_rio") and (donde["bolotero"] as Array).has("dehesa"), "siete salen ya por el campo; la salamandra y el ciervo volante, en su forma joven; el Alacranzo espera a Monfragüe: %s" % str(donde))

	# ---------------- 3 ter. El rótulo del mapa dice el tipo de la zona
	await en("sierra_san_pedro", 2, 27, "arriba")
	var t_sierra: String = M.tipo_de_zona()
	await foto("tipos_2_rotulo_sierra")
	await en("llanos", 26, 28, "arriba")
	var t_llanos: String = M.tipo_de_zona()
	await en("badajoz", 64, 28, "arriba")
	ok(t_sierra == "planta" and t_llanos == "aire" and M.tipo_de_zona() == "" and Datos.tipos["zonas"].size() == 8, "la Sierra de San Pedro es zona de planta y los Llanos de aire; Badajoz, que es ciudad, no lleva tipo (%s, %s, %s)" % [t_sierra, t_llanos, M.tipo_de_zona()])

	# ---------------- 3 quater. La prueba de planta de Ramiro y el tipo de los jefes
	Partida.poner_bandera("conejos_sanos")
	Partida.poner_bandera("descorche")
	await en("sierra_san_pedro", 27, 20, "arriba")
	var ram: Dictionary = {}
	var cuantos_ramiros := 0
	for o in M.mapa["objetos"]:
		if str(o.get("id", "")) in ["ramiro", "ramiro_reto"] and M.objeto_visible(o):
			cuantos_ramiros += 1
			ram = o
	var res_r: Array = M._reserva_de(ram) if not ram.is_empty() else []
	var todas_planta: bool = not ram.is_empty() and str(Datos.alimanas[str(ram.get("especie", "gazapin"))]["tipo"]) == "planta"
	for ind in res_r:
		todas_planta = todas_planta and str(Alimana.ficha(ind)["tipo"]) == "planta"
	ok(cuantos_ramiros == 1 and str(ram.get("id", "")) == "ramiro_reto" and int(ram["x"]) == 27 and int(ram["y"]) == 19 and M.transitable(26, 20) and res_r.size() == 2 and todas_planta, "cumplido el descorche hay un solo Ramiro, apartado, que reta con tres alimañas de planta seguidas (%d a la vista)" % cuantos_ramiros)
	var marca_r: int = vistos.size()
	var equipo_r: Array = Partida.datos["equipo"].duplicate(true)
	var fuerte: Dictionary = Alimana.crear("rabolumbre", 30)
	Partida.datos["equipo"] = [fuerte]
	var finas: int = Partida.cuantos("red_fina")
	await hablar("arriba")
	await pasar_textos()
	var ganado := ""
	if el_combate() != null:
		ganado = await combatir()
	await pasar_textos()
	ok(ganado == "victoria" and Partida.bandera("vencido_ramiro_reto") and Partida.cuantos("red_fina") == finas + 1 and dicho("a la planta, el fuego le va sobrado", marca_r) and dicho("sin parar a curarse", marca_r), "al ganarle las tres, da una red fina y dice que a la planta el fuego le va sobrado (%s; %s)" % [ganado, str(vistos.slice(marca_r))])
	Partida.datos["equipo"] = equipo_r
	var jefes := ""
	for mi in Datos.misiones:
		if str(mi.get("id", "")) in ["cetrera_de_la_muralla", "el_barquero_del_tajo", "cetrera_muralla", "barquero_del_tajo"] or str(mi.get("rival", "")) == "cetrera_aldonza":
			jefes += str(mi.get("texto_inicio", "")) + " "
	for mi in Datos.misiones:
		if str(mi.get("texto_inicio", "")).contains("lo mío es el agua") and not jefes.contains("lo mío es el agua"):
			jefes += str(mi.get("texto_inicio", ""))
	var mat := ""
	for o in Datos.mapa("parque").get("objetos", []):
		if str(o.get("id", "")) == "matriarca_parque":
			mat = str(o.get("texto", ""))
	ok(jefes.contains("son de tipo Aire") and jefes.contains("son de tipo Agua") and mat.contains("de tipo Tierra"), "la cetrera, el barquero y la matriarca nombran su tipo antes del combate")

	# ---------------- 4. La Profesora Encina lo explica
	var junto := ""
	for mi in Datos.misiones:
		if str(mi.get("id", "")) == "cuaderno_dra_blanco":
			junto = str(mi.get("texto_inicio", ""))
	ok(junto.contains("el agua apaga el fuego, el fuego quema la planta y la planta se bebe el agua") and junto.contains("«Tabla de tipos»"), "la Profesora Encina explica los tipos al dar la primera misión")
	M.sin_encuentros = 0
	Datos._noche_forzada = -1
	print("RESULTADO: %s (%d fallos)" % ["BIEN" if fallos == 0 else "MAL", fallos])
	get_tree().quit(1 if fallos > 0 else 0)
