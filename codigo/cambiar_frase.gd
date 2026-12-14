extends Control
## «CAMBIAR FRASE»: con la marca de creador y fuera de salas de amigos, cada bocadillo de diálogo de una persona,
## un cartel, un científico o un entrenador lleva abajo a la derecha una chapa ocre «Cambiar frase» (en ordenador,
## también la tecla F7). Tocarla NO pasa de página: abre un cuadro con quién habla, el mapa, la misión y el número de
## frase («frase 2 de 4»), «Ahora: …» con la frase tal cual, y un campo «Mejor así:» que empieza con esa misma frase.
## «Mandar al Mac» lo apunta en el servidor (pkh_nota_enviar, tipo «frase») con el ORIGEN de la frase (fichero, clave,
## página y línea) para que el Mac la cambie en su fichero. El juego NO cambia la frase aquí: hasta que el Mac la
## cambie y publique la beta, se sigue viendo igual. Al cerrar el cuadro se vuelve al diálogo, en la misma página.
##
## Está partido en bloques, de arriba abajo (como codigo/nota_mal.gd):
##
##   1. LO QUE CAMBIA DE UNA APP A OTRA  rótulos, tecla, de qué ficheros salen las frases y quién puede.
##   2. EL ORIGEN                        de dónde sale la frase que se ve: origen_de(dialogo).
##   3. LA CHAPA                         clase Chapa: la pastilla ocre dentro del bocadillo; también atiende la tecla.
##   4. EL CUADRO                        esta pantalla: reparto, pintado, dedo, ratón y teclado.
##
## El servidor y el tema son los del Panel de la beta (codigo/panel_beta.gd): PanelBeta.enviar_nota("frase", …), que
## pasa por su único punto de llamadas (PanelBeta.servidor en las pruebas), y todos los colores y medidas de TEMA.
##
## SEGURIDAD. Sin la marca de creador que da el servidor (Nube.creador) y con una sala de amigos abierta
## (PanelBeta.permiso()) no se pone la chapa, la tecla no hace nada y no se llama a nada. Aquí no hay nombres, claves
## ni códigos: se mandan el nombre y el PIN con que ya se ha entrado y el servidor lo vuelve a comprobar todo.
##
## EL ORIGEN, sin tocar los datos: quien lanza un diálogo puede darle un origen (Principal.decir(texto, origen), un
## diccionario opcional; hoy lo da el texto de entrada de un mapa). Si no lo da, el bocadillo se queda con la cosa con
## la que se está hablando (Mundo la apunta con hablar_con() / callar()) y aquí se busca la frase, tal cual se ve, en
## las claves de esa cosa, en las misiones, en las demás cosas del mapa y en los datos de la tienda y las revanchas.
## Encontrada, se lee el fichero fuente (MAPAS/<mapa>.txt o MISIONES/<n>_….txt, que van dentro del juego) para dar su
## número de línea. Si no se encuentra (frases escritas en el código, como las de la Profesora Encina), la chapa sale
## igual con lo que se sepa y «origen: desconocido»; el Mac la busca con `python3 herramientas/frases.py buscar`.
##
## ENGANCHES (lo único que se toca fuera de este fichero):
##   principal.gd  _ready(): CambiarFrase.instalar(self)   · decir(texto, origen = {}): el origen pasa al Dialogo
##   dialogo.gd    var origen  · _ready(): CambiarFrase.enganchar(self)  (pone la chapa si hay marca)
##   mundo.gd      interactuar(), _vigilancia() y _pisar_escondido(): hablar_con(self, o) antes y callar() después
##                 · _al_entrar(): da el origen del texto de entrada del mapa
##   panel_beta.gd TEMA: color «franja_ahora» (el fondo gris de «Ahora: …»)

signal cerrado(valor)   ## el cuadro pide cerrarse
signal asentado         ## ha terminado lo que estaba haciendo (para las pruebas)

const UI = preload("res://codigo/ui.gd")
const PanelBeta = preload("res://codigo/panel_beta.gd")

# =====================================================================================================
# 1. LO QUE CAMBIA DE UNA APP A OTRA
# =====================================================================================================

const TIPO := "frase"            ## tipo de nota en el servidor
const TECLA := KEY_F7            ## tecla en ordenador (con un bocadillo abierto)

## Ficheros de datos en que también puede estar una frase (se buscan línea a línea, tal cual va en el JSON).
const DATOS_JSON := ["datos/tienda.json", "datos/revanchas.json", "datos/objetos.json", "datos/config.json"]
## Las claves de una cosa del mapa que son frases (mapas.py; las de LISTAS llegan ya partidas en páginas).
const CLAVES_COSA := ["texto", "texto_entre", "texto_gana", "texto_despues", "texto_cumple", "texto_abre", "texto_debilitado"]
## Las de una misión.
const CLAVES_MISION := ["texto_inicio", "texto_pendiente", "texto_persona", "texto_fin"]

const TEXTOS := {
	"chapa": "Cambiar frase",
	"chapa_tecla": "Cambiar frase · F7",
	"titulo": "Cambiar frase",
	"linea_frase": "frase %d de %d",
	"linea_mision": "misión %s",
	"linea_sin_mision": "sin misión",
	"ahora": "Ahora: ",
	"mejor": "Mejor así:",
	"pregunta": "Mejor así (la frase entera, como quieras que quede):",
	"tocar": "Toca aquí para cambiarla",
	"teclado": "Intro: mandar  ·  Esc: cancelar",
	"mandar": "Mandar al Mac",
	"cancelar": "Cancelar",
	"pie": "Hasta que el Mac la cambie, la ves tal cual en tu beta.",
	"enviando": "Enviando al Mac…",
	"sin_cambios": "No has cambiado nada: así no se manda. Cámbiala o pulsa «Cancelar».",
	"enviada": "Enviada al Mac",
	"enviada_texto": "Hasta que el Mac la cambie, la ves tal cual en tu beta. Nota n.º %d: la sigues en Menú → Creador → Panel de la beta → «Tus notas».",
	"enviada_texto_sin_id": "Hasta que el Mac la cambie, la ves tal cual en tu beta. La sigues en Menú → Creador → Panel de la beta → «Tus notas».",
	"vale": "Vale",
	"sin_nombre": "Texto del juego",
	"cartel": "Cartel",
	"cosa": "Cosa",
}

## ¿Puede haber chapa ahora? Con la marca y sin sala de amigos (lo demás lo mira la chapa: bocadillo de arriba, etc.).
static func permiso() -> bool:
	return PanelBeta.permiso()

