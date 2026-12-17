extends Node
## Prueba de la tercera parte (misiones 13 a 19): camino cortado, el Parque del Príncipe, Rayón, Barrigón y la matriarca.
## Uso: godot --headless --path . -- --prueba=res://pruebas/parque.gd --guardado=<copia de la partida que deja humo.gd> --semilla=7
## Parte de una partida con la inicial y el Cuaderno. Lo que la prueba FUERZA A MANO (no lo juega):
##  - da por cumplidas las misiones 2 a 11 y deja la 12 a falta de volver a hablar con la cetrera (ya las recorre caceres.gd);
##  - sube el equipo a nivel 30 y lleva 90 redes finas, para no depender de la suerte (el equilibrio se mide aparte);
##  - se coloca junto a cada persona con cargar_mapa (no anda los trayectos), aunque cruza de verdad las salidas nuevas;
##  - pone la noche y el día con Datos._noche_forzada (en el juego manda el reloj);
##  - para la derrota, deja al equipo sin fuerzas a propósito.

const Dialogo = preload("res://codigo/dialogo.gd")
const Combate = preload("res://codigo/combate.gd")
const PantallaRegion = preload("res://codigo/pantalla_region.gd")
const Alimana = preload("res://codigo/alimana.gd")

var P
var M
var fallos := 0
var vistos: Array = []   ## todas las pantallas de texto que han salido, en orden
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

## ¿Ha salido en pantalla, desde la marca «desde», un texto que contenga ese trozo?
func dicho(trozo: String, desde: int = 0) -> bool:
	for k in range(desde, vistos.size()):
		if str(vistos[k]).contains(trozo):
			return true
	return false

## Pasa textos hasta que no quede nada en pantalla o haya que elegir algo.
func pasar_textos() -> void:
	for i in 900:
		await cuadros(2)
		_apuntar()
		if con_opciones():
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

## Se pone debajo de la persona de ese id, mirándola, y le habla.
func hablar_con(id: String) -> void:
	var p: Dictionary = Datos.personas[id]
	await hablar_desde(p["mapa"], int(p["x"]), int(p["y"]) + 1, "arriba")

## Se pone en esa casilla mirando hacia d y pulsa.
func hablar_desde(mapa: String, x: int, y: int, d: String) -> void:
	M.cargar_mapa(mapa, x, y, d)
	await cuadros(2)
	P.pulsar("aceptar")
	await pasar_textos()

## Da un paso de verdad desde esa casilla (para cruzar una salida o pisar un sitio) y pasa los textos que salten.
func paso_desde(mapa: String, x: int, y: int, d: String) -> void:
	M.cargar_mapa(mapa, x, y, d)
	await cuadros(2)
	M.sin_encuentros = 9
	M.mover(d)
	await pasar_textos()

func el_combate():
	for n in P.pila:
		if n is Combate:
			return n
	return null

## Lleva un combate hasta el final atacando siempre. Devuelve el resultado.
func combatir() -> String:
	var c = el_combate()
	if c == null:
		return "sin_combate"
	var res := [""]
	c.terminado.connect(func(r): res[0] = r)
	for i in 6000:
		if res[0] != "":
			break
		_apuntar()
		if con_opciones():
			await elige(0)  # Luchar, y luego el primer ataque
		else:
			P.pulsar("aceptar")
			await cuadros(2)
	await pasar_textos()
	return res[0]

## Lanza redes hasta que el combate acabe (curando al equipo entre tiradas). Devuelve el resultado.
func a_redes(intentos: int = 80) -> String:
	var c = el_combate()
	if c == null:
		return "sin_combate"
	var res := [""]
	c.terminado.connect(func(r): res[0] = r)
	var tiradas := 0
	for i in 6000:
		if res[0] != "" or tiradas > intentos:
			break
		_apuntar()
		if con_opciones():
			for ind in Partida.datos["equipo"]:
				Alimana.curar(ind)
			tiradas += 1
			await elige(1)
		else:
			P.pulsar("aceptar")
			await cuadros(2)
	await pasar_textos()
	return res[0]

func _texto_de(o) -> String:
	if o == null:
		return ""
	var t = o.get("texto", "")
	return " | ".join(t) if t is Array else str(t)