## Quien lleva las pantallas (Principal). Lo pone instalar().
static var P = null

## Con quién se está hablando ahora: {"cosa": Dictionary, "mapa": String}, o {} si con nadie. Lo pone Mundo.
static var hablando := {}

static func instalar(principal) -> void:
	P = principal

## Mundo: empieza una conversación con la cosa o (persona, cartel, entrenador…). Devuelve lo que había, para callar().
static func hablar_con(mundo, o: Dictionary) -> Dictionary:
	var antes := hablando
	hablando = {"cosa": o, "mapa": str(mundo.mapa_id)}
	return antes

## Mundo: acaba la conversación (vuelve a lo que había antes, por si una conversación sale dentro de otra).
static func callar(antes: Dictionary = {}) -> void:
	hablando = antes

## Dialogo: al abrirse, si hay marca, se queda con quién habla y se le pone la chapa.
static func enganchar(d: Control) -> void:
	if not permiso():
		return
	if (d.origen as Dictionary).is_empty() and not hablando.is_empty():
		d.origen = {"_cosa": hablando["cosa"], "_mapa": hablando["mapa"]}
	var c := Chapa.new()
	c.d = d
	c.name = "ChapaCambiarFrase"
	d.add_child(c)

## Origen que da quien lanza el diálogo: el texto de entrada de un mapa (cabecera «al_entrar»).
static func origen_al_entrar(mapa_id: String) -> Dictionary:
	return {"_mapa": mapa_id, "clave": "al_entrar"}

# =====================================================================================================
# 2. EL ORIGEN: de dónde sale la frase que se ve
# =====================================================================================================

## Todo lo que se sabe de la frase de la página que enseña el diálogo d. Siempre devuelve estas claves:
##   origen        "completo" (fichero, clave, página y línea) | "parcial" (falta algo) | "desconocido"
##   fichero       "MAPAS/caceres.txt", "MISIONES/03_el_cencerro_del_manso.txt", "datos/tienda.json" o ""
##   linea         número de línea en el fichero (desde 1), o 0
##   clave         "texto", "texto_entre", "texto_inicio", "al_entrar"… o ""
##   pagina        número de página dentro de esa clave (desde 1, contando también las {inicial=…}), o 0
##   paginas       cuántas páginas tiene esa clave, o 0
##   frase_actual  la frase tal cual se ve
##   frase_fichero la frase tal cual está en el fichero (con su {inicial=…} si lo lleva), o ""
##   valor_fichero la línea entera de esa clave en el fichero (todas sus páginas, con sus «|»), o ""
##   cosa          "COSA 4,3" (el bloque del mapa), o ""      · id_personaje, personaje
##   mapa          id del mapa                                · mision: {id, titulo, numero} o null
##   pagina_dialogo, paginas_dialogo: «frase n de m» tal como se ve en el bocadillo
static func origen_de(d) -> Dictionary:
	var t := str(d.paginas[d.i]) if d.i >= 0 and d.i < d.paginas.size() else ""
	var dado: Dictionary = d.origen if typeof(d.get("origen")) == TYPE_DICTIONARY else {}
	return buscar_origen(t, dado, d.i + 1, d.paginas.size())

static func buscar_origen(t: String, dado: Dictionary, n: int, m: int) -> Dictionary:
	var o: Dictionary = dado.get("_cosa", {}) if typeof(dado.get("_cosa")) == TYPE_DICTIONARY else {}
	var mapa_id := str(dado.get("_mapa", ""))
	if mapa_id == "" and P != null and P.mundo != null:
		mapa_id = str(P.mundo.mapa_id)
	var r := {"origen": "desconocido", "fichero": "", "linea": 0, "clave": "", "pagina": 0, "paginas": 0, "frase_actual": t,
		"frase_fichero": "", "valor_fichero": "", "cosa": "", "id_personaje": str(o.get("id", "")), "personaje": "", "mapa": mapa_id,
		"mision": null, "pagina_dialogo": n, "paginas_dialogo": m}
	var hallado := false
	# a) Lo ha dicho quien lanza el diálogo (hoy: el texto de entrada de un mapa).
	if str(dado.get("clave", "")) == "al_entrar" and mapa_id != "":
		var ae = Datos.mapa(mapa_id).get("al_entrar", {}).get("texto", [])
		hallado = _en_piezas(r, "al_entrar", ae, t)
		if hallado:
			_linea_en_mapa(r, mapa_id, {}, "al_entrar")
	# b) Una de las claves de la cosa con la que se habla.
	if not hallado and not o.is_empty():
		for k in CLAVES_COSA:
			if o.has(k) and _en_piezas(r, k, o[k], t):
				hallado = true
				_linea_en_mapa(r, mapa_id, o, k)
				break
	# c) Una misión (la de esta persona primero).
	if not hallado:
		hallado = _en_misiones(r, t, str(o.get("id", "")))
	# d) Otra cosa del mapa (el «texto_abre» de un paso que se abre al recoger algo) o su texto de entrada.
	if not hallado and mapa_id != "":
		var md: Dictionary = Datos.mapa(mapa_id)
		for q in md.get("objetos", []):
			for k in CLAVES_COSA:
				if not hallado and q.has(k) and _en_piezas(r, k, q[k], t):
					hallado = true
					_linea_en_mapa(r, mapa_id, q, k)
					if o.is_empty():
						o = q
		if not hallado and _en_piezas(r, "al_entrar", md.get("al_entrar", {}).get("texto", []), t):
			hallado = true
			_linea_en_mapa(r, mapa_id, {}, "al_entrar")
	# e) Los datos de la tienda, las revanchas…
	if not hallado:
		hallado = _en_datos(r, t)
	# Quién habla: lo que va delante de «:» en la frase («Aldonza: …»), si no, el nombre de la cosa.
	r["personaje"] = _quien(t, o)
	if r["id_personaje"] == "" and not o.is_empty():
		r["id_personaje"] = str(o.get("id", ""))
	if not hallado:
		r["origen"] = "desconocido"
	elif str(r["fichero"]) != "" and int(r["linea"]) > 0 and str(r["clave"]) != "" and int(r["pagina"]) > 0:
		r["origen"] = "completo"
	else:
		r["origen"] = "parcial"
	return r

## ¿Está t entre las páginas de este valor (lista o texto con «|»)? Si está, apunta clave, página y frase.
static func _en_piezas(r: Dictionary, clave: String, valor, t: String) -> bool:
	var piezas: Array = []
	if valor is Array:
		piezas = valor
	elif valor is String:
		for p in (valor as String).split("|", false):
			if p.strip_edges() != "":
				piezas.append(p.strip_edges())
	else:
		return false
	for k in piezas.size():
		var cruda := str(piezas[k]).strip_edges()
		if cruda == t or _sin_inicial(cruda) == t:
			r["clave"] = clave
			r["pagina"] = k + 1
			r["paginas"] = piezas.size()
			r["frase_fichero"] = cruda
			return true
	return false

## «{inicial=pincelin} Hola» -> «Hola».
static func _sin_inicial(s: String) -> String:
	# también las órdenes de escena de delante: {entra=…}, {sale}, {voz} (codigo/escena.gd)
	while s.begins_with("{inicial=") or s.begins_with("{entra=") or s.begins_with("{sale") or s.begins_with("{voz"):
		var fin := s.find("}")
		if fin < 0:
			break
		s = s.substr(fin + 1).strip_edges()
	return s

static func _en_misiones(r: Dictionary, t: String, quien: String) -> bool:
	var candidatas: Array = []
	for mi in Datos.misiones:
		for k in CLAVES_MISION:
			var prueba := {}
			if _en_piezas(prueba, k, str(mi.get(k, "")), t):
				prueba["m"] = mi
				candidatas.append(prueba)
	if candidatas.is_empty():
		return false
	var elegida: Dictionary = candidatas[0]
	for c in candidatas:
		if quien != "" and (str(c["m"].get("la_da", "")) == quien or str(c["m"].get("persona", "")) == quien):
			elegida = c
			break
	for k in ["clave", "pagina", "paginas", "frase_fichero"]:
		r[k] = elegida[k]
	var mi: Dictionary = elegida["m"]
	var fichero := _fichero_de_mision(str(mi["id"]))
	r["mision"] = {"id": str(mi["id"]), "titulo": str(mi.get("titulo", "")), "numero": fichero.get_file().get_slice("_", 0) if fichero != "" else ""}
	if candidatas.size() > 1:
		r["candidatos"] = candidatas.map(func(c): return "%s.%s:%d" % [c["m"]["id"], c["clave"], c["pagina"]])
	if fichero != "":
		r["fichero"] = fichero
		var lineas := _lineas(fichero)
		for i in lineas.size():
			var l := str(lineas[i])
			if l.begins_with(str(r["clave"]) + ":") and Array(_valor(l).split("|")).map(func(p): return p.strip_edges()).has(str(r["frase_fichero"])):
				r["linea"] = i + 1
				r["valor_fichero"] = _valor(l)
				break
	return true

## El fichero de la ficha de una misión («MISIONES/03_el_cencerro_del_manso.txt»), buscando su línea «id:».
static var _fichas := {}
static func _fichero_de_mision(id: String) -> String:
	if _fichas.is_empty():
		for f in DirAccess.get_files_at("res://MISIONES"):
			if f.ends_with(".txt") and f != "LEEME.md":
				for l in _lineas("MISIONES/" + f):
					if str(l).begins_with("id:"):
						_fichas[_valor(str(l))] = "MISIONES/" + f
						break
	return str(_fichas.get(id, ""))

## Busca la línea «clave: …» de esa cosa (bloque «COSA x,y») en MAPAS/<mapa>.txt. Sin cosa: en la cabecera del mapa.
## Si la cosa se ha movido (se ha apartado), se busca por su id; si no, cualquier bloque con esa frase en esa clave.
static func _linea_en_mapa(r: Dictionary, mapa_id: String, o: Dictionary, clave: String) -> void:
	var fichero := "MAPAS/%s.txt" % mapa_id
	var lineas := _lineas(fichero)
	if lineas.is_empty():
		return
	r["fichero"] = fichero
	var bloques: Array = []   # [{x, y, inicio, id, claves: {clave: linea}}]; el -1 es la cabecera
	var actual := {"x": -1, "y": -1, "inicio": 0, "id": "", "claves": {}}
	bloques.append(actual)
	var en_cosas := false
	var re := RegEx.create_from_string("^(?:COSA|PERSONA|CARTEL)?\\s*(\\d+)\\s*,\\s*(\\d+)$")
	for i in lineas.size():
		var s := str(lineas[i]).strip_edges()
		if s == "COSAS":
			en_cosas = true
			continue
		if s in ["MAPA", "SALIDAS"]:
			en_cosas = false
			continue
		var mm = re.search(s) if en_cosas and not (s.contains(":") and not s.begins_with("COSA")) else null
		if mm != null:
			actual = {"x": int(mm.get_string(1)), "y": int(mm.get_string(2)), "inicio": i + 1, "id": "", "claves": {}}
			bloques.append(actual)
			continue
		var dos := s.find(":")
		if dos > 0 and not s.begins_with("//"):
			var k := s.substr(0, dos).strip_edges()
			if k == "id":
				actual["id"] = _valor(s)
			if not actual["claves"].has(k):
				actual["claves"][k] = i + 1
	var buscada := str(r["frase_fichero"])
	var tiene := func(b: Dictionary) -> bool:
		if not b["claves"].has(clave):
			return false
		var v := _valor(str(lineas[int(b["claves"][clave]) - 1]))
		return Array(v.split("|")).map(func(p): return p.strip_edges()).has(buscada)
	var elegido = null
	if o.is_empty():
		if tiene.call(bloques[0]):
			elegido = bloques[0]
	else:
		for criterio in ["sitio", "id", "cualquiera"]:
			for b in bloques.slice(1):
				var vale: bool = (criterio == "sitio" and int(b["x"]) == int(o.get("x", -9)) and int(b["y"]) == int(o.get("y", -9))) \
					or (criterio == "id" and str(o.get("id", "")) != "" and str(b["id"]) == str(o.get("id", ""))) or criterio == "cualquiera"
				if vale and tiene.call(b):
					elegido = b
					break
			if elegido != null:
				break
	if elegido == null:
		return
	r["linea"] = int(elegido["claves"][clave])
	r["valor_fichero"] = _valor(str(lineas[int(r["linea"]) - 1]))
	if int(elegido["x"]) >= 0:
		r["cosa"] = "COSA %d,%d" % [elegido["x"], elegido["y"]]