func _tengo(especie: String) -> bool:
	for ind in Partida.datos["equipo"] + Partida.datos["caja"]:
		if ind["especie"] == especie:
			return true
	return false

## Anda de un lado a otro por el césped alto del parque. Devuelve los pasos dados hasta que salta un combate (-1 si no salta).
func rondar(pasos: int) -> int:
	M.cargar_mapa("parque", 15, 3, "derecha")
	await cuadros(2)
	M.sin_encuentros = 0
	for k in pasos:
		var d: String = "derecha" if (k / 4) % 2 == 0 else "izquierda"
		M.paso(d)  # sin esperar: si salta un combate, lo lleva la prueba
		await cuadros(1)
		if el_combate() != null or arriba() != null:
			return k + 1
	return -1

func _correr() -> void:
	await cuadros(5)
	P.pulsar("aceptar")  # Continuar
	await cuadros(5)
	M = P.mundo
	for id in ["ovejas_en_la_calzada", "cencerro_del_manso", "calzada_arriba", "pedorreta_del_llano", "nido_por_los_suelos", "ramas_de_higuera", "sarmientos_del_banco", "nino_del_tirachinas", "el_revolcadero"]:
		Partida.datos["misiones"][id] = "hecha"
	Partida.datos["misiones"]["cetrera_de_la_muralla"] = "activa"
	for b in ["jaral_abierto", "calzada_abierta", "vencido_venado_viejo", "llanos_visitados", "sison_anillado", "caceres_visitado", "nido_puesto", "vencido_nino_tirachinas", "vencido_barrigon", "collar_puesto", "vencido_cetrera_aldonza"]:
		Partida.poner_bandera(b)
	for sitio in ["badajoz", "vegas", "merida", "llanos", "caceres"]:
		Partida.datos["visitados"][sitio] = true
	for ind in Partida.datos["equipo"]:
		ind["nivel"] = 30
		Alimana.curar(ind)
	Partida.datos["objetos"]["red"] = 0
	Partida.datos["objetos"]["red_fina"] = 90
	Datos._noche_forzada = 0
	print("       (la prueba da por hechas las misiones 2 a 11, deja la 12 a falta de volver con la cetrera, sube el equipo a nivel 30 y lleva 90 redes finas)")
	ok(Misiones.lista().size() == 39, "hay 39 misiones (%d)" % Misiones.lista().size())
	var orden: Array = []
	for m in Misiones.lista().filter(func(m): return str(m["id"]) != "las_zapatillas_de_jorge"):
		orden.append(str(m["id"]))
	ok(orden.slice(12, 19) == ["camino_cortado", "plan_periurbano", "senora_de_las_migas", "mesa_puesta", "rayones_en_el_tobogan", "barrigon_otra_vez", "matriarca_del_parque"], "las misiones 13 a 19 están en su orden: %s" % str(orden.slice(12)))

	# ---- antes de ganar a la cetrera: nada de la tercera parte
	M.cargar_mapa("caceres", 12, 5, "arriba")
	await cuadros(2)
	ok(M.objeto_en(13, 3) == null and M.objeto_en(12, 3) == null and M.objeto_en(2, 13) == null, "antes de la cetrera no hay agente, ni valla, ni Dra. Blanco en la puerta del parque")
	ok(not M.transitable(1, 14) and M.letra(0, 14) == "," and str(M.objeto_en(1, 12).get("rotulo", "")) == "Parque del Príncipe", "la puerta del parque tiene su camino y su cartel con flecha, y la cierra la cadena")
	ok(_texto_de(M.objeto_en(1, 12)).begins_with("Parque del Príncipe. Horario: de sol a sol."), "el cartel de la puerta dice lo del guion")
	ok(_texto_de(M.objeto_en(18, 5)).contains("la cetrera") and M.objeto_en(21, 28) == null and Datos.mapa("llanos")["objetos"].any(func(o): return str(o.get("id", "")) == "nino_tirachinas" and str(o.get("guion", "")) == "combate" and M.objeto_visible(o)), "el campanero sigue como en el tramo anterior y el niño, en los Llanos (15-12: en la ciudad no se pelea)")
	ok(Datos.mapa("llanos")["objetos"].any(func(o): return str(o.get("id", "")) == "dra_blanco_charca" and M.objeto_visible(o)), "la Dra. Blanco sigue en la charca de los Llanos")
	await paso_desde("caceres", 12, 6, "arriba")
	ok(Misiones.estado("camino_cortado") == "", "«Camino cortado» no empieza antes de cumplir la misión de la cetrera")

	# ---- misión 12 → muralla_ganada: la gente cambia
	await hablar_desde("caceres", 21, 1, "derecha")
	ok(Misiones.estado("cetrera_de_la_muralla") == "hecha" and Partida.bandera("muralla_ganada"), "al volver con la cetrera, misión 12 cumplida (muralla_ganada)")
	M.cargar_mapa("caceres", 12, 6, "arriba")
	await cuadros(2)
	var valla = M.objeto_en(12, 3)
	var agente = M.objeto_en(13, 3)
	ok(valla != null and str(valla.get("sprite", "")) == "casillas/valla" and agente != null and str(agente.get("id", "")) == "agente", "la agente municipal y su valla cortan la puerta del norte (la valla tapa el cartel de Plasencia)")
	ok(not Datos.mapa("llanos")["objetos"].any(func(o): return str(o.get("id", "")) == "dra_blanco_charca" and M.objeto_visible(o)), "la Dra. Blanco ya no está en la charca")
	ok(Datos.mapa("vegas")["objetos"].any(func(o): return str(o.get("id", "")) == "dra_blanco" and M.objeto_visible(o)), "y sigue en su puesto de las Vegas")
	var marca := vistos.size()
	await hablar_con("campanero")
	await hablar_con("abuelo_banco")
	await hablar_desde("caceres", 20, 28, "derecha")
	ok(dicho("Bajan por el arroyo cuando se hace de noche, en fila, como si fueran a misa.", marca), "el campanero dice su frase nueva")
	ok(dicho("ni migas ni alféizar. Bueno, el alféizar sí, pero chupado.", marca), "el abuelo dice su frase nueva")
	ok(dicho("Llevo cuarenta y tres cigüeñas y once jabalíes.", marca) and el_combate() == null, "el niño, con la libreta, cuenta jabalíes (y ya no hay combate)")
	marca = vistos.size()
	await hablar_con("hortelano")
	ok(dicho("Yo ya planto un surco para ellos y otro para mí. Ellos se comen los dos.", marca), "el hortelano de las Vegas dice su frase nueva")

	# ---- misión 13: camino cortado
	marca = vistos.size()
	await paso_desde("caceres", 12, 6, "arriba")
	ok(Misiones.estado("camino_cortado") == "activa", "al acercarse a la puerta del norte empieza sola «Camino cortado»")
	ok(dicho("Agente municipal: ¡Alto! Camino del norte cerrado.", marca) and dicho("Comiéndose el columpio.", marca) and dicho("¿La conoces? Pues ya estás tardando.", marca), "la agente cuenta lo de los jabalíes")
	ok(dicho("Misión nueva: «Camino cortado». La Vía de la Plata está cortada por los jabalíes.", marca), "y sale el aviso de misión nueva con su diario")
	marca = vistos.size()
	await hablar_con("agente")
	ok(dicho("Sin la doctora no hay plan, y sin plan no hay camino.", marca) and Misiones.estado("camino_cortado") == "activa", "la agente espera a la doctora")
	var g: Dictionary = Misiones.paso_siguiente("caceres")
	ok(str(g.get("mapa", "")) == "vegas", "la flecha de la misión manda a las Vegas (%s)" % str(g.get("mapa", "")))
	var reg := PantallaRegion.new()
	P.abrir(reg)
	await cuadros(2)
	ok(reg.se_puede_viajar("vegas"), "a las Vegas se puede volver con el viaje rápido del mapa")
	P.cerrar(reg)
	var ung: int = Partida.cuantos("unguento")
	marca = vistos.size()
	await hablar_con("dra_blanco")
	ok(Misiones.estado("camino_cortado") == "hecha" and Partida.bandera("dra_en_caceres") and Partida.cuantos("unguento") == ung + 2, "la Dra. Blanco de las Vegas cumple la 13: 2 ungüentos y dra_en_caceres")
	ok(dicho("Dra. Blanco: ¡Tú otra vez!", marca) and dicho("Te espero en la puerta del parque.", marca), "dice «me vuelvo a Cáceres»")
	M.cargar_mapa("vegas", 12, 7, "arriba")
	await cuadros(2)
	ok(M.objeto_en(12, 6) == null, "la Dra. Blanco ya no está en las Vegas")

	# ---- misión 14: el Plan Periurbano
	M.cargar_mapa("caceres", 2, 14, "arriba")
	await cuadros(2)
	var dra = M.objeto_en(2, 13)
	ok(dra != null and str(dra.get("id", "")) == "dra_blanco_puerta" and str(dra.get("nombre", "")) == "la Dra. Blanco", "la Dra. Blanco espera en la puerta del parque")
	await paso_desde("caceres", 2, 14, "izquierda")
	ok(M.mapa_id == "caceres" and M.jx == 2, "sin la llave no se pasa: la cadena cierra la puerta")
	marca = vistos.size()
	await hablar_desde("caceres", 2, 14, "arriba")
	ok(Misiones.estado("plan_periurbano") == "activa" and Partida.bandera("llave_parque") and not Partida.bandera("parque_abierto"), "la Dra. Blanco da «El Plan Periurbano» y la llave (bandera de inicio llave_parque)")
	ok(dicho("Bienvenido al Plan Periurbano del Jabalí.", marca) and dicho("Pasa, que tú tienes buena mano y yo tengo las botas.", marca), "con sus frases del guion")
	ok(M.transitable(1, 14), "la cadena ya no está")
	marca = vistos.size()
	await paso_desde("caceres", 1, 14, "izquierda")
	ok(M.mapa_id == "parque" and M.jx == 24 and M.jy == 7, "por la puerta se entra andando en el Parque del Príncipe (%s %d,%d)" % [M.mapa_id, M.jx, M.jy])
	ok(Misiones.estado("plan_periurbano") == "hecha" and Partida.bandera("parque_abierto"), "al entrar se cumple la 14 (parque_abierto)")
	ok(dicho("Huele a césped mojado y a cubo de basura.", marca), "y sale el texto de entrada")
	ok(M.objeto_en(23, 6) != null and str(M.objeto_en(23, 6).get("id", "")) == "dra_blanco_parque", "la Dra. Blanco está dentro, junto a la puerta")
	ok(str(M.objeto_en(24, 9).get("rotulo", "")) == "Cáceres" and M.letra(25, 7) == ",", "la salida a Cáceres tiene su camino y su cartel con flecha")
	await paso_desde("parque", 24, 7, "derecha")
	ok(M.mapa_id == "caceres" and M.jx == 1 and M.jy == 14 and M.objeto_en(2, 13) == null, "del parque se vuelve a Cáceres, y la Dra. Blanco ya no está fuera (%s %d,%d)" % [M.mapa_id, M.jx, M.jy])
	reg = PantallaRegion.new()
	M.cargar_mapa("parque", 24, 7, "izquierda")
	P.abrir(reg)
	await cuadros(2)
	ok(reg.sitio_actual() == "caceres", "en el mapa de la región, el parque cuenta como Cáceres")
	P.cerrar(reg)

	# ---- el parque: carteles y encuentros solo de noche
	ok(_texto_de(M.objeto_en(5, 6)).begins_with("Ribera del Marco. Un arroyo con zarzas y árboles"), "cartel del arroyo")
	ok(_texto_de(M.objeto_en(12, 6)).begins_with("Contenedor sin tapa.") and _texto_de(M.objeto_en(13, 6)).begins_with("Contenedor sin tapa."), "contenedores sin tapa")
	ok(M.objeto_en(17, 9) == null and M.objeto_en(4, 7) == null and M.objeto_en(12, 12) == null and M.objeto_en(20, 13) == null and M.objeto_en(17, 2) == null, "todavía no hay cartel de las migas, ni Barrigón, ni matriarca, ni capturadero, ni niños")
	ok(str(M.mapa["encuentros"].get("y", "")) == "parque" and Datos.casillas["y"].get("encuentro", false), "el césped alto del parque es la zona «parque»")
	var solo_noche := true
	for e in Datos.encuentros["parque"]:
		if not e.get("solo_noche", false):
			solo_noche = false
	ok(solo_noche and P.sortear_encuentro("parque").is_empty(), "de día la hierba del parque no da encuentros")
	var de_dia: int = await rondar(120)
	ok(de_dia == -1, "120 pasos de día por el césped alto: ningún encuentro")
	Datos._noche_forzada = 1
	var cuenta := {"rayon": 0, "hozon": 0}
	var niveles_bien := true
	for k in 400:
		var r: Dictionary = P.sortear_encuentro("parque")
		cuenta[r["especie"]] = int(cuenta.get(r["especie"], 0)) + 1
		if r["especie"] == "rayon" and (r["nivel"] < 11 or r["nivel"] > 13):
			niveles_bien = false
		if r["especie"] == "hozon" and (r["nivel"] < 12 or r["nivel"] > 14):
			niveles_bien = false
	ok(cuenta.size() == 2 and cuenta["rayon"] > cuenta["hozon"] and cuenta["hozon"] > 60 and niveles_bien, "de noche: Rayón (11 a 13) sobre todo y algún Hozón (12 a 14): %s de 400" % str(cuenta))
	Datos._noche_forzada = 0

	# ---- misión 15: la señora de las migas
	marca = vistos.size()
	await hablar_con("senora_migas")
	ok(dicho("Señora: ¡Pobrecitos! Con el hambre que tienen. Mira qué morritos.", marca) and Misiones.estado("senora_de_las_migas") == "", "antes de la misión, la señora solo dice lo suyo")
	await hablar_con("dra_blanco_parque")
	ok(Misiones.estado("senora_de_las_migas") == "activa" and dicho("está montando un comedor de jabalíes.", marca), "la Dra. Blanco da «La señora de las migas»")
	marca = vistos.size()
	await hablar_con("dra_blanco_parque")
	ok(dicho("Las palomas la siguen; los jabalíes, también.", marca), "y si se vuelve sin hacerlo, dice dónde está")
	marca = vistos.size()
	await hablar_con("senora_migas")
	ok(Misiones.estado("senora_de_las_migas") == "vuelta" and dicho("Pesa como un armario.", marca) and dicho("Tú: En muchas ciudades, sí.", marca) and dicho("Vale. A mi nieto.", marca), "la señora se convence: toca volver")
	var perras: int = Partida.cuantos("perras")
	marca = vistos.size()
	await hablar_con("dra_blanco_parque")
	ok(Misiones.estado("senora_de_las_migas") == "hecha" and Partida.bandera("migas_quitadas") and Partida.cuantos("perras") == perras + 40, "misión 15 cumplida: 40 perras y migas_quitadas")
	ok(Misiones.estado("mesa_puesta") == "activa" and dicho("Para un jabalí, eso es un restaurante con estrella.", marca), "y en la misma conversación da «Mesa puesta»")
	M.cargar_mapa("parque", 17, 10, "arriba")
	await cuadros(2)
	ok(_texto_de(M.objeto_en(17, 9)).begins_with("Prohibido dar de comer a los animales silvestres."), "sale el cartel de «Prohibido dar de comer» junto a los bancos")
	ok(_texto_de(M.objeto_en(16, 9)).contains("A mi nieto."), "la señora ya no habla de pobrecitos")

	# ---- misión 16: mesa puesta
	M.cargar_mapa("caceres", 5, 13, "arriba")
	await cuadros(2)
	ok(_texto_de(M.objeto_en(5, 12)).begins_with("Contenedor sin tapa."), "el contenedor de la plaza, sin tapa")
	marca = vistos.size()
	await hablar_con("frutera")
	ok(Misiones.estado("mesa_puesta") == "vuelta" and dicho("¡Me han comido tres melones!", marca) and dicho("le invito al compost.", marca), "la frutera cuenta lo suyo: toca volver")
	perras = Partida.cuantos("perras")
	var caldo: int = Partida.cuantos("caldo")
	marca = vistos.size()
	await hablar_con("dra_blanco_parque")
	ok(Misiones.estado("mesa_puesta") == "hecha" and Partida.bandera("mesa_quitada") and Partida.cuantos("perras") == perras + 40 and Partida.cuantos("caldo") == caldo + 1, "misión 16 cumplida: 40 perras, 1 caldo y mesa_quitada")
	ok(Misiones.estado("rayones_en_el_tobogan") == "activa" and dicho("Yo me fío, pero me fío más si me traes uno.", marca), "y da «Rayones en el tobogán»")
	M.cargar_mapa("parque", 12, 7, "arriba")
	await cuadros(2)
	ok(_texto_de(M.objeto_en(12, 6)).begins_with("Contenedor con tapa y cierre.") and str(M.objeto_en(13, 6).get("sprite", "")) == "casillas/contenedor_tapa", "los contenedores del parque ya tienen tapa")
	M.cargar_mapa("caceres", 5, 13, "arriba")
	await cuadros(2)
	ok(_texto_de(M.objeto_en(5, 12)).begins_with("Contenedor con tapa y cierre."), "y el de la plaza también")

	# ---- misión 17: capturar un Rayón, de noche
	marca = vistos.size()
	await hablar_con("dra_blanco_parque")
	ok(Misiones.estado("rayones_en_el_tobogan") == "activa" and dicho("Si oyes uno grave, es la madre: sal de ahí.", marca), "sin Rayón, la Dra. Blanco espera")
	Datos._noche_forzada = 1
	var combates := 0
	var capturado := false
	var especies_vistas := {}
	for vuelta in 60:
		if capturado:
			break
		var pasos: int = await rondar(400)
		if pasos < 0:
			break
		combates += 1
		await pasar_textos()
		var c = el_combate()
		if c == null:
			break
		especies_vistas[c.rival["especie"]] = true
		if c.rival["especie"] == "rayon":
			var antes_eq: int = Partida.datos["equipo"].size() + Partida.datos["caja"].size()
			var rr: String = await a_redes()
			capturado = rr == "captura" and Partida.datos["equipo"].size() + Partida.datos["caja"].size() == antes_eq + 1
		else:
			await combatir()
		Partida.curar_equipo()
	Datos._noche_forzada = 0
	ok(capturado and _tengo("rayon") and str(Partida.datos["cuaderno"].get("rayon", "")) == "capturada", "de noche, andando por el césped alto, sale un Rayón y se captura con la red (%d combates; salieron %s)" % [combates, str(especies_vistas.keys())])
	perras = Partida.cuantos("perras")
	var finas: int = Partida.cuantos("red_fina")
	marca = vistos.size()
	await hablar_con("dra_blanco_parque")
	ok(Misiones.estado("rayones_en_el_tobogan") == "hecha" and Partida.bandera("rayones_contados") and Partida.cuantos("perras") == perras + 30 and Partida.cuantos("red_fina") == finas + 2, "misión 17 cumplida: 30 perras, 2 redes finas y rayones_contados")
	ok(_tengo("rayon") and dicho("Quédatelo, que contigo va a estar mejor que en un tobogán.", marca), "el Rayón se queda en el equipo")
	ok(Misiones.estado("barrigon_otra_vez") == "activa" and dicho("Con respeto, que es un señor mayor.", marca), "y da «Barrigón, otra vez»")
	var cria := Alimana.crear("rayon", 13)
	var ev: Array = Alimana.ganar_exp(cria, Alimana.exp_para_subir(13))
	ok(cria["especie"] == "hozon" and cria["nivel"] == 14 and ev.any(func(e): return e["tipo"] == "etapa"), "un Rayón que llega al nivel 14 se convierte en Hozón")
	ok(Alimana.crear("rayon", 12)["ataques"] == ["embestida", "carrera", "hozada", "polvareda"] and Datos.alimanas["rayon"]["tipo"] == "tierra" and str(Datos.alimanas["rayon"]["fuente"]) == "Sin contrastar", "ficha de Rayón: tierra, sus cuatro ataques del nivel 12 (tabla de progresión) y fuente «Sin contrastar»")

	# ---- misión 18: Barrigón, otra vez (primero se pierde a propósito)
	M.cargar_mapa("parque", 5, 7, "izquierda")
	await cuadros(2)
	var bar = M.objeto_en(4, 7)
	ok(bar != null and str(bar.get("id", "")) == "barrigon_parque", "Barrigón está en la entrada del arroyo")
	marca = vistos.size()
	await hablar_con("dra_blanco_parque")
	ok(dicho("Busca la roca con orejas. Ahora con collar.", marca), "sin ganarle, la Dra. Blanco espera")
	var guardado: Array = []
	for ind in Partida.datos["equipo"]:
		guardado.append(ind["nivel"])
		ind["nivel"] = 2
		ind["vida"] = 1
	marca = vistos.size()
	await hablar_desde("parque", 5, 7, "izquierda")
	var c18 = el_combate()
	ok(c18 != null and not c18.captura_fija and c18.rival["especie"] == "hozon" and c18.rival["nivel"] == 14 and Alimana.nombre(c18.rival) == "Barrigón" and c18.reserva.is_empty(), "Barrigón: combate fijo, Hozón de nivel 14, sin red")
	ok(dicho("Una luz verde parpadea en su cuello.", marca) and dicho("Es Barrigón. Te reconoce. No parece que se alegre.", marca), "con su texto de antes")
	var rd: String = await combatir()
	ok(rd == "derrota" and M.mapa_id == "parque" and M.jx == 23 and M.jy == 7 and not Partida.bandera("vencido_barrigon_parque") and Partida.datos["equipo"][0]["vida"] > 1, "si se pierde, se despierta en la puerta del parque con las alimañas curadas (%s, %s %d,%d)" % [rd, M.mapa_id, M.jx, M.jy])
	for k in Partida.datos["equipo"].size():
		Partida.datos["equipo"][k]["nivel"] = guardado[k]
		Alimana.curar(Partida.datos["equipo"][k])
	perras = Partida.cuantos("perras")
	marca = vistos.size()
	await hablar_desde("parque", 5, 7, "izquierda")
	var rb: String = await combatir()
	ok(rb == "victoria" and Partida.bandera("vencido_barrigon_parque") and Partida.cuantos("perras") == perras, "ganar a Barrigón vale (sin capturarlo) y no da perras (%s)" % rb)
	ok(dicho("da media vuelta arroyo arriba, hacia el llano.", marca) and dicho("como pensando en el tobogán. Luego sigue andando.", marca), "con su texto de después")
	M.cargar_mapa("parque", 5, 7, "izquierda")
	await cuadros(2)
	ok(M.objeto_en(4, 7) == null, "Barrigón se ha ido")
	finas = Partida.cuantos("red_fina")
	marca = vistos.size()
	await hablar_con("dra_blanco_parque")
	ok(Misiones.estado("barrigon_otra_vez") == "hecha" and Partida.bandera("arroyo_cerrado") and Partida.cuantos("perras") == perras + 60 and Partida.cuantos("red_fina") == finas + 2, "misión 18 cumplida: 60 perras, 2 redes finas y arroyo_cerrado")
	ok(Misiones.estado("matriarca_del_parque") == "activa" and dicho("Tú encarázalos hacia allí. Yo cierro.", marca), "y da «La matriarca del parque»")
	M.cargar_mapa("parque", 5, 7, "izquierda")
	await cuadros(2)
	ok(M.objeto_en(4, 7) != null and str(M.objeto_en(4, 7).get("sprite", "")) == "casillas/valla" and not M.transitable(4, 7), "hay una valla en la entrada del arroyo")
	ok(M.objeto_en(12, 12) != null and str(M.objeto_en(12, 12).get("id", "")) == "matriarca_parque" and M.objeto_en(20, 13) != null, "la matriarca y el capturadero están junto al estanque")

	# ---- misión 19: la matriarca del parque (la jefa)
	marca = vistos.size()
	await hablar_con("dra_blanco_parque")
	ok(dicho("una madre jabalina defiende a los suyos como nadie.", marca), "sin ganarle, la Dra. Blanco espera")
	perras = Partida.cuantos("perras")
	marca = vistos.size()
	await hablar_desde("parque", 12, 13, "arriba")
	var c19 = el_combate()
	var bien19: bool = c19 != null and not c19.captura_fija and c19.rival["especie"] == "rayon" and c19.rival["nivel"] == 12 and c19.rival["ataques"] == ["embestida"] and Alimana.nombre(c19.rival) == "Rayitas" and c19.reserva.size() == 2
	if bien19:
		bien19 = c19.reserva[0]["especie"] == "rayon" and c19.reserva[0]["nivel"] == 13 and Alimana.nombre(c19.reserva[0]) == "Trufa" and c19.reserva[1]["especie"] == "hozon" and c19.reserva[1]["nivel"] == 15 and c19.reserva[1]["ataques"] == ["embestida"] and Alimana.nombre(c19.reserva[1]) == "La Matriarca"
	ok(bien19, "la piara: Rayitas (Rayón 12), Trufa (Rayón 13) y La Matriarca (Hozón 15), solo con Embestida")
	ok(dicho("¡La matriarca y su piara no piensan moverse del parque!", marca), "con su texto de antes")
	var rm: String = await combatir()
	ok(rm == "victoria" and Partida.bandera("vencido_matriarca_parque") and Partida.cuantos("perras") == perras + 150, "ganar a los tres da 150 perras (%s)" % rm)
	ok(dicho("Sale Trufa, gruñendo muy serio.", marca) and dicho("Ahora va en serio.", marca) and dicho("¡Clac! La Dra. Blanco cierra la puerta.", marca), "con sus textos entre jabalí y jabalí y al ganar")
	perras = Partida.cuantos("perras")
	finas = Partida.cuantos("red_fina")
	caldo = Partida.cuantos("caldo")
	marca = vistos.size()
	await hablar_con("dra_blanco_parque")
	ok(Misiones.estado("matriarca_del_parque") == "hecha" and Partida.bandera("parque_limpio") and Partida.cuantos("perras") == perras + 150 and Partida.cuantos("red_fina") == finas + 3 and Partida.cuantos("caldo") == caldo + 2, "misión 19 cumplida: 150 perras, 3 redes finas, 2 caldos y parque_limpio")
	ok(dicho("Capturar es el último paso, no el primero.", marca) and dicho("a una finca del monte, lejos de carreteras y de toboganes.", marca) and dicho("Agente municipal (que llega corriendo): ¡Plan aprobado!", marca) and dicho("Y tú, al Jerte.", marca), "con el final del guion (los jabalíes, al monte)")

	# ---- después
	Partida.datos["caja"].clear()
	marca = vistos.size()
	await hablar_con("dra_blanco_parque")
	var arca_abierta = P.pila.back() if not P.pila.is_empty() else null
	ok(arca_abierta != null and arca_abierta.has_method("plan"), "y abre su arca, aunque esté vacía (desde el 15-12 es una pantalla completa: codigo/arca.gd)")
	if arca_abierta != null and arca_abierta.has_method("salir"):
		arca_abierta.salir()
	await cuadros(3)
	ok(dicho("La matriarca ya ha mandado su primera posición desde el monte.", marca), "después, la Dra. Blanco cuenta lo de la primera posición")
	M.cargar_mapa("parque", 17, 3, "arriba")
	await cuadros(2)
	ok(M.objeto_en(17, 2) != null and M.objeto_en(20, 13) == null and M.objeto_en(12, 12) == null, "en el parque hay niños en el tobogán, y ya no están ni la matriarca ni el capturadero")
	M.cargar_mapa("caceres", 12, 4, "arriba")
	await cuadros(2)
	var cartel = M.objeto_en(12, 3)
	ok(cartel != null and str(cartel.get("tipo", "")) == "cartel" and _texto_de(cartel).begins_with("Vía de la Plata.") and M.objeto_en(13, 3) == null and not M.transitable(12, 2), "en la puerta del norte ya no están la agente ni su valla: se ve el cartel de Plasencia (el mapa sigue sin dibujar)")
	marca = vistos.size()
	await hablar_desde("caceres", 20, 28, "derecha")
	await hablar_con("campanero")
	await hablar_con("hortelano")
	ok(dicho("Esta noche he contado cero jabalíes.", marca) and dicho("Arriba en la muralla está la cetrera", marca) and dicho("Este año los tomates han salido como puños.", marca), "el niño cuenta cero jabalíes; el campanero y el hortelano vuelven a lo suyo")
	var hechas := 0
	for id in orden.slice(12, 19):
		if Misiones.estado(id) == "hecha":
			hechas += 1
	ok(hechas == 7 and str(Misiones.diario().back()).contains("La matriarca del parque"), "las siete misiones de la tercera parte constan como cumplidas en el diario (%d de 7)" % hechas)
	var queda: Dictionary = Misiones.paso_siguiente("caceres")
	ok(queda.is_empty() or not orden.slice(12, 19).has(str(queda["mision"]["id"])), "la flecha ya no señala nada de la tercera parte")
	print("RESULTADO: %s (%d fallos)" % ["BIEN" if fallos == 0 else "MAL", fallos])
	get_tree().quit()