## En los datos JSON (tienda, revanchas…): la línea que lleva la frase entre comillas, tal cual va en el fichero.
static func _en_datos(r: Dictionary, t: String) -> bool:
	if t.length() < 4:
		return false
	var buscada := "\"" + t.replace("\\", "\\\\").replace("\"", "\\\"") + "\""
	for f in DATOS_JSON:
		var lineas := _lineas(f)
		for i in lineas.size():
			var l := str(lineas[i])
			if l.contains(buscada):
				r["fichero"] = f
				r["linea"] = i + 1
				var mm := RegEx.create_from_string("^\\s*\"([^\"]+)\"\\s*:").search(l)
				r["clave"] = mm.get_string(1) if mm != null else ""
				r["pagina"] = 1
				r["paginas"] = 1
				r["frase_fichero"] = t
				r["valor_fichero"] = l.strip_edges()
				return true
	return false

static func _lineas(rel: String) -> PackedStringArray:
	var ruta := "res://" + rel
	if not FileAccess.file_exists(ruta):
		return PackedStringArray()
	return FileAccess.get_file_as_string(ruta).replace("\r", "").split("\n")

static func _valor(l: String) -> String:
	var dos := l.find(":")
	return l.substr(dos + 1).strip_edges() if dos >= 0 else ""

## Quién habla: «Aldonza» si la frase empieza por «Aldonza: …»; si no, el nombre de la cosa («El niño del tirachinas»),
## «Cartel «Alcazaba»» en un cartel, o «Texto del juego».
static func _quien(t: String, o: Dictionary) -> String:
	var dos := t.find(": ")
	if dos > 0 and dos <= 28 and not t.substr(0, dos).contains(".") and not t.substr(0, dos).contains("¡") and not t.substr(0, dos).contains("¿"):
		return t.substr(0, dos)
	if o.is_empty():
		return TEXTOS["sin_nombre"]
	var n := str(o.get("nombre", ""))
	if n == "" and str(o.get("id", "")) != "":
		n = str(Datos.personas.get(str(o["id"]), {}).get("nombre", ""))
	if n != "":
		return n.substr(0, 1).to_upper() + n.substr(1)
	match str(o.get("tipo", "")):
		"cartel":
			return TEXTOS["cartel"] + (" «%s»" % str(o["rotulo"]) if str(o.get("rotulo", "")) != "" else "")
		"npc":
			return str(o.get("id", TEXTOS["sin_nombre"]))
	return TEXTOS["cosa"]

## La línea gris de debajo del título: «Aldonza · Cáceres · misión 12 · frase 2 de 4».
static func linea_de(r: Dictionary) -> String:
	var trozos: Array = [str(r["personaje"])]
	var sitio := PanelBeta.nombre_mapa(str(r["mapa"]))
	if sitio != "":
		trozos.append(sitio)
	if r["mision"] != null:
		trozos.append(TEXTOS["linea_mision"] % (str(r["mision"]["numero"]) if str(r["mision"]["numero"]) != "" else str(r["mision"]["id"])))
	else:
		trozos.append(TEXTOS["linea_sin_mision"])
	trozos.append(TEXTOS["linea_frase"] % [int(r["pagina_dialogo"]), int(r["paginas_dialogo"])])
	return " · ".join(trozos)

## Lo que se manda en «contexto» (todo en datos sencillos: pasa por JSON).
static func contexto(r: Dictionary) -> Dictionary:
	var c := r.duplicate(true)
	c["quien"] = r["personaje"]   # lo que enseña la tarjeta de «Tus notas»
	c["mapa_nombre"] = PanelBeta.nombre_mapa(str(r["mapa"]))
	if P != null and P.mundo != null:
		c["jugador"] = {"x": int(P.mundo.jx), "y": int(P.mundo.jy), "dir": str(P.mundo.dir)}
	var ps: Dictionary = Misiones.paso_siguiente()
	c["mision_en_curso"] = str(ps["mision"]["id"]) if not ps.is_empty() else null
	var tt := Time.get_datetime_dict_from_system()
	c["hora"] = "%04d-%02d-%02d %02d:%02d" % [tt["year"], tt["month"], tt["day"], tt["hour"], tt["minute"]]
	c["sello_beta"] = PanelBeta.sello_propio()
	c["beta"] = PanelBeta.es_beta()
	c["manejo"] = Partida.manejo
	c["inicial"] = str(Partida.datos.get("banderas", {}).get("inicial", ""))
	return c

## Casilla que se manda con la nota: la de la cosa que habla si se sabe; si no, la del jugador.
static func casilla_de(d) -> Vector2i:
	var o = d.origen.get("_cosa") if typeof(d.get("origen")) == TYPE_DICTIONARY else null
	if typeof(o) == TYPE_DICTIONARY and o.has("x"):
		return Vector2i(int(o["x"]), int(o["y"]))
	if P != null and P.mundo != null:
		return Vector2i(int(P.mundo.jx), int(P.mundo.jy))
	return Vector2i(-1, -1)

## Lo que hace la chapa (y la tecla): abre el cuadro sobre el diálogo y espera a que se cierre. El diálogo sigue en su página.
static func abrir(d) -> void:
	if not permiso() or P == null or P.pila.is_empty() or P.pila.back() != d:
		return
	var r := origen_de(d)
	var c: Control = (load("res://codigo/cambiar_frase.gd") as GDScript).new()
	c.P2 = P
	c.dialogo = d
	c.origen = r
	c.linea = linea_de(r)
	c.texto = str(r["frase_actual"])
	var casilla := casilla_de(d)
	c.datos_base = {"mapa": str(r["mapa"]), "x": casilla.x, "y": casilla.y, "sello_beta": PanelBeta.sello_propio(), "contexto": contexto(r)}
	P.abrir(c)
	await c.cerrado
	P.cerrar(c)

# =====================================================================================================
# 3. LA CHAPA (pastilla ocre abajo a la derecha del bocadillo; también atiende la tecla)
# =====================================================================================================

## La caja del bocadillo y su triángulo de «seguir», tal como los pinta codigo/dialogo.gd (Dialogo.CAJA,
## TEXTO_POS, TEXTO_ANCHO, TEXTO_TAM y TRIANGULO: si se mueven allí, se mueven aquí).
const CAJA := Rect2(20, 548, 920, 152)
const TEXTO_POS := Vector2(48, 562)
const TEXTO_ANCHO := 864.0
const TEXTO_TAM := 30
const TRIANGULO_X := 894.0
const TRIANGULO_ARRIBA := 668.0

class Chapa extends Control:
	const CF = preload("res://codigo/cambiar_frase.gd")
	var d                       ## el Dialogo
	var _apretado := false
	var _origenes := {}         ## página -> origen ya buscado
	var dentro := true          ## true: dentro del bocadillo, abajo a la derecha; false: encima, porque el texto llega ahí
	var _sitio_de := ""         ## para qué página y tamaño se calculó el sitio (se calcula una vez, no en cada cuadro)
	var _sitio := Rect2()

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		focus_mode = Control.FOCUS_NONE
		visible = false

	func k() -> float:
		return 960.0 / 540.0 if CF.P != null and CF.P.panel != null and CF.P.panel.visible else 1.2

	## El origen de la página que se ve (se busca una vez por página).
	func origen() -> Dictionary:
		if not _origenes.has(d.i):
			_origenes[d.i] = CF.origen_de(d)
		return _origenes[d.i]

	## ¿Se enseña ahora? Con la marca, siendo el bocadillo de arriba, con texto y sin lista de opciones. En un combate,
	## solo si la frase es de alguien (texto_entre de un entrenador), no los avisos del combate.
	func toca() -> bool:
		if not CF.permiso() or CF.P == null or CF.P.pila.is_empty() or CF.P.pila.back() != d or d.is_queued_for_deletion():
			return false
		if d.auto or not d.opciones.is_empty() or d.paginas.is_empty() or d.i >= d.paginas.size() or str(d.paginas[d.i]).strip_edges() == "":
			return false
		var en_combate := false
		for n in CF.P.pila:
			if n.has_method("saltar_entrada"):
				en_combate = true
		var conocido: bool = str(origen()["origen"]) != "desconocido"
		return conocido or (not (d.origen as Dictionary).is_empty() and not en_combate)

	func rotulo() -> String:
		return CF.TEXTOS["chapa_tecla"] if Partida.manejo == "teclado" else CF.TEXTOS["chapa"]

	## Dónde va: abajo a la derecha dentro del bocadillo, a la izquierda del triángulo; si alguna línea del texto
	## llegaría hasta ahí, justo encima del bocadillo, a la derecha. Nunca tapa el texto ni el triángulo.
	func sitio() -> Rect2:
		var clave := "%d:%s:%s" % [d.i, k(), rotulo()]
		if clave == _sitio_de:
			return _sitio
		_sitio_de = clave
		var kk := k()
		var tam := PanelBeta._l("menudo", kk)
		var w := roundf(UI.ancho_texto(rotulo(), tam) + tam * 1.3 + 30 * kk)
		var h := maxf(roundf(tam * 1.3 + 14 * kk), 64.0 if kk > 1.5 else 40.0) + PanelBeta._m("sombra_boton", kk)
		var r := Rect2(TRIANGULO_X - 12 - w, CF.CAJA.end.y - 8 - h, w, h)
		dentro = not _texto_toca(r)
		if not dentro:
			r.position = Vector2(CF.CAJA.end.x - w, CF.CAJA.position.y - 8 - h)
		_sitio = r
		return r

	func _texto_toca(r: Rect2) -> bool:
		# Mide lo que pinta el bocadillo: con el tema común, el texto sin el nombre (que va en su pestaña)
		# y con la letra del tema (Dialogo.cuerpo() y Dialogo.letra()).
		var letra: Font = d.letra() if d.has_method("letra") else UI.fuente()
		var p := TextParagraph.new()
		p.add_string(d.cuerpo() if d.has_method("cuerpo") else str(d.paginas[d.i]), letra, CF.TEXTO_TAM)
		p.width = CF.TEXTO_ANCHO
		p.break_flags = TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND
		var y := CF.TEXTO_POS.y + CF.TEXTO_TAM - letra.get_ascent(CF.TEXTO_TAM)
		for i in p.get_line_count():
			var lt := p.get_line_size(i)
			var fila := Rect2(CF.TEXTO_POS.x, y, lt.x, lt.y)
			if fila.grow(4).intersects(r):
				return true
			y += lt.y
		return false

	func _process(_dt: float) -> void:
		var si := toca()
		if si != visible:
			visible = si
			_apretado = false
		if not si:
			return
		var r := sitio()
		if r.position != position or r.size != size:
			position = r.position
			size = r.size
		queue_redraw()

	func _draw() -> void:
		var kk := k()
		var sombra := PanelBeta._m("sombra_boton", kk)
		var hundido := sombra * 0.5 if _apretado else 0.0
		var cara := Rect2(Vector2(0, hundido), size - Vector2(0, sombra))
		if not _apretado:
			PanelBeta._redonda(self, Rect2(Vector2(0, sombra), cara.size), PanelBeta.TEMA["tinta"], PanelBeta.PILDORA)
		PanelBeta._redonda(self, cara, PanelBeta.TEMA["boton_principal"], PanelBeta.PILDORA, PanelBeta._m("borde", kk), PanelBeta.TEMA["tinta"])
		var tam := PanelBeta._l("menudo", kk)
		var alto_t := UI.fuente().get_height(tam)
		var x := 15.0 * kk
		var y := cara.position.y + (cara.size.y - alto_t) / 2.0
		CF.lapiz(self, Rect2(x, y + alto_t * 0.08, alto_t * 0.84, alto_t * 0.84), kk)
		PanelBeta._parrafo(self, Vector2(x + tam * 1.3, y), rotulo(), -1, tam, PanelBeta.TEMA["tinta"], true)

	func _gui_input(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
			accept_event()   # el toque es de la chapa: no pasa a nada más (no avanza el diálogo)
			if ev.pressed:
				_apretado = true
			elif _apretado:
				_apretado = false
				if Rect2(Vector2.ZERO, size).has_point(ev.position) and toca():
					CF.abrir(d)
			queue_redraw()

	## La tecla (F7). Sin permiso, o sin la chapa a la vista, no hace nada.
	func _unhandled_input(ev: InputEvent) -> void:
		if ev is InputEventKey and ev.pressed and not ev.echo and (ev.keycode == CF.TECLA or ev.physical_keycode == CF.TECLA):
			if visible and toca():
				get_viewport().set_input_as_handled()
				CF.abrir(d)

## El lápiz «✎», pintado a mano (la letra del navegador no lo trae).
static func lapiz(ci: CanvasItem, r: Rect2, k: float) -> void:
	var t: Color = PanelBeta.TEMA["tinta"]
	var g := maxf(1.5, roundf(1.5 * k))
	var a := r.position + Vector2(r.size.x * 0.12, r.size.y * 0.88)   # punta
	var b := r.position + Vector2(r.size.x * 0.88, r.size.y * 0.12)   # cabeza
	var dir := (b - a).normalized()
	var n := Vector2(-dir.y, dir.x) * r.size.x * 0.16
	var p1 := a + dir * r.size.x * 0.28
	var cuerpo := PackedVector2Array([p1 + n, b + n, b - n, p1 - n])
	ci.draw_colored_polygon(cuerpo, PanelBeta.TEMA["teja"])
	ci.draw_colored_polygon(PackedVector2Array([a, p1 + n, p1 - n]), PanelBeta.TEMA["carta"])
	ci.draw_polyline(PackedVector2Array([a, p1 + n, b + n, b - n, p1 - n, a]), t, g, true)
	ci.draw_line(p1 + n, p1 - n, t, g, true)

# =====================================================================================================
# 4. EL CUADRO
# =====================================================================================================

var P2                        ## quien lleva las pantallas
var dialogo                   ## el bocadillo del que sale la frase (se queda debajo, en su página)
var origen := {}              ## lo que da origen_de()
var linea := ""               ## la línea gris de debajo del título
var datos_base := {}          ## mapa, x, y, sello_beta, contexto (sin el texto)
var texto := ""               ## «Mejor así:» (empieza con la frase actual)
var nota_error := ""
var fase := "frase"           ## frase | enviada
var ocupado := false
var sel_modal := 0            ## 0 = «Mandar al Mac», 1 = «Cancelar»
var id_enviada := -1
var ultimo_envio := {}        ## lo último que se ha mandado (para las pruebas)
var zona_forzada := Rect2()
var sobre_el_mapa := true     ## Principal: no es pantalla completa; el mapa (parado) se ve detrás
var panel_quieto := true      ## panel táctil: sin botones mientras está abierto

var _editor: TextEdit
var _toque := {"activo": false}

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not _con_cuadro_del_navegador():
		_poner_editor.call_deferred()

func _soy_la_de_arriba() -> bool:
	return P2 != null and not P2.pila.is_empty() and P2.pila.back() == self and not is_queued_for_deletion()

# ---------------------------------------------------------------- lo que hace

func _accion(id: String) -> void:
	if ocupado:
		return
	match id:
		"mandar":
			await mandar()
		"cancelar", "vale":
			_quitar_editor()
			cerrado.emit(0)
		"escribir":
			await _escribir()
	queue_redraw()

## ¿La frase escrita es la misma que se ve (sin contar espacios de más)?
func sin_cambios() -> bool:
	return PanelBeta.limpiar_texto_nota(_texto_escrito()) == PanelBeta.limpiar_texto_nota(str(origen.get("frase_actual", "")))

## Manda la frase nueva. Si no ha cambiado nada, o tiene menos de 3 letras, no se manda: se dice en el cuadro.
func mandar() -> void:
	if fase != "frase":
		return
	var t := PanelBeta.limpiar_texto_nota(_texto_escrito())
	if sin_cambios():
		nota_error = TEXTOS["sin_cambios"]
		queue_redraw()
		asentado.emit()
		return
	if t.length() < PanelBeta.TEXTO_NOTA_MIN:
		nota_error = PanelBeta.mensaje("falta_texto")
		queue_redraw()
		asentado.emit()
		return
	var datos: Dictionary = datos_base.duplicate(true)
	datos["texto"] = t
	ultimo_envio = datos
	ocupado = true
	nota_error = ""
	queue_redraw()
	var r: Dictionary = await PanelBeta.enviar_nota(TIPO, datos)
	ocupado = false
	if str(r["estado"]) == "ok":
		fase = "enviada"
		id_enviada = int(r.get("id", -1))
		_quitar_editor()
	else:
		nota_error = PanelBeta.mensaje(str(r["estado"]))  # el cuadro sigue abierto, con lo escrito
	queue_redraw()
	asentado.emit()

# ---------------------------------------------------------------- el texto

## En el móvil con navegador se escribe con el cuadro del navegador (Principal.pedir_texto, que empieza con lo escrito:
## la frase actual); en lo demás, aquí mismo, en un campo que ya trae la frase.
func _con_cuadro_del_navegador() -> bool:
	return OS.has_feature("web") and P2 != null and P2.get("tactil") != null

func _escribir() -> void:
	if fase != "frase" or not _con_cuadro_del_navegador():
		return
	var t: String = await P2.pedir_texto(TEXTOS["pregunta"], texto, PanelBeta.TEXTO_NOTA_MAX)
	if t != "":
		poner_texto(t)

## Deja escrito ese texto (lo usan el cuadro del navegador y las pruebas).
func poner_texto(t: String) -> void:
	texto = t.replace("\n", " ").substr(0, PanelBeta.TEXTO_NOTA_MAX)
	nota_error = ""
	if _editor != null:
		_editor.text = texto
	queue_redraw()

func _texto_escrito() -> String:
	return _editor.text if _editor != null else texto

func _poner_editor() -> void:
	if fase != "frase" or _editor != null:
		return
	_editor = TextEdit.new()
	_editor.text = texto
	_editor.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	_editor.context_menu_enabled = false
	var k: float = plan()["k"]
	var caja := StyleBoxFlat.new()
	caja.bg_color = PanelBeta.TEMA["blanco"]
	caja.border_color = PanelBeta.TEMA["tinta"]
	caja.set_border_width_all(int(PanelBeta._m("borde", k)))
	caja.set_corner_radius_all(int(PanelBeta._m("radio_campo", k)))
	caja.set_content_margin_all(roundf(10 * k))
	for estado in ["normal", "focus", "read_only"]:
		_editor.add_theme_stylebox_override(estado, caja)
	for c in ["font_color", "caret_color", "font_selected_color"]:
		_editor.add_theme_color_override(c, PanelBeta.TEMA["tinta"])
	_editor.add_theme_color_override("selection_color", PanelBeta.TEMA["halo"])
	_editor.text_changed.connect(_al_escribir)
	_editor.gui_input.connect(_tecla_editor)
	add_child(_editor)
	_colocar_editor()
	_editor.grab_focus.call_deferred()
	(func():
		if _editor != null:
			_editor.set_caret_line(0)
			_editor.set_caret_column(_editor.text.length())).call_deferred()

func _quitar_editor() -> void:
	if _editor != null:
		texto = _editor.text
		_editor.queue_free()
		_editor = null

func _colocar_editor() -> void:
	if _editor == null:
		return
	var pl := plan()
	var r: Rect2 = _cuadro(pl)["campo"]
	_editor.position = r.position
	_editor.size = r.size
	_editor.add_theme_font_size_override("font_size", PanelBeta._l("campo", float(pl["k"])))

func _al_escribir() -> void:
	var t := _editor.text
	var limpio := t.replace("\n", " ").substr(0, PanelBeta.TEXTO_NOTA_MAX)
	if limpio != t:
		var col := mini(_editor.get_caret_column(), limpio.length())
		_editor.text = limpio
		_editor.set_caret_line(0)
		_editor.set_caret_column(col)
	nota_error = ""
	queue_redraw()

func _tecla_editor(ev: InputEvent) -> void:
	if ev is InputEventKey and ev.pressed and not ev.echo:
		if ev.keycode == KEY_ENTER or ev.keycode == KEY_KP_ENTER:
			_editor.accept_event()
			_accion("mandar")
		elif ev.keycode == KEY_ESCAPE:
			_editor.accept_event()
			_accion("cancelar")

# ---------------------------------------------------------------- teclado, dedo y ratón

func entrada(a: String) -> void:
	if ocupado:
		return
	match fase:
		"frase":
			match a:
				"izquierda": sel_modal = 0
				"derecha": sel_modal = 1
				"aceptar": _accion("mandar" if sel_modal == 0 else "cancelar")
				"cancelar": _accion("cancelar")
		"enviada":
			if a in ["aceptar", "cancelar", "menu"]:
				_accion("vale")
	queue_redraw()

func _input(ev: InputEvent) -> void:
	if not _soy_la_de_arriba() or not (ev is InputEventMouseButton) or ev.button_index != MOUSE_BUTTON_LEFT:
		return
	var pos: Vector2 = make_input_local(ev).position
	if ev.pressed:
		_toque = {"activo": true, "zona": zona_en(pos)}
		if _toque["zona"] != "":
			get_viewport().set_input_as_handled()
	elif _toque["activo"]:
		_toque["activo"] = false
		var z := str(_toque["zona"])
		if z != "" and zona_en(pos) == z:
			get_viewport().set_input_as_handled()
			_accion(z)

## Qué se puede tocar ahora: [{"id", "r"}] en coordenadas de esta pantalla.
func zonas() -> Array:
	var c := _cuadro(plan())
	var res: Array = []
	if fase == "frase":
		if _editor == null:
			res.append({"id": "escribir", "r": c["campo"]})
		res.append({"id": "mandar", "r": c["mandar"]})
		res.append({"id": "cancelar", "r": c["cancelar"]})
	else:
		res.append({"id": "vale", "r": c["vale"]})
	return res

func zona_en(p: Vector2) -> String:
	for z in zonas():
		if (z["r"] as Rect2).has_point(p):
			return str(z["id"])
	return ""

## Para las pruebas: pulsa esa zona como lo haría un dedo. false si no está a la vista.
func pulsar_zona(id: String) -> bool:
	if ocupado:
		return false
	for z in zonas():
		if str(z["id"]) == id:
			_accion(id)
			return true
	return false

# ---------------------------------------------------------------- reparto

## El trozo de mapa que se ve, en las unidades de esta pantalla (960 de ancho; en el móvil en vertical, más alto).
func zona() -> Rect2:
	if zona_forzada.size != Vector2.ZERO:
		return zona_forzada
	var arriba := 0.0
	var capa := get_parent()
	if capa is Control:
		arriba = -(capa as Control).position.y
	var alto := 720.0
	if P2 != null and P2.get("marco") != null:
		alto = P2.marco.size.y - P2.solape
	return Rect2(0, arriba, 960, alto)

func plan() -> Dictionary:
	var z := zona()
	var alta := z.size.y >= 1000.0
	return {"z": z, "alta": alta, "k": 960.0 / 540.0 if alta else 1.2}

## Dónde va cada cosa. El cuadro va encima del bocadillo (que se sigue viendo debajo); si no cabe, centrado.
func _cuadro(pl: Dictionary) -> Dictionary:
	var k: float = pl["k"]
	var z: Rect2 = pl["z"]
	var x := roundf(22 * k)
	var w := 960.0 - 2 * x
	var px := 6 + roundf(20 * k)
	var wi := w - 2 * px
	var c := {"xi": x + px, "wi": wi}
	var hueco := Rect2(z.position, Vector2(z.size.x, minf(z.end.y, CAJA.position.y - 8) - z.position.y))
	var y := 6 + roundf(18 * k)
	var claves: Array = []
	if fase == "enviada":
		c["y_titulo"] = y
		y += PanelBeta._alto(TEXTOS["enviada"], wi, PanelBeta._l("cuadro", k)) + roundf(8 * k)
		c["y_texto"] = y
		y += PanelBeta._alto(_texto_enviada(), wi, PanelBeta._l("cuerpo", k)) + roundf(14 * k)
		c["y_botones"] = y
		y += roundf(46 * k) + roundf(18 * k) + 6
		claves = ["y_titulo", "y_texto", "y_botones"]
	else:
		c["y_titulo"] = y
		y += PanelBeta._alto(TEXTOS["titulo"], wi, PanelBeta._l("cuadro", k)) + roundf(2 * k)
		c["y_linea"] = y
		y += PanelBeta._alto(linea, wi, PanelBeta._l("menudo", k)) + roundf(10 * k)
		var dentro := roundf(10 * k)
		c["y_ahora"] = y
		c["alto_ahora"] = PanelBeta._alto(_texto_ahora(), wi - 2 * dentro, PanelBeta._l("cuerpo", k)) + 2 * dentro
		y += float(c["alto_ahora"]) + roundf(10 * k)
		c["y_mejor"] = y
		y += PanelBeta._alto(TEXTOS["mejor"], wi, PanelBeta._l("cuerpo", k)) + roundf(6 * k)
		var margen := 4 + roundf(10 * k)
		var alto_campo := clampf(PanelBeta._alto(_texto_escrito() if _texto_escrito() != "" else "x", wi - 2 * margen - roundf(12 * k), PanelBeta._l("campo", k)) + 2 * margen + roundf(8 * k), roundf(70 * k), roundf(220 * k))
		c["y_campo"] = y
		c["alto_campo"] = alto_campo
		y += alto_campo + roundf(4 * k)
		c["y_cuenta"] = y
		y += PanelBeta._l("menudo", k) * 1.3 + roundf(6 * k)
		if nota_error != "":
			c["y_error"] = y
			y += PanelBeta._alto(nota_error, wi, PanelBeta._l("nota", k)) + roundf(8 * k)
		c["y_botones"] = y
		y += roundf(46 * k) + roundf(8 * k)
		c["y_pie"] = y
		y += PanelBeta._alto(TEXTOS["pie"], wi, PanelBeta._l("menudo", k)) + roundf(18 * k) + 6
		claves = ["y_titulo", "y_linea", "y_ahora", "y_mejor", "y_campo", "y_cuenta", "y_error", "y_botones", "y_pie"]
	var donde := hueco if hueco.size.y >= y + 20.0 else z
	var arriba := donde.position.y + maxf(10.0, floorf((donde.size.y - y) / 2.0))
	if donde == hueco:
		arriba = donde.end.y - y - maxf(10.0, roundf(10 * k))   # pegado encima del bocadillo
		arriba = maxf(arriba, donde.position.y + 10.0)
	c["caja"] = Rect2(x, arriba, w, y)
	for clave in claves:
		if c.has(clave):
			c[clave] = float(c[clave]) + arriba
	var alto_b := roundf(46 * k)
	if fase == "enviada":
		c["vale"] = Rect2(x + px + wi / 4.0, float(c["y_botones"]), wi / 2.0, alto_b)
	else:
		c["ahora"] = Rect2(x + px, float(c["y_ahora"]), wi, float(c["alto_ahora"]))
		c["campo"] = Rect2(x + px, float(c["y_campo"]), wi, float(c["alto_campo"]))
		var ancho_b := (wi - roundf(10 * k)) / 2.0
		c["mandar"] = Rect2(x + px, float(c["y_botones"]), ancho_b, alto_b)
		c["cancelar"] = Rect2(x + px + ancho_b + roundf(10 * k), float(c["y_botones"]), ancho_b, alto_b)
	return c

func _texto_ahora() -> String:
	return TEXTOS["ahora"] + "«" + str(origen.get("frase_actual", "")) + "»"

func _texto_enviada() -> String:
	return TEXTOS["enviada_texto"] % id_enviada if id_enviada >= 0 else TEXTOS["enviada_texto_sin_id"]

# ---------------------------------------------------------------- pintar (todo sale de PanelBeta.TEMA)

func _draw() -> void:
	var pl := plan()
	var z: Rect2 = pl["z"]
	var k: float = pl["k"]
	var T: Dictionary = PanelBeta.TEMA
	var c := _cuadro(pl)
	# Velo sobre el mapa, pero no sobre el bocadillo: se sigue leyendo de dónde sale la frase.
	var b := CAJA
	draw_rect(Rect2(0, z.position.y, 960, b.position.y - z.position.y), T["velo"])
	draw_rect(Rect2(0, b.end.y, 960, maxf(0.0, z.end.y - b.end.y)), T["velo"])
	draw_rect(Rect2(0, b.position.y, b.position.x, b.size.y), T["velo"])
	draw_rect(Rect2(b.end.x, b.position.y, 960 - b.end.x, b.size.y), T["velo"])
	PanelBeta._caja(self, c["caja"], T["papel"], PanelBeta._m("radio_caja", k), k, PanelBeta._m("sombra_caja", k))
	var xi: float = c["xi"]
	var wi: float = c["wi"]
	if fase == "enviada":
		PanelBeta._visto(self, Vector2(xi, float(c["y_titulo"]) + PanelBeta._l("cuadro", k) * 0.15), PanelBeta._l("cuadro", k) * 0.9, T["oliva"])
		PanelBeta._parrafo(self, Vector2(xi + PanelBeta._l("cuadro", k) * 1.2, c["y_titulo"]), TEXTOS["enviada"], wi, PanelBeta._l("cuadro", k), T["tinta"], true)
		PanelBeta._parrafo(self, Vector2(xi, c["y_texto"]), _texto_enviada(), wi, PanelBeta._l("cuerpo", k), T["tinta"])
		PanelBeta._boton(self, c["vale"], T["boton_vale"], TEXTOS["vale"], k, true)
		return
	PanelBeta._parrafo(self, Vector2(xi, c["y_titulo"]), TEXTOS["titulo"], wi, PanelBeta._l("cuadro", k), T["tinta"], true)
	PanelBeta._parrafo(self, Vector2(xi, c["y_linea"]), linea, wi, PanelBeta._l("menudo", k), T["gris"], true)
	var ra: Rect2 = c["ahora"]
	PanelBeta._redonda(self, ra, T["franja_ahora"], PanelBeta._m("radio_franja", k))
	var dentro := roundf(10 * k)
	PanelBeta._parrafo(self, ra.position + Vector2(dentro, dentro), _texto_ahora(), ra.size.x - 2 * dentro, PanelBeta._l("cuerpo", k), T["tinta"])
	PanelBeta._parrafo(self, Vector2(xi, c["y_mejor"]), TEXTOS["mejor"], wi, PanelBeta._l("cuerpo", k), T["tinta"])
	var escrito := _texto_escrito()
	if _editor == null:
		var campo: Rect2 = c["campo"]
		PanelBeta._caja(self, campo, T["blanco"], PanelBeta._m("radio_campo", k), k)
		var m := 4 + roundf(10 * k)
		PanelBeta._parrafo(self, campo.position + Vector2(m, m), TEXTOS["tocar"] if escrito == "" else escrito, campo.size.x - 2 * m, PanelBeta._l("campo", k), T["texto_apagado"] if escrito == "" else T["tinta"])
	PanelBeta._parrafo(self, Vector2(xi, c["y_cuenta"]), "%d / %d" % [PanelBeta.limpiar_texto_nota(escrito).length(), PanelBeta.TEXTO_NOTA_MAX], wi, PanelBeta._l("menudo", k), T["gris"], false, HORIZONTAL_ALIGNMENT_RIGHT)
	if _editor != null:
		PanelBeta._parrafo(self, Vector2(xi, c["y_cuenta"]), TEXTOS["teclado"], wi, PanelBeta._l("menudo", k), T["gris"])
	if c.has("y_error"):
		PanelBeta._parrafo(self, Vector2(xi, c["y_error"]), nota_error, wi, PanelBeta._l("nota", k), T["aviso"], true)
	PanelBeta._boton(self, c["mandar"], T["boton_vale"], TEXTOS["mandar"], k, sel_modal == 0)
	PanelBeta._boton(self, c["cancelar"], T["boton_neutro"], TEXTOS["cancelar"], k, sel_modal == 1, false, T["gris"])
	PanelBeta._parrafo(self, Vector2(xi, c["y_pie"]), TEXTOS["enviando"] if ocupado else TEXTOS["pie"], wi, PanelBeta._l("menudo", k), T["gris"])
	_colocar_editor()
