extends Control
## PANEL DE LA BETA (Menú > Creador > «Panel de la beta»).
##
## Qué es: una pantalla para que el dueño decida, cambio a cambio, qué está bien («Vale») y qué hay que
## mandar a corregir («A corregir», con una nota), y para pedir que la versión de pruebas pase a todos
## cuando todo está en «Vale». El juego no publica nada: solo apunta decisiones en el servidor; quien las
## atiende es el Mac.
##
## Es un MODELO pensado para copiarlo a otras apps. Está partido en bloques, de arriba abajo:
##
##   1. LO QUE CAMBIA DE UNA APP A OTRA  nombres de las funciones del servidor, rótulos y mensajes,
##                                      quién tiene permiso, de dónde salen el nombre y la clave,
##                                      por dónde se llama al servidor y qué versión se enseña.
##   2. EL CLIENTE                      lista(), decidir(), pasar_a_todos(): hablan con el servidor por un
##                                      único punto (llamar) y devuelven siempre un estado en texto.
##   3. LAS CUENTAS                     cuántos hay en cada estado y si el botón grande se enciende.
##   4. LA PANTALLA                     reparto, pintado, dedo, ratón y teclado.
##
## Para llevarlo a otra app solo hay que tocar el bloque 1 (y la opción de menú que lo abre).
## Lo que la pantalla necesita de quien la abre (aquí, Principal) es poco y está al final del bloque 1.
##
## SEGURIDAD. El panel solo existe con la marca que da el servidor al entrar con nombre y PIN
## (Nube.creador, en memoria). Sin la marca no hay opción de menú, la pantalla no se abre y ninguna función
## de este fichero llama al servidor. Aquí no hay nombres de cuenta, claves ni códigos: se mandan el nombre
## y el PIN con que ya se ha entrado, y el servidor vuelve a comprobarlo todo en cada llamada.
##
## SERVIDOR (supabase/20261213231628_pkh_panel_beta.sql). Tres funciones; contestan {"estado": ...}:
##   pkh_panel_lista(p_nombre, p_pin)            -> ok + cambios[], paso_pendiente, ultimo_paso
##   pkh_panel_decidir(p_nombre, p_pin, p_cambio, p_veredicto, p_nota)   veredicto: vale | a_corregir
##   pkh_panel_pasar_a_todos(p_nombre, p_pin)    -> ok + cambios[]
## Estados: ok, pin, bloqueada, nuevo, datos, no_creador, veredicto, falta_nota, no_existe, ya_pedido,
## faltan_vales, nada. El cliente añade tres suyos: sin_conexion, sin_cuenta y apagado (sin permiso).
##
## NOTAS DEL CREADOR (supabase/20261213231933_pkh_notas_creador.sql), pestaña «Tus notas» y herramientas de la beta:
##   pkh_nota_enviar(p_nombre, p_pin, p_tipo, p_datos)  tipo: mal | frase | mapa      -> ok + id
##       p_datos: {texto, mapa, x, y, sello_beta, foto (JPEG en base64, 400.000 letras como mucho), contexto{}, cambios[]}
##   pkh_panel_notas(p_nombre, p_pin)                  -> ok + notas[] (las 40 últimas, sin foto)
##   pkh_panel_nota_foto(p_nombre, p_pin, p_id)        -> ok + foto (o null)
## Estados nuevos: tipo, falta_texto, cambios, foto_grande, demasiadas. El cliente añade sin_foto y foto_rota.
## Quien manda notas: codigo/nota_mal.gd («Esto está mal»), codigo/cambiar_frase.gd («frase») y codigo/editor_mapas.gd («mapa»).

signal cerrado(valor)   ## la pantalla pide cerrarse (lo emite «Volver»)
signal asentado         ## ha terminado lo que estaba haciendo (para las pruebas)

const UI = preload("res://codigo/ui.gd")
const Emojis = preload("res://codigo/emojis.gd")

# =====================================================================================================
# 1. LO QUE CAMBIA DE UNA APP A OTRA
# =====================================================================================================

## Nombres de las tres funciones del servidor.
const FUNCIONES := {
	"lista": "pkh_panel_lista",
	"decidir": "pkh_panel_decidir",
	"pasar": "pkh_panel_pasar_a_todos",
	"nota_enviar": "pkh_nota_enviar",
	"notas": "pkh_panel_notas",
	"nota_foto": "pkh_panel_nota_foto",
	"instancias": "pkh_panel_instancias",
	"instancia_marcar": "pkh_panel_instancia_marcar",
	"obras": "pkh_panel_obras",
}

## Notas del creador: lo mismo que exige el servidor.
const TIPOS_NOTA := ["mal", "frase", "mapa"]
const TEXTO_NOTA_MIN := 3       ## letras como poco en «mal» y «frase»
const TEXTO_NOTA_MAX := 1000
const FOTO_MAX := 400000        ## letras de la foto en base64
const CAMBIOS_MAX := 400        ## casillas de un cambio de mapa
const NOTA_LISTA_MAX := 300     ## letras del texto de una nota que se enseñan en su tarjeta

const NOTA_MIN := 3     ## letras que tiene que tener la nota como poco (lo mismo que exige el servidor)
const NOTA_MAX := 500   ## y como mucho
const TITULO_MAX := 60
const RESUMEN_MAX := 400
const AVISO_MAX := 300

## Todos los rótulos de la pantalla.
const TEXTOS := {
	"titulo": "PANEL DE LA BETA",
	"mi_version": "Tu beta",
	"mi_version_no_beta": "Esta versión",
	"la_de_todos": "Todos tienen",
	"sin_dato": "—",
	"volver": "Volver",
	"cargando": "Mirando qué hay en la beta…",
	"enviando": "Enviando al servidor…",
	"vacio": "No hay ningún cambio esperando en la beta.",
	"desde": "En beta desde el %s",
	"corregido": "El Mac lo ha corregido (%d). Míralo y vuelve a decidir.",
	"avisa": "El Mac avisa: ",
	"tu_nota": "Tu nota: ",
	"vale": "Vale",
	"corregir": "A corregir",
	"nota_titulo": "%s: a corregir",
	"nota_pregunta": "¿Qué hay que arreglar? Una o dos frases.",
	"nota_tocar": "Toca aquí para escribir",
	"nota_ayuda_teclado": "Intro: mandar  ·  Esc: cancelar",
	"nota_pie": "Queda apuntado como decisión tuya, con tu partida, día y hora.",
	"mandar": "Mandar al Mac",
	"cancelar": "Cancelar",
	"pasar": "Pasar la beta a todos",
	"pasar_cuenta": "%d de %d con «Vale»",
	"pasar_falta": "%d de %d con «Vale». Se enciende cuando estén todos.",
	"pasar_nada": "No hay nada pendiente en la beta.",
	"ultimo_paso": "Último paso a todos: %s.",
	"confirmar_titulo": "¿Pasar la beta a todos?",
	"confirmar_texto": "Esto lo verán todas las partidas, también tu «blanco».",
	"confirmar_si": "Sí, a todos",
	"confirmar_no": "Todavía no",
	"confirmar_pie": "El Mac lo hace en su próxima vuelta. Aquí verás el último paso a todos cuando esté.",
	"confirmar_corregido": " (corregido)",
	"confirmar_mas": "… y %d más",
	"pedido": "Pedido: el Mac lo pasa en su próxima vuelta",
	"aviso_titulo": "No se ha podido",
	"aviso_ok": "Vale",
	"error_titulo": "El panel no se ha podido abrir",
	"reintentar": "Reintentar",
	# pestañas y «Tus notas»
	"pest_cambios": "Cambios",
	"pest_notas": "Tus notas",
	"pest_cuenta": "%s (%d)",
	"cargando_notas": "Trayendo tus notas…",
	"vacio_notas": "Todavía no has mandado ninguna nota. «Esto está mal» sale arriba a la derecha del mapa.",
	"error_notas": "No se han podido traer tus notas",
	"nota_mal": "Esto está mal",
	"nota_frase": "Frase",
	"nota_mapa": "Mapa",
	"nota_otra": "Nota",
	"nota_instancia": "Instancia",
	"nota_cambios": "%s, %d cambios",
	"nota_casilla": "casilla %s,%s",
	"nota_respuesta": "El Mac: ",
	"nota_descartada": "El Mac la ha descartado sin decir por qué.",
	"ver_foto": "Ver foto",
	"ocultar_foto": "Ocultar foto",
	# pestaña «Jugadores»: las instancias que los jugadores entregan en el Ayuntamiento
	"pest_jugadores": "Jugadores",
	"pest_nuevas": "%s · %d",
	"cargando_jug": "Trayendo las instancias de los jugadores…",
	"vacio_jug": "Todavía no ha entregado nadie una instancia en el Ayuntamiento de Badajoz.",
	"jug_titulo": "%s · %s",
	"jug_version": "versión %s",
	"jug_leida": "leída",
	"jug_al_mac": "mandada al Mac",
	"leido": "Leído",
	"al_mac": "Mandar al Mac",
	"ir_alli": "Ir allí",
	"jug_casilla": "casilla %d, %d",
	"jug_adelantado": "adelantado",
	"filtro": "Filtro: %s  ›",
	"filtro_todas": "Todas",
	"filtro_adelantado": "Acceso adelantado",
	"vacio_filtro": "Con ese filtro no hay ninguna.",
	"ir_no_esta": "Ese mapa no está en la versión que estás jugando.",
}

## Chapa de cada asunto de una instancia.
const CHAPAS_ASUNTO := {"me_gusta": "ME GUSTA", "algo_falla": "ALGO FALLA", "pido_algo": "PIDO ALGO", "mapa": "EL MAPA", "idea": "UNA IDEA"}  # las dos últimas, de «Sugerir aquí» (acceso adelantado)
const PESTANAS := ["cambios", "notas", "jugadores"]

const CHAPAS := {"por_mirar": "POR MIRAR", "vale": "VALE", "a_corregir": "A CORREGIR"}
## Chapa de cada estado de una nota (lo pone el Mac).
const CHAPAS_NOTA := {"enviada": "ENVIADA", "en_curso": "EL MAC ESTÁ EN ELLO", "en_beta": "EN TU BETA: MÍRALO", "descartada": "DESCARTADA"}

## Qué se le dice a la persona con cada estado que no es «ok».
const MENSAJES := {
	"sin_conexion": "No hay conexión con el servidor. No se ha apuntado nada: prueba otra vez dentro de un rato.",
	"sin_cuenta": "Esta partida no tiene nombre y PIN guardados en este aparato. Entra desde el título con «Entrar con nombre y PIN».",
	"apagado": "El panel de la beta solo está en la partida de creador, y no con una sala de amigos abierta.",
	"pin": "El PIN guardado en este aparato no coincide con el de la partida. Sal al título y entra otra vez con nombre y PIN.",
	"bloqueada": "La partida está bloqueada por demasiados intentos con el PIN equivocado. Espera un cuarto de hora.",
	"nuevo": "El servidor no conoce ninguna partida con este nombre. Sal al título y entra otra vez con nombre y PIN.",
	"datos": "El nombre o el PIN guardados no tienen la forma correcta (nombre de 2 a 12 letras y PIN de 4 cifras).",
	"no_creador": "El servidor dice que esta partida no es la de creador. El panel no hace nada.",
	"veredicto": "El servidor no ha entendido la decisión. No se ha apuntado nada.",
	"falta_nota": "Escribe qué hay que arreglar (al menos 3 letras). Sin nota no se manda a corregir.",
	"no_existe": "Ese cambio ya no está en la lista: se ha pasado a todos o se ha retirado. La lista se ha puesto al día.",
	"ya_pedido": "Ya estaba pedido: el Mac lo pasa en su próxima vuelta. No hace falta pedirlo otra vez.",
	"faltan_vales": "Todavía queda algún cambio por mirar o a corregir. La lista se ha puesto al día.",
	"nada": "No hay ningún cambio con «Vale» que pasar a todos.",
	# notas del creador
	"tipo": "El servidor no conoce ese tipo de nota. No se ha mandado nada.",
	"falta_texto": "Escribe qué pasa (al menos 3 letras). Sin texto no se manda.",
	"cambios": "El cambio de mapa no trae casillas, o trae más de 400. No se ha mandado nada.",
	"foto_grande": "La foto pesa demasiado para el servidor (más de 400.000 letras). No se ha mandado nada.",
	"demasiadas": "Hoy ya se han mandado 200 notas: el servidor no admite más hasta mañana. No se ha mandado nada.",
	"sin_foto": "Esa nota no tiene foto en el servidor.",
	"foto_rota": "La foto ha llegado, pero no se puede leer como imagen.",
	# instancias de los jugadores
	"ya_mandada": "Esa instancia ya estaba mandada al Mac. La lista se ha puesto al día.",
	"accion": "El servidor no ha entendido qué hacer con la instancia. No se ha apuntado nada.",
	"inst_no_existe": "Esa instancia ya no está en el servidor. La lista se ha puesto al día.",
}

# -----------------------------------------------------------------------------------------------------
# TEMA (el aspecto). Es el de los controles v3 (maqueta/tema_paneles_2026-12-14.css): claro, borde fino
# (los colores de base salen ya del tema común de codigo/ui.gd; aquí quedan los usos propios del panel)
# de esquinas redondeadas y sombra dura abajo. TODOS los colores y medidas de aspecto de este fichero
# salen de este bloque: cuando el juego tenga un tema común, se cambia este bloque por el común y no hay
# que buscar colores sueltos. Las medidas van en puntos de la maqueta (un móvil de 540 de ancho) y al
# pintar se multiplican por «k» (ver plan()).
# -----------------------------------------------------------------------------------------------------
const TEMA := {
	# colores de base: los del tema común de ui.gd (un solo sitio para todo el juego). «teja» aquí es la clara
	# de los botones del panel (su CSS, maqueta/tema_paneles_2026-12-14.css); la del tema común es UI.TEJA.
	"tinta": UI.T_TINTA, "papel": UI.FONDO, "carta": UI.TARJETA, "blanco": UI.BLANCO,
	"amarillo": UI.MIEL, "oliva": UI.OLIVA, "pizarra": UI.PIZARRA, "teja": UI.TEJA_SUAVE,
	"gris": UI.T_GRIS,
	# dónde se usa cada uno
	"fondo": Color("e4e4dd"), "fondo_raya": Color("e4e4dd"),       # detrás de las cajas (tema común: liso, sin rayas)
	"pie": Color("efefea"),                                        # franja del botón grande (el claro del panel de botones v3)
	"boton_principal": Color("f2e08a"), "boton_apagado": Color("d9d9d2"), "texto_apagado": Color("a6a69f"),
	"boton_vale": Color("8a9a45"), "boton_corregir": Color("d98a62"), "boton_neutro": Color("f8f7ef"),
	"texto_boton": Color("ffffff"),
	"chapa_por_mirar": Color("d9d9d2"), "chapa_vale": Color("8a9a45"), "chapa_a_corregir": Color("d98a62"),
	"aviso": Color("b5603a"), "franja_nota": Color("f6e2d6"), "franja_corregido": Color("fbf3c9"),
	"punteado": Color("d9d9d2"),
	"franja_ahora": Color("e4e4dd"),                              # «Ahora: …» de «Cambiar frase» (codigo/cambiar_frase.gd)
	# notas del creador: chapa por estado (y la tinta de su letra), botón «Esto está mal» y la marca en la foto
	"chapa_enviada": Color("f2e08a"), "chapa_en_curso": Color("4a6f8c"), "chapa_en_beta": Color("8a9a45"), "chapa_descartada": Color("8b8b86"),
	"tinta_enviada": Color("2a2a2a"), "tinta_en_curso": Color("ffffff"), "tinta_en_beta": Color("ffffff"), "tinta_descartada": Color("ffffff"),
	"boton_mal": Color("d98a62"), "marca_foto": Color("c8321e"),
	"chapa_me_gusta": Color("8a9a45"), "chapa_algo_falla": Color("d98a62"), "chapa_pido_algo": Color("4a6f8c"), "chapa_mapa": Color("8a9a45"), "chapa_idea": Color("4a6f8c"),   # asunto de una instancia
	"tarjeta_apagada": Color("ecebe4"),                           # instancia ya leída
	"icono_mal": Color("d98a62"), "icono_frase": Color("4a6f8c"), "icono_mapa": Color("8a9a45"),
	"editor_nuevo": Color("d99a2b"), "editor_rejilla": Color(0.08, 0.1, 0.09, 0.22),   # editor de mapas: borde discontinuo de lo nuevo y rejilla
	"halo": Color(0.784, 0.314, 0.157, 0.35),                      # alrededor de lo elegido
	"velo": Color(0.082, 0.098, 0.090, 0.45),                      # sobre la pantalla, bajo un cuadro
	# medidas
	"borde": 3.0, "halo_ancho": 4.0,
	"radio_caja": 20.0, "radio_tarjeta": 16.0, "radio_campo": 14.0, "radio_franja": 10.0,
	"sombra_caja": 5.0, "sombra_tarjeta": 4.0, "sombra_boton": 4.0,
	# letra (la del juego: el proyecto no trae una letra redonda)
	"letra": {"titulo": 28, "cuadro": 26, "nombre": 22, "campo": 20, "boton": 19, "cuerpo": 18, "texto": 17, "nota": 16, "menudo": 15},
}

## Tamaño de letra del tema, ya multiplicado.
static func _l(cual: String, k: float) -> int:
	return int(float(TEMA["letra"][cual]) * k)

## Medida del tema, ya multiplicada y redonda.
static func _m(cual: String, k: float) -> float:
	return roundf(float(TEMA[cual]) * k)

## EL ÚNICO PUNTO por el que se llama al servidor. Vacío = el de verdad (Nube.llamar).
## Las pruebas ponen aquí un servidor simulado: un Callable(funcion: String, cuerpo: Dictionary) que devuelve
## lo que contestaría el servidor (un Dictionary) o null si no hay conexión.
static var servidor: Callable = Callable()

## Minutos que hay que sumar a la hora universal para tener la del aparato. NADA = lo que diga el aparato.
## (Las pruebas lo fijan para no depender del reloj de la máquina.)
const NADA := 99999
static var desfase_min := NADA

## ¿Puede usarse el panel ahora? Solo con la marca del servidor, y nunca con una sala de amigos abierta.
static func permiso() -> bool:
	return Nube.creador == true and not Red.activo

## Nombre y clave con que ya se ha entrado: {"nombre", "pin"}, o {} si la partida no tiene cuenta.
static func credenciales() -> Dictionary:
	var n = Partida.datos.get("nube", {})
	if typeof(n) != TYPE_DICTIONARY or str(n.get("nombre", "")) == "" or str(n.get("pin", "")) == "":
		return {}
	return {"nombre": str(n["nombre"]), "pin": str(n["pin"])}

## La llamada de verdad. Devuelve lo que conteste el servidor o null si no hay conexión.
static func _transporte(funcion: String, cuerpo: Dictionary) -> Variant:
	if servidor.is_valid():
		return await servidor.call(funcion, cuerpo)
	if not Nube.activa():
		return null  # sin servidor configurado, o dentro de una prueba que no ha pedido red
	return await Nube.llamar(funcion, cuerpo)

## Sello de la versión que se está jugando (datos/version.txt del paquete), p. ej. «14-12 00:08». "" si no hay.
static func sello_propio() -> String:
	return preload("res://codigo/version.gd").sello()

## ¿Lo que se está jugando es la versión de pruebas?
static func es_beta() -> bool:
	return Nube.en_beta()

## Sello de la versión que tienen todos, o "" si desde aquí no se puede saber.
## En el navegador se saca del nombre del paquete estable que anuncia la propia página
## (GODOT_CONFIG.fileSizes: «juego-estable-MMDDHHMM.pck», lo pone herramientas/pagina_web.py).
## En ordenador no hay de dónde sacarlo sin inventar: "".
static func sello_de_todos() -> String:
	if not OS.has_feature("web"):
		return ""
	var v = JavaScriptBridge.eval("(function(){try{var k=Object.keys(GODOT_CONFIG.fileSizes||{});for(var i=0;i<k.length;i++){var m=/^juego-estable-(\\d{8})\\.pck$/.exec(k[i]);if(m)return m[1];}}catch(e){}return '';})()", true)
	return sello_legible(str(v) if v != null else "")

## «12132259» -> «13-12 22:59». Cualquier otra cosa -> "".
static func sello_legible(s: String) -> String:
	if s.length() != 8 or not s.is_valid_int():
		return ""
	return "%s-%s %s:%s" % [s.substr(2, 2), s.substr(0, 2), s.substr(4, 2), s.substr(6, 2)]

## Abre el panel desde un menú y espera a que se cierre. P es quien lleva las pantallas (aquí, Principal).
## De P se usa: abrir(nodo), cerrar(nodo), pila (lo de arriba es lo que atiende), pedir_texto(pregunta,
## inicial, máximo) para escribir en el móvil, y, si hay panel táctil bajo el juego, tactil y panel.
static func abrir(P) -> void:
	if not permiso():
		return
	var p: Control = (load("res://codigo/panel_beta.gd") as GDScript).new()
	p.P = P
	P.abrir(p)
	await p.cerrado
	P.cerrar(p)

# =====================================================================================================
# 2. EL CLIENTE: hablar con el servidor
# =====================================================================================================

## Llama a una de las tres funciones con el nombre y el PIN de la partida. Devuelve siempre un Dictionary
## con «estado». Sin permiso no llama: contesta «apagado».
static func llamar(clave: String, extra: Dictionary = {}) -> Dictionary:
	if not permiso():
		return {"estado": "apagado"}
	var c := credenciales()
	if c.is_empty():
		return {"estado": "sin_cuenta"}
	var cuerpo := {"p_nombre": c["nombre"], "p_pin": c["pin"]}
	cuerpo.merge(extra)
	var r = await _transporte(str(FUNCIONES[clave]), cuerpo)
	if not permiso():
		return {"estado": "apagado"}  # la marca se ha apagado mientras tanto: la respuesta no se usa
	if typeof(r) != TYPE_DICTIONARY or str(r.get("estado", "")) == "":
		return {"estado": "sin_conexion"}
	return r

## La lista de cambios: {"estado", "cambios": [...], "paso_pendiente": bool, "ultimo_paso": String}.
## Cada cambio sale limpio: {"id", "titulo", "resumen", "aviso", "estado", "vueltas", "nota", "en_beta_desde"}.
static func lista() -> Dictionary:
	var r: Dictionary = await llamar("lista")
	var res := {"estado": str(r.get("estado", "sin_conexion")), "cambios": [], "paso_pendiente": false, "ultimo_paso": ""}
	if res["estado"] != "ok":
		return res
	var cs = r.get("cambios", [])
	if typeof(cs) == TYPE_ARRAY:
		for c in cs:
			if typeof(c) != TYPE_DICTIONARY or str(c.get("id", "")) == "":
				continue
			var estado := str(c.get("estado", "por_mirar"))
			res["cambios"].append({
				"id": str(c["id"]),
				"titulo": _linea(c.get("titulo", "")).substr(0, TITULO_MAX),
				"resumen": _linea(c.get("resumen", "")).substr(0, RESUMEN_MAX),
				"aviso": _linea(c.get("aviso", "")).substr(0, AVISO_MAX),
				"estado": estado if CHAPAS.has(estado) else "por_mirar",
				"vueltas": int(c.get("vueltas", 0)) if typeof(c.get("vueltas")) in [TYPE_INT, TYPE_FLOAT] else 0,
				"nota": _linea(c.get("nota", "")).substr(0, NOTA_MAX),
				"en_beta_desde": str(c.get("en_beta_desde", "")) if c.get("en_beta_desde") != null else "",
			})
	res["paso_pendiente"] = typeof(r.get("paso_pendiente")) == TYPE_BOOL and r["paso_pendiente"] == true
	res["ultimo_paso"] = str(r["ultimo_paso"]) if r.get("ultimo_paso") != null else ""
	return res

## Apunta la decisión sobre un cambio. veredicto: «vale» o «a_corregir» (este, con nota). Devuelve el estado.
## Una nota vacía o de menos de 3 letras no se manda: contesta «falta_nota» sin llamar.
static func decidir(cambio: String, veredicto: String, nota: String = "") -> String:
	if not permiso():
		return "apagado"
	if not (veredicto in ["vale", "a_corregir"]):
		return "veredicto"
	nota = limpiar_nota(nota) if veredicto == "a_corregir" else ""
	if veredicto == "a_corregir" and nota.length() < NOTA_MIN:
		return "falta_nota"
	var r: Dictionary = await llamar("decidir", {"p_cambio": cambio, "p_veredicto": veredicto, "p_nota": nota})
	return str(r.get("estado", "sin_conexion"))

## Pide que la versión de pruebas pase a todos. Devuelve el estado.
static func pasar_a_todos() -> String:
	var r: Dictionary = await llamar("pasar")
	return str(r.get("estado", "sin_conexion"))

## ---- Notas del creador («Esto está mal», y luego «Cambiar frase» y el editor de mapas) ----------------

## Manda una nota al Mac. tipo: «mal», «frase» o «mapa». datos: {texto, mapa, x, y, sello_beta, foto, contexto, cambios}
## (foto: JPEG en base64 o nada; contexto: un diccionario con lo que ayude a encontrar el fallo).
## Devuelve {"estado", "id"}. Lo que el servidor rechazaría seguro no se manda: contesta el mismo estado sin llamar.
static func enviar_nota(tipo: String, datos: Dictionary) -> Dictionary:
	if not permiso():
		return {"estado": "apagado"}
	if not (tipo in TIPOS_NOTA):
		return {"estado": "tipo"}
	var d := datos.duplicate(true)
	d["texto"] = limpiar_texto_nota(str(d.get("texto", "")))
	if tipo in ["mal", "frase"] and str(d["texto"]).length() < TEXTO_NOTA_MIN:
		return {"estado": "falta_texto"}
	if tipo == "mapa":
		var cs = d.get("cambios")
		if typeof(cs) != TYPE_ARRAY or (cs as Array).is_empty() or (cs as Array).size() > CAMBIOS_MAX:
			return {"estado": "cambios"}
	else:
		d.erase("cambios")
	if d.get("foto") == null or str(d.get("foto")) == "":
		d.erase("foto")
	elif str(d["foto"]).length() > FOTO_MAX:
		return {"estado": "foto_grande"}
	if typeof(d.get("contexto")) != TYPE_DICTIONARY:
		d["contexto"] = {}
	var r: Dictionary = await llamar("nota_enviar", {"p_tipo": tipo, "p_datos": d})
	var res := {"estado": str(r.get("estado", "sin_conexion"))}
	if res["estado"] == "ok" and typeof(r.get("id")) in [TYPE_INT, TYPE_FLOAT]:
		res["id"] = int(r["id"])
	return res

## Tus notas: {"estado", "notas": [...]} (las 40 últimas, la más nueva primero, sin foto). Cada nota sale limpia:
## {"id", "tipo", "mapa", "x", "y", "contexto", "texto", "n_cambios", "tiene_foto", "decidido_en", "estado", "respuesta", "atendida_en"}.
static func notas() -> Dictionary:
	var r: Dictionary = await llamar("notas")
	var res := {"estado": str(r.get("estado", "sin_conexion")), "notas": []}
	if res["estado"] != "ok":
		return res
	var ns = r.get("notas", [])
	if typeof(ns) != TYPE_ARRAY:
		return res
	for n in ns:
		if typeof(n) != TYPE_DICTIONARY or not (typeof(n.get("id")) in [TYPE_INT, TYPE_FLOAT]):
			continue
		var estado := str(n.get("estado", "enviada"))
		res["notas"].append({
			"id": int(n["id"]),
			"tipo": str(n.get("tipo", "")),
			"mapa": str(n.get("mapa", "")) if n.get("mapa") != null else "",
			"x": int(n["x"]) if typeof(n.get("x")) in [TYPE_INT, TYPE_FLOAT] else null,
			"y": int(n["y"]) if typeof(n.get("y")) in [TYPE_INT, TYPE_FLOAT] else null,
			"contexto": n["contexto"] if typeof(n.get("contexto")) == TYPE_DICTIONARY else {},
			"texto": _linea(n.get("texto", "")).substr(0, TEXTO_NOTA_MAX),
			"n_cambios": int(n["n_cambios"]) if typeof(n.get("n_cambios")) in [TYPE_INT, TYPE_FLOAT] else 0,
			"tiene_foto": typeof(n.get("tiene_foto")) == TYPE_BOOL and n["tiene_foto"] == true,
			"decidido_en": str(n.get("decidido_en", "")) if n.get("decidido_en") != null else "",
			"estado": estado if CHAPAS_NOTA.has(estado) else "enviada",
			"respuesta": _linea(n.get("respuesta", "")).substr(0, TEXTO_NOTA_MAX),
			"atendida_en": str(n.get("atendida_en", "")) if n.get("atendida_en") != null else "",
		})
	return res

## Las instancias de los jugadores (las 60 últimas): {"estado", "nuevas": int, "instancias": [...]}.
## Cada una sale limpia: {"id", "asunto", "texto", "firma", "mapa", "sello_version", "creada", "leida", "al_mac"}.
static func instancias() -> Dictionary:
	var r: Dictionary = await llamar("instancias")
	var res := {"estado": str(r.get("estado", "sin_conexion")), "nuevas": 0, "instancias": []}
	if res["estado"] != "ok":
		return res
	var lista_i = r.get("instancias", [])
	if typeof(lista_i) != TYPE_ARRAY:
		return res
	for n in lista_i:
		if typeof(n) != TYPE_DICTIONARY or not (typeof(n.get("id")) in [TYPE_INT, TYPE_FLOAT]):
			continue
		var asunto := str(n.get("asunto", ""))
		var leida: bool = typeof(n.get("leida")) == TYPE_BOOL and n["leida"] == true
		res["instancias"].append({
			"id": int(n["id"]),
			"asunto": asunto if CHAPAS_ASUNTO.has(asunto) else "pido_algo",
			"texto": _linea(n.get("texto", "")).substr(0, NOTA_MAX),
			"firma": _linea(n.get("firma", "")).substr(0, 24),
			"mapa": _linea(n.get("mapa", "")).substr(0, 60),
			"sello_version": _linea(n.get("sello_version", "")).substr(0, 40),
			"creada": str(n.get("creada", "")) if n.get("creada") != null else "",
			"leida": leida,
			"al_mac": typeof(n.get("al_mac_nota")) in [TYPE_INT, TYPE_FLOAT],
			# «Sugerir aquí» (acceso adelantado): el sitio exacto y por qué canal llegó. En las instancias del Ayuntamiento, vacíos.
			"sitio": _linea(n.get("sitio", "") if n.get("sitio") != null else "").substr(0, 60),
			"x": int(n["x"]) if typeof(n.get("x")) in [TYPE_INT, TYPE_FLOAT] else -1,
			"y": int(n["y"]) if typeof(n.get("y")) in [TYPE_INT, TYPE_FLOAT] else -1,
			"canal": _linea(n.get("canal", "") if n.get("canal") != null else "").substr(0, 20),
		})
		if not leida:
			res["nuevas"] += 1
	if typeof(r.get("nuevas")) in [TYPE_INT, TYPE_FLOAT]:
		res["nuevas"] = int(r["nuevas"])
	return res

## Marca una instancia: accion «leido» o «al_mac» (esta la convierte en una nota del creador para el Mac).
static func instancia_marcar(id: int, accion: String) -> String:
	if not (accion in ["leido", "al_mac"]):
		return "accion"
	var r: Dictionary = await llamar("instancia_marcar", {"p_id": id, "p_accion": accion})
	return str(r.get("estado", "sin_conexion"))

## La foto de una nota: {"estado", "foto": base64}. Una nota sin foto contesta «sin_foto».
static func nota_foto(id: int) -> Dictionary:
	var r: Dictionary = await llamar("nota_foto", {"p_id": id})
	var estado := str(r.get("estado", "sin_conexion"))
	if estado != "ok":
		return {"estado": estado}
	if typeof(r.get("foto")) != TYPE_STRING or str(r["foto"]) == "":
		return {"estado": "sin_foto"}
	return {"estado": "ok", "foto": str(r["foto"])}

## La foto en base64 (JPEG o PNG) como imagen, o null si no se puede leer.
static func imagen_de_foto(b64: String) -> Image:
	var bytes := Marshalls.base64_to_raw(b64)
	if bytes.size() < 4:
		return null
	var img := Image.new()
	var err := img.load_jpg_from_buffer(bytes) if bytes[0] == 0xFF and bytes[1] == 0xD8 else img.load_png_from_buffer(bytes)
	return img if err == OK and not img.is_empty() else null

## El texto de una nota tal como se manda: en una línea, sin espacios en las puntas, 1000 letras como mucho.
static func limpiar_texto_nota(s: String) -> String:
	return _linea(s).substr(0, TEXTO_NOTA_MAX).strip_edges()

## La nota tal como se manda: en una línea, sin espacios en las puntas y con 500 letras como mucho.
static func limpiar_nota(s: String) -> String:
	return _linea(s).substr(0, NOTA_MAX).strip_edges()

static func _linea(v: Variant) -> String:
	return str(v if v != null else "").replace("\r", " ").replace("\n", " ").replace("\t", " ").strip_edges()

## El mensaje para la persona de un estado que no es «ok».
static func mensaje(estado: String) -> String:
	return str(MENSAJES.get(estado, "El servidor ha contestado algo que este panel no conoce («%s»). No se ha apuntado nada." % estado))

# =====================================================================================================
# 3. LAS CUENTAS
# =====================================================================================================

## Cuántos cambios hay en cada estado: {"total", "vale", "por_mirar", "a_corregir"}.
static func cuenta(cambios: Array) -> Dictionary:
	var r := {"total": cambios.size(), "vale": 0, "por_mirar": 0, "a_corregir": 0}
	for c in cambios:
		r[str(c.get("estado", "por_mirar"))] = int(r.get(str(c.get("estado", "por_mirar")), 0)) + 1
	return r

## El botón grande se enciende solo cuando hay cambios, todos están en «Vale» y no hay ya un paso pedido.
static func se_puede_pasar(cambios: Array, pedido: bool) -> bool:
	var n := cuenta(cambios)
	return int(n["total"]) > 0 and int(n["vale"]) == int(n["total"]) and not pedido

## Fecha del servidor («2026-12-13T22:16:00+00:00», hora universal) como «13-12 23:16» en la hora del aparato.
static func fecha(iso: String) -> String:
	if iso.length() < 19:
		return ""
	var t := Time.get_unix_time_from_datetime_string(iso.substr(0, 19))
	var resto := iso.substr(19)
	var k := maxi(resto.rfind("+"), resto.rfind("-"))
	if k >= 0:  # trae su desfase («+01:00»): se quita para dejarla en hora universal
		var hm := resto.substr(k + 1).split(":")
		var minutos := int(hm[0]) * 60 + (int(hm[1]) if hm.size() > 1 else 0)
		t -= (1 if resto[k] == "+" else -1) * minutos * 60
	var bias: int = desfase_min if desfase_min != NADA else int(Time.get_time_zone_from_system().get("bias", 0))
	var d := Time.get_datetime_dict_from_unix_time(t + bias * 60)
	return "%02d-%02d %02d:%02d" % [d["day"], d["month"], d["hour"], d["minute"]]

# =====================================================================================================
# 4. LA PANTALLA
# =====================================================================================================

var P                          ## quien lleva las pantallas
var cambios: Array = []
var paso_pendiente := false
var ultimo_paso := ""
var fase := "cargando"         ## cargando | lista | nota | confirmar | aviso | error
var ocupado := false           ## esperando al servidor: no se atiende nada
var sel := 0                   ## tarjeta señalada con el teclado; cambios.size() = el botón grande
var sel_boton := 0             ## 0 = «Vale», 1 = «A corregir»
var sel_modal := 0             ## botón señalado en un cuadro (0 = el primero)
var desplazo := 0.0            ## cuánto se ha corrido la lista
var nota_de := -1              ## tarjeta para la que se está escribiendo la nota
var nota := ""
var nota_error := ""
var aviso_titulo := ""
var aviso_texto := ""
var error_estado := ""
var zona_forzada := Rect2()    ## para las pruebas: reparte como si la pantalla midiera esto
var pie_fuera_forzado := false ## y, con ella, como si el botón grande fuera en la franja de debajo
var texto_version := ""
var pestana := "cambios"       ## cambios | notas | jugadores
var jug_lista: Array = []      ## «Jugadores»: las que se enseñan (las de instancias(), pasadas por el filtro)
var jug_todas: Array = []      ## todas las que ha dado instancias()
var jug_filtro := "todas"      ## "todas", "adelantado" o el nombre de un pueblo
var jug_estado := ""           ## "" sin pedir todavía | cargando | ok
var jug_nuevas := -1           ## instancias sin leer; -1 = no se sabe
var notas_lista: Array = []    ## «Tus notas», tal como las da notas()
var notas_estado := ""         ## "" sin pedir todavía | cargando | ok
var fotos := {}                ## id de nota -> ImageTexture de su foto (se pide al tocar «Ver foto», una a una)
var fotos_abiertas := {}       ## id de nota -> true si su foto se está enseñando

var _lienzo: Control          ## donde se pintan las tarjetas (recorta lo que se sale de la lista)
var _velo: Control             ## cuadros que van por encima de todo
var _pie: Control              ## el botón grande cuando va en la franja de debajo del juego (móvil en vertical)
var _editor: TextEdit          ## campo de la nota (ordenador)
var _toque := {"activo": false}
var _sello_todos := ""

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lienzo = Control.new()
	_lienzo.clip_contents = true
	_lienzo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lienzo.draw.connect(_pintar_tarjetas)
	add_child(_lienzo)
	_velo = Control.new()
	_velo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_velo.draw.connect(_pintar_cuadros)
	add_child(_velo)
	if P != null and P.get("tactil") != null and P.get("panel") != null:
		# Móvil: el botón grande ocupa la franja de debajo del juego, encima del panel de botones.
		_pie = Control.new()
		_pie.mouse_filter = Control.MOUSE_FILTER_STOP
		_pie.visible = false
		_pie.draw.connect(_pintar_pie_fuera)
		_pie.gui_input.connect(_toque_pie)
		P.tactil.add_child(_pie)
	_sello_todos = sello_de_todos()
	var mio := sello_propio()
	texto_version = "%s: %s  ·  %s: %s" % [TEXTOS["mi_version"] if es_beta() else TEXTOS["mi_version_no_beta"], mio if mio != "" else TEXTOS["sin_dato"],
		TEXTOS["la_de_todos"], _sello_todos if _sello_todos != "" else TEXTOS["sin_dato"]]
	cargar.call_deferred()

func _exit_tree() -> void:
	if _pie != null and is_instance_valid(_pie):
		_pie.queue_free()
	_pie = null

func _process(_d: float) -> void:
	if _pie != null and is_instance_valid(_pie):
		var fuera := _pie_fuera()
		_pie.visible = fuera and _soy_la_de_arriba() and pestana == "cambios"
		if fuera and (_pie.position != P.panel.position or _pie.size != P.panel.size):
			_pie.position = P.panel.position
			_pie.size = P.panel.size
			_repintar()

func _soy_la_de_arriba() -> bool:
	return P != null and not P.pila.is_empty() and P.pila.back() == self and not is_queued_for_deletion()

func _pie_fuera() -> bool:
	if zona_forzada.size != Vector2.ZERO:
		return pie_fuera_forzado
	return _pie != null and is_instance_valid(_pie) and P.panel.visible

func _repintar() -> void:
	queue_redraw()
	if _lienzo != null:
		_lienzo.queue_redraw()
	if _velo != null:
		_velo.queue_redraw()
	if _pie != null and is_instance_valid(_pie):
		_pie.queue_redraw()

# ---------------------------------------------------------------- lo que hace

## Pide la lista al servidor y la enseña (o enseña por qué no se puede).
func cargar() -> void:
	fase = "cargando"
	ocupado = true
	_repintar()
	var r: Dictionary = await lista()
	ocupado = false
	if str(r["estado"]) != "ok":
		fase = "error"
		error_estado = str(r["estado"])
		sel_modal = 0
	else:
		_poner_lista(r)
		fase = "lista"
		await _contar_jugadores()
	_repintar()
	asentado.emit()

## Al abrir el panel se piden también las instancias, para que la pestaña diga cuántas hay nuevas. Si falla, calla.
func _contar_jugadores() -> void:
	ocupado = true
	var r: Dictionary = await instancias()
	ocupado = false
	if str(r["estado"]) == "ok":
		_poner_jugadores(r["instancias"])
		jug_nuevas = int(r["nuevas"])
		jug_estado = "ok"

func _poner_lista(r: Dictionary) -> void:
	cambios = r["cambios"]
	paso_pendiente = bool(r["paso_pendiente"])
	ultimo_paso = str(r["ultimo_paso"])
	sel = clampi(sel, 0, cambios.size())
	_acotar()

## Vuelve a pedir la lista sin cambiar de fase (tras un error que dice que la lista ha cambiado).
func _poner_al_dia() -> void:
	var r: Dictionary = await lista()
	if str(r["estado"]) == "ok":
		_poner_lista(r)

func encendido() -> bool:
	return fase != "cargando" and fase != "error" and se_puede_pasar(cambios, paso_pendiente)

## Todo lo que se puede tocar pasa por aquí: el dedo, el ratón, el teclado y las pruebas.
func _accion(id: String) -> void:
	if ocupado:
		return
	var p := id.split(":")
	var i := int(p[1]) if p.size() > 1 else -1
	match p[0]:
		"volver":
			if fase == "error" and pestana != "cambios":
				_poner_pestana("cambios")  # «Volver» de un error de «Tus notas» o «Jugadores»: a la pestaña de cambios, que sí se vio
				fase = "lista"
			else:
				cerrado.emit(0)
		"pestana":
			if p.size() > 1:
				await _ir_a_pestana(p[1])
		"foto":
			await _ver_foto(i)
		"leido":
			sel_boton = 0
			await _marcar_instancia(i, "leido")
		"almac":
			sel_boton = 1
			await _marcar_instancia(i, "al_mac")
		"ir":
			sel = i
			_ir_alli(i)
		"filtro":
			_pasar_filtro()
		"vale":
			sel = i
			sel_boton = 0
			await _decidir(i, "vale", "")
		"corregir":
			sel = i
			sel_boton = 1
			_abrir_nota(i)
		"escribir":
			await _escribir()
		"mandar":
			await _decidir(nota_de, "a_corregir", _nota_escrita())
		"cancelar", "no", "cerrar_aviso":
			_cerrar_cuadro()
		"pasar":
			if encendido():
				fase = "confirmar"
				sel_modal = 0
		"si":
			await _pasar()
		"reintentar":
			if pestana == "notas":
				await cargar_notas()
			elif pestana == "jugadores":
				await cargar_jugadores()
			else:
				await cargar()
	_repintar()

# ---------------------------------------------------------------- «Tus notas»

func _poner_pestana(cual: String) -> void:
	if cual == pestana:
		return
	pestana = cual
	sel = 0
	sel_boton = 0
	desplazo = 0.0

## Pasa a esa pestaña; la primera vez que se abre «Tus notas», las pide al servidor.
func _ir_a_pestana(cual: String) -> void:
	if not (cual in PESTANAS) or fase != "lista":
		return
	_poner_pestana(cual)
	if cual == "notas" and notas_estado != "ok":
		await cargar_notas()
	if cual == "jugadores" and jug_estado != "ok":
		await cargar_jugadores()

## Pide las instancias de los jugadores y las enseña, o enseña por qué no se puede.
func cargar_jugadores() -> void:
	pestana = "jugadores"
	jug_estado = "cargando"
	fase = "lista"
	ocupado = true
	_repintar()
	var r: Dictionary = await instancias()
	ocupado = false
	if str(r["estado"]) != "ok":
		jug_estado = ""
		fase = "error"
		error_estado = str(r["estado"])
		sel_modal = 0
	else:
		_poner_jugadores(r["instancias"])
		jug_nuevas = int(r["nuevas"])
		jug_estado = "ok"
		sel = clampi(sel, 0, maxi(0, jug_lista.size() - 1))
		_acotar()
	_repintar()
	asentado.emit()

## Guarda las instancias que ha dado el servidor y deja en jug_lista las que pasan el filtro.
func _poner_jugadores(todas: Array) -> void:
	jug_todas = todas
	if not (jug_filtro in filtros_jugadores()):
		jug_filtro = "todas"
	jug_lista = jug_todas.filter(func(n): return _pasa_filtro(n))

## El pueblo de una instancia: el sitio de la región donde está su mapa.
static func pueblo_de(n: Dictionary) -> String:
	return nombre_sitio(str(n.get("mapa", "")))

func _pasa_filtro(n: Dictionary) -> bool:
	match jug_filtro:
		"todas": return true
		"adelantado": return str(n.get("canal", "")) == "adelantado"
	return pueblo_de(n) == jug_filtro

## Los filtros que hay ahora: Todas, Acceso adelantado y un pueblo por cada sitio del que haya llegado algo.
func filtros_jugadores() -> Array:
	var f: Array = ["todas", "adelantado"]
	for n in jug_todas:
		var pu := pueblo_de(n)
		if pu != "" and not f.has(pu):
			f.append(pu)
	return f

func nombre_filtro() -> String:
	return str(TEXTOS["filtro_todas"]) if jug_filtro == "todas" else (str(TEXTOS["filtro_adelantado"]) if jug_filtro == "adelantado" else jug_filtro)

## Pasa al filtro siguiente (toque en la línea «Filtro: …»).
func _pasar_filtro() -> void:
	var f := filtros_jugadores()
	jug_filtro = str(f[(f.find(jug_filtro) + 1) % f.size()])
	jug_lista = jug_todas.filter(func(n): return _pasa_filtro(n))
	sel = 0
	sel_boton = 0
	desplazo = 0.0
	_acotar()
	_repintar()

## «Ir allí»: lleva la partida (de creador) al mapa y la casilla desde donde se escribió, y cierra el panel.
func _ir_alli(i: int) -> void:
	if pestana != "jugadores" or i < 0 or i >= jug_lista.size():
		return
	var n: Dictionary = jug_lista[i]
	var mapa := str(n["mapa"])
	if mapa == "" or not Datos.mapa(mapa).has("filas") or P == null or P.mundo == null:
		_avisar(TEXTOS["aviso_titulo"], TEXTOS["ir_no_esta"])
		_repintar()
		return
	var M = P.mundo
	var m: Dictionary = Datos.mapa(mapa)
	var x := int(n["x"])
	var y := int(n["y"])
	if x < 0 or y < 0 or y >= (m["filas"] as Array).size() or x >= str(m["filas"][0]).length():
		x = int(M.jx) if str(M.mapa_id) == mapa else 1   # instancia del Ayuntamiento: no trae casilla
		y = int(M.jy) if str(M.mapa_id) == mapa else 1
	M.cargar_mapa(mapa, x, y, "abajo")
	M.desatascar()
	ido_a = {"mapa": mapa, "x": x, "y": y}
	cerrado.emit(0)

var ido_a := {}   ## a dónde ha llevado el último «Ir allí» (para las pruebas)

## «Leído» o «Mandar al Mac» de la instancia i.
func _marcar_instancia(i: int, accion: String) -> void:
	if pestana != "jugadores" or i < 0 or i >= jug_lista.size():
		return
	sel = i
	var n: Dictionary = jug_lista[i]
	if bool(n["leida"]) or (accion == "al_mac" and bool(n["al_mac"])):
		return
	ocupado = true
	_repintar()
	var estado: String = await instancia_marcar(int(n["id"]), accion)
	ocupado = false
	if estado == "ok":
		n["leida"] = true
		if accion == "al_mac":
			n["al_mac"] = true
		jug_nuevas = maxi(0, jug_nuevas - 1)
	else:
		if estado in ["ya_mandada", "no_existe"]:
			var r: Dictionary = await instancias()
			if str(r["estado"]) == "ok":
				_poner_jugadores(r["instancias"])
				jug_nuevas = int(r["nuevas"])
		_avisar(TEXTOS["aviso_titulo"], mensaje("inst_no_existe" if estado == "no_existe" else estado))
	_acotar()
	_repintar()
	asentado.emit()

## Pide «Tus notas» al servidor (sin fotos) y las enseña, o enseña por qué no se puede.
func cargar_notas() -> void:
	pestana = "notas"
	notas_estado = "cargando"
	fase = "lista"
	ocupado = true
	_repintar()
	var r: Dictionary = await notas()
	ocupado = false
	if str(r["estado"]) != "ok":
		notas_estado = ""
		fase = "error"
		error_estado = str(r["estado"])
		sel_modal = 0
	else:
		notas_lista = r["notas"]
		notas_estado = "ok"
		sel = clampi(sel, 0, maxi(0, notas_lista.size() - 1))
		_acotar()
	_repintar()
	asentado.emit()

## «Ver foto» de la nota i: la pide al servidor la primera vez (solo esa) y la enseña en su tarjeta; otra vez, la oculta.
func _ver_foto(i: int) -> void:
	if pestana != "notas" or i < 0 or i >= notas_lista.size() or not bool(notas_lista[i]["tiene_foto"]):
		return
	sel = i
	var id: int = notas_lista[i]["id"]
	if fotos_abiertas.has(id):
		fotos_abiertas.erase(id)
	elif fotos.has(id):
		fotos_abiertas[id] = true
	else:
		ocupado = true
		_repintar()
		var r: Dictionary = await nota_foto(id)
		ocupado = false
		var img: Image = imagen_de_foto(str(r["foto"])) if str(r["estado"]) == "ok" else null
		if str(r["estado"]) != "ok":
			_avisar(TEXTOS["aviso_titulo"], mensaje(str(r["estado"])))
		elif img == null:
			_avisar(TEXTOS["aviso_titulo"], mensaje("foto_rota"))
		else:
			fotos[id] = ImageTexture.create_from_image(img)
			fotos_abiertas[id] = true
	_acotar()
	_repintar()
	asentado.emit()

func _decidir(i: int, veredicto: String, texto: String) -> void:
	if i < 0 or i >= cambios.size():
		return
	ocupado = true
	_repintar()
	var estado: String = await decidir(str(cambios[i]["id"]), veredicto, texto)
	ocupado = false
	if estado == "ok":
		cambios[i]["estado"] = veredicto
		cambios[i]["nota"] = limpiar_nota(texto) if veredicto == "a_corregir" else ""
		_cerrar_cuadro()
	elif estado == "falta_nota" and fase == "nota":
		nota_error = mensaje(estado)  # el cuadro sigue abierto, con lo escrito
	else:
		if estado in ["no_existe", "faltan_vales", "ya_pedido", "nada"]:
			await _poner_al_dia()
		_avisar(TEXTOS["aviso_titulo"], mensaje(estado))
	_repintar()
	asentado.emit()

func _pasar() -> void:
	ocupado = true
	_repintar()
	var estado: String = await pasar_a_todos()
	ocupado = false
	if estado == "ok":
		paso_pendiente = true
		_avisar(TEXTOS["pedido"], "")
	else:
		if estado in ["ya_pedido", "faltan_vales", "nada", "no_existe"]:
			await _poner_al_dia()
		if estado == "ya_pedido":
			paso_pendiente = true
		_avisar(TEXTOS["aviso_titulo"], mensaje(estado))
	_repintar()
	asentado.emit()

func _avisar(titulo: String, texto: String) -> void:
	_quitar_editor()
	fase = "aviso"
	aviso_titulo = titulo
	aviso_texto = texto

func _cerrar_cuadro() -> void:
	_quitar_editor()
	fase = "lista"
	nota_de = -1
	nota_error = ""

# ---------------------------------------------------------------- la nota

func _abrir_nota(i: int) -> void:
	if i < 0 or i >= cambios.size():
		return
	nota_de = i
	nota = str(cambios[i].get("nota", ""))
	nota_error = ""
	sel_modal = 0
	fase = "nota"
	if not _con_cuadro_del_navegador():
		_poner_editor()

## En el móvil con navegador se escribe con el mismo cuadro que usa el juego para pedir un nombre
## (Principal.pedir_texto, que abre el del navegador). En todo lo demás, con un campo de texto aquí mismo.
func _con_cuadro_del_navegador() -> bool:
	return OS.has_feature("web") and P != null and P.get("tactil") != null

func _escribir() -> void:
	if fase != "nota" or not _con_cuadro_del_navegador():
		return
	var t: String = await P.pedir_texto(TEXTOS["nota_pregunta"], nota, NOTA_MAX)
	if t != "":
		poner_nota(t)

## Deja escrita esa nota en el cuadro (lo usan el cuadro del navegador y las pruebas).
func poner_nota(t: String) -> void:
	nota = t.replace("\n", " ").substr(0, NOTA_MAX)
	nota_error = ""
	if _editor != null:
		_editor.text = nota
	_repintar()

func _nota_escrita() -> String:
	return _editor.text if _editor != null else nota

func _poner_editor() -> void:
	_quitar_editor()
	_editor = TextEdit.new()
	_editor.text = nota
	_editor.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	_editor.context_menu_enabled = false
	var caja := StyleBoxFlat.new()
	var k_ed: float = plan()["k"]
	caja.bg_color = TEMA["blanco"]
	caja.border_color = TEMA["tinta"]
	caja.set_border_width_all(int(_m("borde", k_ed)))
	caja.set_corner_radius_all(int(_m("radio_campo", k_ed)))
	caja.set_content_margin_all(roundf(10 * k_ed))
	for estado in ["normal", "focus", "read_only"]:
		_editor.add_theme_stylebox_override(estado, caja)
	for c in ["font_color", "caret_color", "font_selected_color"]:
		_editor.add_theme_color_override(c, TEMA["tinta"])
	_editor.add_theme_color_override("selection_color", TEMA["halo"])
	_editor.text_changed.connect(_al_escribir)
	_editor.gui_input.connect(_tecla_editor)
	_velo.add_child(_editor)
	_colocar_editor()
	_editor.grab_focus.call_deferred()

func _quitar_editor() -> void:
	if _editor != null:
		nota = _editor.text
		_editor.queue_free()
		_editor = null

func _colocar_editor() -> void:
	if _editor == null:
		return
	var pl := plan()
	var c: Dictionary = _cuadro_nota(pl)
	_editor.position = (c["campo"] as Rect2).position
	_editor.size = (c["campo"] as Rect2).size
	_editor.add_theme_font_size_override("font_size", _l("campo", float(pl["k"])))

func _al_escribir() -> void:
	# Ni saltos de línea ni más de 500 letras.
	var t := _editor.text
	var limpio := t.replace("\n", " ").substr(0, NOTA_MAX)
	if limpio != t:
		var col := mini(_editor.get_caret_column(), limpio.length())
		_editor.text = limpio
		_editor.set_caret_line(0)
		_editor.set_caret_column(col)
	nota_error = ""
	_velo.queue_redraw()

func _tecla_editor(ev: InputEvent) -> void:
	if ev is InputEventKey and ev.pressed and not ev.echo:
		if ev.keycode == KEY_ENTER or ev.keycode == KEY_KP_ENTER:
			_editor.accept_event()
			_accion("mandar")
		elif ev.keycode == KEY_ESCAPE:
			_editor.accept_event()
			_accion("cancelar")

# ---------------------------------------------------------------- teclado

func entrada(a: String) -> void:
	if ocupado:
		return
	match fase:
		"lista" when pestana == "notas":
			match a:
				"arriba": _mover(-1)
				"abajo": _mover(1)
				"aceptar": _accion("foto:%d" % sel)
				"izquierda": _accion("pestana:cambios")
				"menu": _accion("pestana:jugadores")
				"cancelar": _accion("volver")
		"lista" when pestana == "jugadores":
			match a:
				"arriba": _mover(-1)
				"abajo": _mover(1)
				"izquierda": sel_boton = maxi(0, sel_boton - 1)
				"derecha": sel_boton = mini(sel_boton + 1, maxi(0, _botones_jugador(sel).size() - 1))
				"aceptar":
					var bj := _botones_jugador(sel)
					if not bj.is_empty():
						_accion(str(bj[clampi(sel_boton, 0, bj.size() - 1)]["id"]))
				"menu": _accion("pestana:cambios")
				"cancelar": _accion("volver")
		"lista":
			match a:
				"menu": _accion("pestana:notas")
				"arriba": _mover(-1)
				"abajo": _mover(1)
				"izquierda": sel_boton = 0
				"derecha": sel_boton = 1
				"aceptar":
					if sel < cambios.size():
						_accion(("vale:%d" if sel_boton == 0 else "corregir:%d") % sel)
					else:
						_accion("pasar")
				"cancelar": _accion("volver")
		"nota":
			match a:
				"izquierda": sel_modal = 0
				"derecha": sel_modal = 1
				"aceptar": _accion("mandar" if sel_modal == 0 else "cancelar")
				"cancelar": _accion("cancelar")
		"confirmar":
			match a:
				"izquierda": sel_modal = 0
				"derecha": sel_modal = 1
				"aceptar": _accion("si" if sel_modal == 0 else "no")
				"cancelar": _accion("no")
		"aviso":
			if a == "aceptar" or a == "cancelar":
				_accion("cerrar_aviso")
		"error":
			match a:
				"izquierda": sel_modal = 0
				"derecha": sel_modal = 1
				"aceptar": _accion("reintentar" if sel_modal == 0 else "volver")
				"cancelar", "menu": _accion("volver")
	_repintar()

## Flecha arriba o abajo: pasa a la tarjeta de al lado; si la señalada no cabe entera, primero corre la lista.
func _mover(d: int) -> void:
	var pl := plan()
	var alto: float = (pl["vista"] as Rect2).size.y
	var tar: Array = pl["tarjetas"]
	var n := tar.size()
	if sel < n:
		var r: Rect2 = tar[sel]["r"]
		if d > 0 and r.end.y - desplazo > alto + 1.0:
			desplazo += minf(alto * 0.5, r.end.y - desplazo - alto)
			return
		if d < 0 and r.position.y - desplazo < -1.0:
			desplazo -= minf(alto * 0.5, desplazo - r.position.y)
			return
	var nuevo := clampi(sel + d, 0, n if pestana == "cambios" else maxi(0, n - 1))  # en «Tus notas» no hay botón grande
	if nuevo == sel:
		return
	sel = nuevo
	if sel < n:
		var r2: Rect2 = tar[sel]["r"]
		if r2.size.y <= alto:
			desplazo = clampf(desplazo, r2.end.y - alto, r2.position.y)
		else:
			desplazo = r2.position.y if d > 0 else r2.end.y - alto
	if sel == 0:
		desplazo = 0.0  # la primera: desde arriba del todo
	elif sel >= n - 1 and (sel == n or (tar[sel]["r"] as Rect2).size.y <= alto):
		desplazo = INF  # la última y el botón grande: hasta abajo del todo
	_acotar()

func _acotar() -> void:
	var pl := plan()
	desplazo = clampf(desplazo, 0.0, maxf(0.0, float(pl["alto_contenido"]) - (pl["vista"] as Rect2).size.y))

# ---------------------------------------------------------------- dedo y ratón

func _input(ev: InputEvent) -> void:
	if not _soy_la_de_arriba():
		return
	if ev is InputEventMouseButton:
		var pos: Vector2 = make_input_local(ev).position
		if ev.button_index == MOUSE_BUTTON_WHEEL_UP or ev.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			if ev.pressed and fase == "lista":
				desplazo += (60.0 if ev.button_index == MOUSE_BUTTON_WHEEL_DOWN else -60.0) * float(plan()["k"])
				_acotar()
				_repintar()
				get_viewport().set_input_as_handled()
			return
		if ev.button_index != MOUSE_BUTTON_LEFT:
			return
		if ev.pressed:
			_toque = {"activo": true, "pos": pos, "zona": zona_en(pos), "arrastra": false, "desplazo": desplazo,
				"en_lista": fase == "lista" and (plan()["vista"] as Rect2).has_point(pos)}
			if _toque["zona"] != "":
				get_viewport().set_input_as_handled()
		elif _toque["activo"]:
			_toque["activo"] = false
			var z := str(_toque["zona"])
			if not _toque["arrastra"] and z != "" and zona_en(pos) == z:
				get_viewport().set_input_as_handled()
				_accion(z)
	elif ev is InputEventMouseMotion and _toque["activo"] and _toque["en_lista"] and fase == "lista":
		# Arrastrar el dedo por la lista la corre; si se ha arrastrado, al soltar no se pulsa nada.
		var dy: float = make_input_local(ev).position.y - (_toque["pos"] as Vector2).y
		if absf(dy) > 14.0:
			_toque["arrastra"] = true
		if _toque["arrastra"]:
			desplazo = float(_toque["desplazo"]) - dy
			_acotar()
			_repintar()

func _toque_pie(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT and not ev.pressed and fase == "lista":
		if Rect2(Vector2.ZERO, _pie.size).has_point(ev.position):
			_accion("pasar")
	if ev is InputEventMouseButton:
		_pie.accept_event()

## Qué se puede tocar ahora: [{"id", "r": Rect2 en la pantalla}]. «fuera»: está en la franja de debajo del juego.
func zonas() -> Array:
	var pl := plan()
	var res: Array = []
	match fase:
		"lista":
			res.append({"id": "volver", "r": pl["volver"]})
			res.append({"id": "pestana:cambios", "r": pl["pest_cambios"]})
			res.append({"id": "pestana:notas", "r": pl["pest_notas"]})
			res.append({"id": "pestana:jugadores", "r": pl["pest_jugadores"]})
			if (pl["filtro"] as Rect2).size.y > 0:
				res.append({"id": "filtro", "r": pl["filtro"]})
			var vista: Rect2 = pl["vista"]
			var tar: Array = pl["tarjetas"]
			for i in tar.size():
				var botones: Array = []
				if pestana != "cambios":
					for b in tar[i]["botones"]:
						botones.append([str(b["id"]), b["r"]])
				else:
					for b in ["vale", "corregir"]:
						botones.append(["%s:%d" % [b, i], tar[i][b]])
				for b in botones:
					var r: Rect2 = b[1]
					var en_pantalla := Rect2(vista.position + r.position - Vector2(0, desplazo), r.size)
					var visible_ := en_pantalla.intersection(vista)
					if visible_.size.y >= r.size.y * 0.5:
						res.append({"id": b[0], "r": visible_})
			if pestana != "cambios":
				pass  # «Tus notas» y «Jugadores» no llevan botón grande
			elif _pie_fuera():
				res.append({"id": "pasar", "r": Rect2(), "fuera": true})
			else:
				res.append({"id": "pasar", "r": pl["pie"]})
		"nota":
			var c := _cuadro_nota(pl)
			res.append({"id": "mandar", "r": c["mandar"]})
			res.append({"id": "cancelar", "r": c["cancelar"]})
			if _editor == null:
				res.append({"id": "escribir", "r": c["campo"]})
		"confirmar":
			var c2 := _cuadro_confirmar(pl)
			res.append({"id": "si", "r": c2["si"]})
			res.append({"id": "no", "r": c2["no"]})
		"aviso":
			res.append({"id": "cerrar_aviso", "r": _cuadro_aviso(pl)["boton"]})
		"error":
			var c3 := _cuadro_error(pl)
			res.append({"id": "reintentar", "r": c3["reintentar"]})
			res.append({"id": "volver", "r": c3["volver"]})
	return res

func zona_en(p: Vector2) -> String:
	for z in zonas():
		if (z["r"] as Rect2).has_point(p):
			return str(z["id"])
	return ""

## Para las pruebas: pulsa esa zona como lo haría un dedo. false si ahora no está a la vista.
func pulsar_zona(id: String) -> bool:
	if ocupado:
		return false
	for z in zonas():
		if str(z["id"]) == id:
			_accion(id)
			return true
	return false

# ---------------------------------------------------------------- reparto de la pantalla

## El trozo de pantalla que se ve, en las unidades de esta pantalla: 960 x 720 en ordenador; en el móvil
## en vertical, lo mismo de ancho y bastante más de alto.
func zona() -> Rect2:
	if zona_forzada.size != Vector2.ZERO:
		return zona_forzada
	var sobra := 0.0
	var capa := get_parent()
	if capa is Control and capa.get_parent() is Control:
		sobra = maxf(0.0, (capa.get_parent() as Control).size.y - 720.0)
	return Rect2(0, -floorf(sobra / 2.0), 960, 720 + sobra)

## Dónde va cada cosa. Las medidas son las de la maqueta (un móvil de 540 de ancho) por «k».
func plan() -> Dictionary:
	var z := zona()
	var alta := z.size.y >= 1000.0
	var k := 960.0 / 540.0 if alta else 1.2
	var mg := roundf(14 * k)
	var p := {"z": z, "alta": alta, "k": k}
	var ancho := 960.0 - 2 * mg
	var tam_t := _l("titulo", k)
	var tam_v := _l("boton", k)
	var w_volver := UI.ancho_texto(TEXTOS["volver"], _l("texto", k)) + 28 * k
	var alto_v := _alto(texto_version, ancho - 12 - 36 * k, tam_v)
	# Debajo del título y los sellos, las dos pestañas en pastilla: «Cambios» y «Tus notas».
	var y_pest := 6 + roundf(8 * k) + tam_t * 1.3 + alto_v + roundf(8 * k)
	var alto_pest := roundf(40 * k)
	var titulo := Rect2(mg, z.position.y + mg, ancho, y_pest + alto_pest + 6 + roundf(14 * k))
	p["titulo"] = titulo
	p["volver"] = Rect2(titulo.end.x - 6 - roundf(10 * k) - w_volver, titulo.position.y + 6 + roundf(8 * k), w_volver, roundf(40 * k))
	var x_pest := titulo.position.x + 6 + roundf(18 * k)
	var w_pest := floorf((titulo.size.x - 2 * (6 + roundf(18 * k))) / 3.0)
	p["pest_cambios"] = Rect2(x_pest, titulo.position.y + y_pest, w_pest, alto_pest)
	p["pest_notas"] = Rect2(x_pest + w_pest, titulo.position.y + y_pest, w_pest, alto_pest)
	p["pest_jugadores"] = Rect2(x_pest + 2 * w_pest, titulo.position.y + y_pest, w_pest, alto_pest)
	var fondo := z.end.y - mg
	p["pie"] = Rect2()
	if not _pie_fuera() and pestana == "cambios":
		var alto_pie := roundf((200 if alta else 108) * k)
		p["pie"] = Rect2(0, z.end.y - alto_pie, 960, alto_pie)
		fondo = z.end.y - alto_pie - roundf(8 * k)
	var arriba_lista := titulo.end.y + roundf(10 * k)
	p["filtro"] = Rect2()
	if pestana == "jugadores" and jug_estado == "ok" and not jug_todas.is_empty():
		p["filtro"] = Rect2(mg + roundf(6 * k), arriba_lista, ancho - roundf(12 * k), roundf(34 * k))
		arriba_lista += roundf(34 * k) + roundf(6 * k)
	var lista_r := Rect2(mg, arriba_lista, ancho, maxf(60.0, fondo - arriba_lista))
	p["lista"] = lista_r
	var dentro := 6 + roundf(3 * k)  # para que las tarjetas, al correr, no pisen el borde redondo de la caja
	var vista := Rect2(lista_r.position.x + 6 + roundf(12 * k), lista_r.position.y + dentro, lista_r.size.x - 12 - 2 * roundf(12 * k), lista_r.size.y - 2 * dentro)
	p["vista"] = vista
	var tar: Array = []
	var y := roundf(10 * k)
	if pestana != "cambios":
		var filas: Array = notas_lista if pestana == "notas" else jug_lista
		for i in filas.size():
			var m := _medir_nota(filas[i], i, vista.size.x, k) if pestana == "notas" else _medir_jugador(filas[i], i, vista.size.x, k)
			m["r"] = Rect2(0, y, vista.size.x, float(m["alto"]))
			for b in m["botones"]:
				b["r"] = Rect2((b["r"] as Rect2).position + Vector2(0, y), (b["r"] as Rect2).size)
			tar.append(m)
			y += float(m["alto"]) + roundf(12 * k)
	for c in (cambios if pestana == "cambios" else []):
		var m := _medir(c, vista.size.x, k)
		m["r"] = Rect2(0, y, vista.size.x, float(m["alto"]))
		for b in ["vale", "corregir"]:
			m[b] = Rect2((m[b] as Rect2).position + Vector2(0, y), (m[b] as Rect2).size)
		tar.append(m)
		y += float(m["alto"]) + roundf(12 * k)
	p["tarjetas"] = tar
	p["alto_contenido"] = y - roundf(2 * k) if not tar.is_empty() else 0.0
	return p

## Una tarjeta: qué piezas lleva y dónde (medidas desde su esquina).
func _medir(c: Dictionary, ancho: float, k: float) -> Dictionary:
	var b := _m("borde", k)
	var px := roundf(12 * k)
	var x := b + px
	var w := ancho - 2 * x
	var piezas: Array = []
	var estado := str(c["estado"])
	var t_chapa := _l("menudo", k)
	var chapa_w := UI.ancho_texto(str(CHAPAS[estado]), t_chapa) + 2 * roundf(12 * k)
	var chapa_h := roundf(t_chapa * 1.3 + 6 * k)
	var y := b + roundf(10 * k)
	var t_nom := _l("nombre", k)
	var alto_nom := _alto(str(c["titulo"]), w - chapa_w - roundf(10 * k), t_nom)
	piezas.append({"que": "nombre", "r": Rect2(x, y, w - chapa_w - roundf(10 * k), alto_nom), "texto": str(c["titulo"]), "tam": t_nom})
	piezas.append({"que": "chapa", "r": Rect2(x + w - chapa_w, y, chapa_w, chapa_h), "texto": str(CHAPAS[estado]), "tam": t_chapa, "color": TEMA["chapa_" + estado], "tinta": TEMA["tinta"] if estado == "por_mirar" else TEMA["texto_boton"]})
	y += maxf(alto_nom, chapa_h) + roundf(2 * k)
	var t_fecha := _l("menudo", k)
	var f := fecha(str(c["en_beta_desde"]))
	if f != "":
		piezas.append({"que": "texto", "r": Rect2(x, y, w, t_fecha * 1.3), "texto": TEXTOS["desde"] % f, "tam": t_fecha, "color": TEMA["gris"]})
		y += roundf(t_fecha * 1.3 + 6 * k)
	var t_que := _l("texto", k)
	if str(c["resumen"]) != "":
		var h := _alto(str(c["resumen"]), w, t_que)
		piezas.append({"que": "texto", "r": Rect2(x, y, w, h), "texto": str(c["resumen"]), "tam": t_que, "color": TEMA["tinta"]})
		y += h
	if int(c["vueltas"]) > 0 and estado == "por_mirar":
		var t_c := _l("menudo", k)
		var texto_c: String = TEXTOS["corregido"] % int(c["vueltas"])
		var h_c := _alto(texto_c, w - 16 * k, t_c) + roundf(10 * k)
		y += roundf(8 * k)
		piezas.append({"que": "franja", "r": Rect2(x, y, w, h_c), "texto": texto_c, "tam": t_c, "fondo": TEMA["franja_corregido"]})
		y += h_c
	if str(c["aviso"]) != "":
		var t_ojo := _l("menudo", k)
		var texto_a := str(c["aviso"])
		if not texto_a.to_lower().begins_with(str(TEXTOS["avisa"]).to_lower().strip_edges()):
			texto_a = TEXTOS["avisa"] + texto_a
		var h_a := _alto(texto_a, w, t_ojo)
		y += roundf(6 * k)
		piezas.append({"que": "texto", "r": Rect2(x, y, w, h_a), "texto": texto_a, "tam": t_ojo, "color": TEMA["aviso"]})
		y += h_a
	if estado == "a_corregir" and str(c["nota"]) != "":
		var t_n := _l("nota", k)
		var texto_n: String = TEXTOS["tu_nota"] + str(c["nota"])
		var h_n := _alto(texto_n, w - 16 * k, t_n) + roundf(10 * k)
		y += roundf(8 * k)
		piezas.append({"que": "franja", "r": Rect2(x, y, w, h_n), "texto": texto_n, "tam": t_n, "fondo": TEMA["franja_nota"]})
		y += h_n
	y += roundf(10 * k)
	var alto_b := roundf(46 * k)
	var hueco := roundf(10 * k)
	var ancho_b := (w - hueco) / 2.0
	var m := {"piezas": piezas, "vale": Rect2(x, y, ancho_b, alto_b), "corregir": Rect2(x + ancho_b + hueco, y, ancho_b, alto_b)}
	m["alto"] = y + alto_b + roundf(12 * k) + b
	return m

## Nombre de un mapa para la persona («badajoz» -> «Badajoz»).
static func nombre_mapa(id: String) -> String:
	if id == "":
		return ""
	var m: Dictionary = Datos.mapa(id)
	return str(m.get("nombre", id)) if not m.is_empty() else id

## El sitio de la región al que pertenece ese mapa («Badajoz» para el Ayuntamiento); si no lo hay, el nombre del mapa.
static func nombre_sitio(id: String) -> String:
	var sitios = Datos.region.get("sitios", {})
	if typeof(sitios) == TYPE_DICTIONARY:
		for s in sitios.values():
			if typeof(s) == TYPE_DICTIONARY and (s.get("mapas", []) as Array).has(id):
				return str(s.get("nombre", id))
	return nombre_mapa(id)

## La primera línea de la tarjeta de una nota: «Esto está mal · Badajoz», «Frase · Señora de la plaza», «Mapa · Badajoz, 4 cambios».
static func titulo_nota(n: Dictionary) -> String:
	var sitio := nombre_mapa(str(n.get("mapa", "")))
	var ctx: Dictionary = n.get("contexto", {}) if typeof(n.get("contexto")) == TYPE_DICTIONARY else {}
	match str(n.get("tipo", "")):
		"mal":
			return TEXTOS["nota_mal"] + (" · " + sitio if sitio != "" else "")
		"frase":
			var quien := str(ctx.get("quien", ctx.get("persona", "")))
			return TEXTOS["nota_frase"] + (" · " + (quien if quien != "" else sitio) if quien != "" or sitio != "" else "")
		"mapa":
			return TEXTOS["nota_mapa"] + " · " + TEXTOS["nota_cambios"] % [sitio if sitio != "" else "?", int(n.get("n_cambios", 0))]
		"instancia":  # una instancia de un jugador que el creador ha mandado al Mac desde «Jugadores»
			return TEXTOS["nota_instancia"] + (" · " + str(ctx["firma"]) if str(ctx.get("firma", "")) != "" else "")
	return TEXTOS["nota_otra"] + (" · " + sitio if sitio != "" else "")

## Una tarjeta de «Tus notas»: piezas, botones ([{"id", "r", "rotulo"}]) y alto. i: su sitio en la lista.
func _medir_nota(n: Dictionary, i: int, ancho: float, k: float) -> Dictionary:
	var b := _m("borde", k)
	var px := roundf(12 * k)
	var x := b + px
	var w := ancho - 2 * x
	var piezas: Array = []
	var y := b + roundf(10 * k)
	var t_nom := _l("nombre", k)
	var lado_icono := roundf(t_nom * 1.1)
	var titulo := titulo_nota(n)
	var alto_nom := maxf(_alto(titulo, w - lado_icono - roundf(8 * k), t_nom), lado_icono)
	piezas.append({"que": "icono", "r": Rect2(x, y + roundf(2 * k), lado_icono, lado_icono), "texto": "", "tipo": str(n["tipo"])})
	piezas.append({"que": "nombre", "r": Rect2(x + lado_icono + roundf(8 * k), y, w - lado_icono - roundf(8 * k), alto_nom), "texto": titulo, "tam": t_nom})
	y += alto_nom + roundf(2 * k)
	var t_m := _l("menudo", k)
	var linea := fecha(str(n["decidido_en"]))
	if n["x"] != null and n["y"] != null:
		linea += (" · " if linea != "" else "") + TEXTOS["nota_casilla"] % [n["x"], n["y"]]
	if linea != "":
		piezas.append({"que": "texto", "r": Rect2(x, y, w, t_m * 1.3), "texto": linea, "tam": t_m, "color": TEMA["gris"]})
		y += roundf(t_m * 1.3 + 4 * k)
	var texto := str(n["texto"])
	if texto.length() > NOTA_LISTA_MAX:
		texto = texto.substr(0, NOTA_LISTA_MAX).strip_edges() + "…"
	if texto != "":
		var t_t := _l("texto", k)
		var h := _alto(texto, w, t_t)
		piezas.append({"que": "texto", "r": Rect2(x, y, w, h), "texto": texto, "tam": t_t, "color": TEMA["tinta"]})
		y += h
	# La foto, si se ha pedido: entera, como mucho de 320 de alto (en puntos de la maqueta), con el punto marcado.
	var id: int = n["id"]
	if fotos_abiertas.has(id) and fotos.has(id):
		var tex: Texture2D = fotos[id]
		var tam: Vector2 = tex.get_size()
		var alto_f := minf(roundf(320 * k), w * tam.y / tam.x)
		var ancho_f := alto_f * tam.x / tam.y
		y += roundf(8 * k)
		piezas.append({"que": "imagen", "r": Rect2(x + (w - ancho_f) / 2.0, y, ancho_f, alto_f), "texto": "", "id": id})
		y += alto_f
	# Chapa del estado y, a la derecha, «Ver foto».
	y += roundf(10 * k)
	var estado := str(n["estado"])
	var t_chapa := _l("menudo", k)
	var chapa_w := UI.ancho_texto(str(CHAPAS_NOTA[estado]), t_chapa) + 2 * roundf(12 * k)
	var chapa_h := roundf(t_chapa * 1.3 + 6 * k)
	var alto_b := roundf(46 * k)
	var botones: Array = []
	var alto_fila := chapa_h
	if bool(n["tiene_foto"]):
		var rot: String = TEXTOS["ocultar_foto"] if fotos_abiertas.has(id) else TEXTOS["ver_foto"]
		var w_b := minf(w * 0.45, UI.ancho_texto(rot, _l("boton", k)) + roundf(48 * k))
		botones.append({"id": "foto:%d" % i, "r": Rect2(x + w - w_b, y, w_b, alto_b), "rotulo": rot})
		alto_fila = alto_b
	piezas.append({"que": "chapa", "r": Rect2(x, y + (alto_fila - chapa_h) / 2.0 - (roundf(2 * k) if not botones.is_empty() else 0.0), chapa_w, chapa_h), "texto": str(CHAPAS_NOTA[estado]), "tam": t_chapa,
		"color": TEMA["chapa_" + estado], "tinta": TEMA["tinta_" + estado]})
	y += alto_fila
	# Lo que contesta el Mac.
	var resp := str(n["respuesta"])
	if resp == "" and estado == "descartada":
		resp = TEXTOS["nota_descartada"]
	elif resp != "":
		resp = TEXTOS["nota_respuesta"] + resp
	if resp != "":
		var t_r := _l("nota", k)
		var h_r := _alto(resp, w - 16 * k, t_r) + roundf(10 * k)
		y += roundf(10 * k)
		piezas.append({"que": "franja", "r": Rect2(x, y, w, h_r), "texto": resp, "tam": t_r, "fondo": TEMA["franja_nota"] if estado == "descartada" else TEMA["franja_corregido"]})
		y += h_r
	return {"piezas": piezas, "botones": botones, "alto": y + roundf(12 * k) + b}

## Los botones de la tarjeta i de «Jugadores», en su orden (para el teclado).
func _botones_jugador(i: int) -> Array:
	if i < 0 or i >= jug_lista.size():
		return []
	return _medir_jugador(jug_lista[i], i, 800.0, 1.2)["botones"]

## Una tarjeta de «Jugadores»: firma y sitio, chapa del asunto, hora y versión, el texto y los dos botones.
func _medir_jugador(n: Dictionary, i: int, ancho: float, k: float) -> Dictionary:
	var b := _m("borde", k)
	var px := roundf(12 * k)
	var x := b + px
	var w := ancho - 2 * x
	var piezas: Array = []
	var y := b + roundf(10 * k)
	var apagada: bool = n["leida"]
	var gris: Color = TEMA["gris"]
	var asunto := str(n["asunto"])
	var t_chapa := _l("menudo", k)
	var chapa_w := UI.ancho_texto(str(CHAPAS_ASUNTO[asunto]), t_chapa) + 2 * roundf(12 * k)
	var chapa_h := roundf(t_chapa * 1.3 + 6 * k)
	var t_nom := _l("nombre", k)
	var sitio := str(n.get("sitio", "")) if str(n.get("sitio", "")) != "" else nombre_sitio(str(n["mapa"]))
	var titulo: String = TEXTOS["jug_titulo"] % [n["firma"], sitio] if sitio != "" else str(n["firma"])
	var w_nom := w - chapa_w - roundf(8 * k)
	var alto_nom := maxf(_alto(titulo, w_nom, t_nom), chapa_h)
	piezas.append({"que": "nombre", "r": Rect2(x, y, w_nom, alto_nom), "texto": titulo, "tam": t_nom, "color": gris if apagada else TEMA["tinta"]})
	piezas.append({"que": "chapa", "r": Rect2(x + w - chapa_w, y + roundf(2 * k), chapa_w, chapa_h), "texto": str(CHAPAS_ASUNTO[asunto]), "tam": t_chapa,
		"color": (TEMA["chapa_" + asunto] as Color).lerp(TEMA["tarjeta_apagada"], 0.45) if apagada else TEMA["chapa_" + asunto], "tinta": TEMA["texto_boton"]})
	y += alto_nom + roundf(2 * k)
	var t_m := _l("menudo", k)
	var trozos: Array = []
	if fecha(str(n["creada"])) != "":
		trozos.append(fecha(str(n["creada"])))
	if int(n.get("x", -1)) >= 0 and int(n.get("y", -1)) >= 0:
		trozos.append(TEXTOS["jug_casilla"] % [int(n["x"]), int(n["y"])])
	if str(n.get("canal", "")) == "adelantado":
		trozos.append(TEXTOS["jug_adelantado"])
	if str(n["sello_version"]) != "":
		trozos.append(TEXTOS["jug_version"] % n["sello_version"])
	if bool(n["al_mac"]):
		trozos.append(TEXTOS["jug_al_mac"])
	elif apagada:
		trozos.append(TEXTOS["jug_leida"])
	if not trozos.is_empty():
		piezas.append({"que": "texto", "r": Rect2(x, y, w, t_m * 1.3), "texto": " · ".join(trozos), "tam": t_m, "color": gris})
		y += roundf(t_m * 1.3 + 4 * k)
	var t_t := _l("texto", k)
	var h := _alto(str(n["texto"]), w, t_t)
	piezas.append({"que": "texto", "r": Rect2(x, y, w, h), "texto": str(n["texto"]), "tam": t_t, "color": gris if apagada else TEMA["tinta"]})
	y += h
	var botones: Array = []
	# «Ir allí» sale en las que traen un mapa que existe en esta versión (también en las ya leídas).
	var con_ir: bool = str(n["mapa"]) != "" and FileAccess.file_exists(Datos.ruta("mapas/%s.json" % str(n["mapa"])))
	if not apagada or con_ir:
		y += roundf(10 * k)
		var alto_b := roundf(46 * k)
		var hueco := roundf(10 * k)
		if apagada:
			botones.append({"id": "ir:%d" % i, "r": Rect2(x, y, roundf(w * 0.4), alto_b), "rotulo": TEXTOS["ir_alli"], "fondo": TEMA["chapa_idea"], "visto": false, "tinta": TEMA["texto_boton"]})
		elif con_ir:
			var w_ir := roundf(w * 0.26)
			var w_leido := roundf(w * 0.28)
			botones.append({"id": "leido:%d" % i, "r": Rect2(x, y, w_leido, alto_b), "rotulo": TEXTOS["leido"], "fondo": TEMA["boton_neutro"], "visto": true})
			botones.append({"id": "ir:%d" % i, "r": Rect2(x + w_leido + hueco, y, w_ir, alto_b), "rotulo": TEXTOS["ir_alli"], "fondo": TEMA["chapa_idea"], "visto": false, "tinta": TEMA["texto_boton"]})
			botones.append({"id": "almac:%d" % i, "r": Rect2(x + w_leido + w_ir + 2 * hueco, y, w - w_leido - w_ir - 2 * hueco, alto_b), "rotulo": TEXTOS["al_mac"], "fondo": TEMA["boton_principal"], "visto": false})
		else:
			var w_b := (w - hueco) / 2.0
			botones.append({"id": "leido:%d" % i, "r": Rect2(x, y, w_b, alto_b), "rotulo": TEXTOS["leido"], "fondo": TEMA["boton_neutro"], "visto": true})
			botones.append({"id": "almac:%d" % i, "r": Rect2(x + w_b + hueco, y, w_b, alto_b), "rotulo": TEXTOS["al_mac"], "fondo": TEMA["boton_principal"], "visto": false})
		y += alto_b
	return {"piezas": piezas, "botones": botones, "alto": y + roundf(12 * k) + b, "apagada": apagada}

## Icono pintado a mano de cada tipo de nota (la letra del navegador no trae ⚑ ni ✎): banderita, bocadillo o cuadrícula.
static func _icono_nota(ci: CanvasItem, r: Rect2, tipo: String, k: float) -> void:
	var t: Color = TEMA["tinta"]
	var g := maxf(2.0, roundf(2 * k))
	match tipo:
		"mal":
			ci.draw_rect(Rect2(r.position.x + r.size.x * 0.18, r.position.y + r.size.y * 0.08, g, r.size.y * 0.86), t)
			var a := r.position + Vector2(r.size.x * 0.18 + g, r.size.y * 0.1)
			var tri := PackedVector2Array([a, a + Vector2(r.size.x * 0.68, r.size.y * 0.2), a + Vector2(0, r.size.y * 0.42)])
			ci.draw_colored_polygon(tri, TEMA["icono_mal"])
			ci.draw_polyline(PackedVector2Array([tri[0], tri[1], tri[2], tri[0]]), t, g * 0.75, true)
		"frase":
			var caja := Rect2(r.position + Vector2(0, r.size.y * 0.1), Vector2(r.size.x, r.size.y * 0.62))
			ci.draw_colored_polygon(PackedVector2Array([caja.position + Vector2(r.size.x * 0.2, caja.size.y - 1), caja.position + Vector2(r.size.x * 0.45, caja.size.y - 1), caja.position + Vector2(r.size.x * 0.18, caja.size.y + r.size.y * 0.25)]), t)
			_redonda(ci, caja, TEMA["icono_frase"], r.size.x * 0.2, g, t)
		_:
			var l := (r.size.x - g) / 2.0
			for cx in 2:
				for cy in 2:
					_redonda(ci, Rect2(r.position + Vector2(cx * (l + g), cy * (l + g)), Vector2(l, l)), TEMA["icono_mapa"] if (cx + cy) % 2 == 0 else TEMA["carta"], 2.0, maxf(1.0, g * 0.75), t)

## Las tres pestañas en pastilla; la que está puesta, en tinta con la letra clara.
func _pintar_pestanas(pl: Dictionary, k: float) -> void:
	var rc: Rect2 = pl["pest_cambios"]
	var rj: Rect2 = pl["pest_jugadores"]
	var todo := Rect2(rc.position, Vector2(rj.end.x - rc.position.x, rc.size.y))
	var radio := todo.size.y / 2.0
	_caja(self, todo, TEMA["carta"], PILDORA, k)
	var puesta: Rect2 = pl["pest_" + pestana]
	var sb := StyleBoxFlat.new()
	sb.bg_color = TEMA["tinta"]
	sb.anti_aliasing = true
	if pestana == "cambios":
		sb.corner_radius_top_left = int(radio)
		sb.corner_radius_bottom_left = int(radio)
	elif pestana == "jugadores":
		sb.corner_radius_top_right = int(radio)
		sb.corner_radius_bottom_right = int(radio)
	draw_style_box(sb, puesta)
	var g := _m("borde", k)
	for r in [pl["pest_notas"] as Rect2, rj]:
		draw_rect(Rect2(r.position.x - g / 2.0, r.position.y, g, r.size.y), TEMA["tinta"])
	for cual in PESTANAS:
		var r: Rect2 = pl["pest_" + cual]
		var tam := _l("boton", k)
		var rot := rotulo_pestana(cual)
		while tam > 11 and UI.ancho_texto(rot, tam) > r.size.x - roundf(10 * k):
			tam -= 1
		var y := r.position.y + (r.size.y - UI.fuente().get_height(tam)) / 2.0
		_parrafo(self, Vector2(r.position.x, y), rot, r.size.x, tam, TEMA["blanco"] if cual == pestana else TEMA["tinta"], true, HORIZONTAL_ALIGNMENT_CENTER)

## Lo que dice cada pestaña: «Cambios (7)», «Tus notas (3)», «Jugadores · 2» (las nuevas, si hay alguna).
func rotulo_pestana(cual: String) -> String:
	match cual:
		"cambios":
			return TEXTOS["pest_cuenta"] % [TEXTOS["pest_cambios"], cambios.size()] if fase != "cargando" or not cambios.is_empty() else TEXTOS["pest_cambios"]
		"notas":
			return TEXTOS["pest_cuenta"] % [TEXTOS["pest_notas"], notas_lista.size()] if notas_estado == "ok" else TEXTOS["pest_notas"]
	return TEXTOS["pest_nuevas"] % [TEXTOS["pest_jugadores"], jug_nuevas] if jug_nuevas > 0 else TEXTOS["pest_jugadores"]


## Cuadro de la nota: {"caja", "titulo", "campo", "mandar", "cancelar", ...}.
func _cuadro_nota(pl: Dictionary) -> Dictionary:
	var k: float = pl["k"]
	var z: Rect2 = pl["z"]
	var x := roundf(22 * k)
	var w := 960.0 - 2 * x
	var px := 6 + roundf(20 * k)
	var wi := w - 2 * px
	var titulo: String = TEXTOS["nota_titulo"] % (str(cambios[nota_de]["titulo"]) if nota_de >= 0 and nota_de < cambios.size() else "")
	var c := {"texto_titulo": titulo, "wi": wi, "xi": x + px}
	var y := 6 + roundf(18 * k)
	c["y_titulo"] = y
	y += _alto(titulo, wi, _l("cuadro", k)) + roundf(6 * k)
	c["y_pregunta"] = y
	y += _alto(TEXTOS["nota_pregunta"], wi, _l("cuerpo", k)) + roundf(12 * k)
	var alto_campo := roundf((150 if pl["alta"] else 110) * k)
	if _editor == null and nota != "":
		alto_campo = maxf(alto_campo, _alto(nota, wi - 2 * (4 + roundf(10 * k)), _l("campo", k)) + 2 * (4 + roundf(10 * k)))
	c["y_campo"] = y
	y += alto_campo + roundf(4 * k)
	c["y_cuenta"] = y
	y += _l("menudo", k) * 1.3 + roundf(8 * k)
	if nota_error != "":
		c["y_error"] = y
		y += _alto(nota_error, wi, _l("nota", k)) + roundf(8 * k)
	c["y_botones"] = y
	var alto_b := roundf(46 * k)
	y += alto_b + roundf(8 * k)
	c["y_pie"] = y
	y += _alto(TEXTOS["nota_pie"], wi, _l("menudo", k)) + roundf(18 * k) + 6
	var arriba: float = z.position.y + roundf(170 * k) if pl["alta"] else z.position.y + maxf(10.0, floorf((z.size.y - y) / 2.0))
	if arriba + y > z.end.y - 10.0:
		arriba = maxf(z.position.y + 10.0, z.end.y - 10.0 - y)
	c["caja"] = Rect2(x, arriba, w, y)
	for clave in ["y_titulo", "y_pregunta", "y_campo", "y_cuenta", "y_error", "y_botones", "y_pie"]:
		if c.has(clave):
			c[clave] = float(c[clave]) + arriba
	c["campo"] = Rect2(x + px, float(c["y_campo"]), wi, alto_campo)
	var ancho_b := (wi - roundf(10 * k)) / 2.0
	c["mandar"] = Rect2(x + px, float(c["y_botones"]), ancho_b, alto_b)
	c["cancelar"] = Rect2(x + px + ancho_b + roundf(10 * k), float(c["y_botones"]), ancho_b, alto_b)
	return c

func _cuadro_confirmar(pl: Dictionary) -> Dictionary:
	var k: float = pl["k"]
	var z: Rect2 = pl["z"]
	var x := roundf(22 * k)
	var w := 960.0 - 2 * x
	var px := 6 + roundf(20 * k)
	var wi := w - 2 * px
	var tope := 12 if pl["alta"] else 5
	var lineas: Array = []
	for i in cambios.size():
		if i >= tope and cambios.size() > tope + 1:
			lineas.append({"texto": TEXTOS["confirmar_mas"] % (cambios.size() - tope), "visto": false})
			break
		lineas.append({"texto": str(cambios[i]["titulo"]) + (str(TEXTOS["confirmar_corregido"]) if int(cambios[i]["vueltas"]) > 0 else ""), "visto": true})
	var c := {"wi": wi, "xi": x + px, "lineas": lineas, "alto_linea": roundf(34 * k)}
	var y := 6 + roundf(18 * k)
	c["y_titulo"] = y
	y += _alto(TEXTOS["confirmar_titulo"], wi, _l("cuadro", k)) + roundf(6 * k)
	c["y_texto"] = y
	y += _alto(TEXTOS["confirmar_texto"], wi, _l("cuerpo", k)) + roundf(12 * k)
	c["y_lineas"] = y
	y += lineas.size() * float(c["alto_linea"]) + roundf(12 * k)
	c["y_botones"] = y
	var alto_b := roundf(46 * k)
	y += alto_b + roundf(8 * k)
	c["y_pie"] = y
	y += _alto(TEXTOS["confirmar_pie"], wi, _l("menudo", k)) + roundf(18 * k) + 6
	var arriba: float = z.position.y + maxf(10.0, floorf((z.size.y - y) / 2.0))
	c["caja"] = Rect2(x, arriba, w, y)
	for clave in ["y_titulo", "y_texto", "y_lineas", "y_botones", "y_pie"]:
		c[clave] = float(c[clave]) + arriba
	var ancho_b := (wi - roundf(10 * k)) / 2.0
	c["si"] = Rect2(x + px, float(c["y_botones"]), ancho_b, alto_b)
	c["no"] = Rect2(x + px + ancho_b + roundf(10 * k), float(c["y_botones"]), ancho_b, alto_b)
	return c

## Cuadro con un título, un texto y botones debajo (avisos y errores).
func _cuadro_simple(pl: Dictionary, titulo: String, texto: String) -> Dictionary:
	var k: float = pl["k"]
	var z: Rect2 = pl["z"]
	var x := roundf(22 * k)
	var w := 960.0 - 2 * x
	var px := 6 + roundf(20 * k)
	var wi := w - 2 * px
	var c := {"wi": wi, "xi": x + px, "titulo": titulo, "texto": texto}
	var y := 6 + roundf(18 * k)
	c["y_titulo"] = y
	y += _alto(titulo, wi, _l("cuadro", k)) + roundf(8 * k)
	c["y_texto"] = y
	if texto != "":
		y += _alto(texto, wi, _l("cuerpo", k)) + roundf(6 * k)
	y += roundf(8 * k)
	c["y_botones"] = y
	var alto_b := roundf(46 * k)
	y += alto_b + roundf(18 * k) + 6
	var arriba: float = z.position.y + maxf(10.0, floorf((z.size.y - y) / 2.0))
	c["caja"] = Rect2(x, arriba, w, y)
	for clave in ["y_titulo", "y_texto", "y_botones"]:
		c[clave] = float(c[clave]) + arriba
	c["alto_b"] = alto_b
	return c

func _cuadro_aviso(pl: Dictionary) -> Dictionary:
	var c := _cuadro_simple(pl, aviso_titulo, aviso_texto)
	var ancho_b := float(c["wi"]) / 2.0
	c["boton"] = Rect2(float(c["xi"]) + (float(c["wi"]) - ancho_b) / 2.0, float(c["y_botones"]), ancho_b, float(c["alto_b"]))
	return c

func _titulo_error() -> String:
	return TEXTOS["error_notas"] if pestana == "notas" else TEXTOS["error_titulo"]

func _cuadro_error(pl: Dictionary) -> Dictionary:
	var c := _cuadro_simple(pl, _titulo_error(), mensaje(error_estado))
	var hueco := roundf(10 * float(pl["k"]))
	var ancho_b := (float(c["wi"]) - hueco) / 2.0
	c["reintentar"] = Rect2(float(c["xi"]), float(c["y_botones"]), ancho_b, float(c["alto_b"]))
	c["volver"] = Rect2(float(c["xi"]) + ancho_b + hueco, float(c["y_botones"]), ancho_b, float(c["alto_b"]))
	return c

# ---------------------------------------------------------------- piezas de pintar (todas tiran de TEMA)

const CORTE := TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE
const PILDORA := 9999.0   ## radio «todo lo redondo que quepa»

## Alto de un párrafo ajustado a ese ancho (una palabra más larga que la línea se parte).
static func _alto(s: String, ancho: float, tam: int) -> float:
	if s == "":
		return 0.0
	return UI.fuente().get_multiline_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, ancho, tam, -1, CORTE).y

static func _parrafo(ci: CanvasItem, pos: Vector2, s: String, ancho: float, tam: int, color: Color, gorda: bool = false, alin: int = HORIZONTAL_ALIGNMENT_LEFT) -> void:
	if s == "":
		return
	var base := pos + Vector2(0, UI.fuente().get_ascent(tam))
	ci.draw_multiline_string(UI.fuente(), base, s, alin, ancho, tam, -1, color, CORTE)
	if gorda:  # la letra del juego no trae negrita: se repasa un punto más allá
		ci.draw_multiline_string(UI.fuente(), base + Vector2(maxf(1.0, tam * 0.04), 0), s, alin, ancho, tam, -1, color, CORTE)
	Emojis.pintar_en(ci, pos, s, ancho, tam, alin, CORTE)  # los emojis de la charla, encima de su hueco

## Una línea, recortada con puntos suspensivos si no cabe.
static func _linea_corta(s: String, ancho: float, tam: int) -> String:
	if UI.ancho_texto(s, tam) <= ancho:
		return s
	while s.length() > 1 and UI.ancho_texto(s + "…", tam) > ancho:
		s = s.substr(0, s.length() - 1)
	return s.strip_edges() + "…"

## La marca de «visto», pintada a mano (la letra del navegador no trae ese signo).
static func _visto(ci: CanvasItem, pos: Vector2, tam: float, color: Color) -> void:
	ci.draw_polyline(PackedVector2Array([pos + Vector2(0, tam * 0.55), pos + Vector2(tam * 0.32, tam * 0.85), pos + Vector2(tam * 0.85, tam * 0.2)]), color, maxf(2.0, tam * 0.16), true)

static func _redonda(ci: CanvasItem, r: Rect2, color: Color, radio: float, borde: float = 0.0, color_borde: Color = Color.BLACK) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.set_corner_radius_all(int(minf(radio, minf(r.size.x, r.size.y) / 2.0)))
	if borde > 0.0:
		sb.border_color = color_borde
		sb.set_border_width_all(int(borde))
	sb.anti_aliasing = true
	ci.draw_style_box(sb, r)

## La caja del tema: fondo, borde fino de tinta, esquinas redondas y, si se pide, sombra dura debajo y halo.
## radio y sombra llegan ya multiplicados por k. La sombra se pinta por fuera de r, hacia abajo.
static func _caja(ci: CanvasItem, r: Rect2, fondo: Color, radio: float, k: float, sombra: float = 0.0, con_borde: bool = true, halo: bool = false) -> void:
	radio = minf(radio, minf(r.size.x, r.size.y) / 2.0)
	if halo:
		var h := _m("halo_ancho", k)
		_redonda(ci, Rect2(r.position, r.size + Vector2(0, sombra)).grow(h), TEMA["halo"], radio + h)
	if sombra > 0.0:
		_redonda(ci, Rect2(r.position + Vector2(0, sombra), r.size), TEMA["tinta"], radio)
	_redonda(ci, r, fondo, radio, _m("borde", k) if con_borde else 0.0, TEMA["tinta"])

## Botón en píldora con su sombra (dentro de r) y el rótulo centrado en negrita. senalado: con halo.
static func _boton(ci: CanvasItem, r: Rect2, fondo: Color, rotulo: String, k: float, senalado: bool = false, con_visto: bool = false, tinta: Color = TEMA["texto_boton"]) -> void:
	var sombra := _m("sombra_boton", k)
	var cara := Rect2(r.position, r.size - Vector2(0, sombra))
	_caja(ci, cara, fondo, PILDORA, k, sombra, true, senalado)
	var tam := _l("boton", k)
	while tam > 12 and UI.ancho_texto(rotulo, tam) > cara.size.x - 24 * k - (tam * 1.25 if con_visto else 0.0):
		tam -= 1
	var ancho_t := UI.ancho_texto(rotulo, tam)
	var marca := tam * 1.25 if con_visto else 0.0
	var x := cara.position.x + (cara.size.x - ancho_t - marca) / 2.0
	var y := cara.position.y + (cara.size.y - UI.fuente().get_height(tam)) / 2.0
	if con_visto:
		_visto(ci, Vector2(x, y + UI.fuente().get_height(tam) * 0.14), tam * 0.9, tinta)
	_parrafo(ci, Vector2(x + marca, y), rotulo, -1, tam, tinta, true)

## Lo que dice el renglón de debajo del botón grande.
func texto_pie() -> String:
	var n := cuenta(cambios)
	if fase == "cargando":
		return TEXTOS["cargando"]
	if fase == "error":
		return ""
	if paso_pendiente:
		return TEXTOS["pedido"]
	if int(n["total"]) == 0:
		var s: String = TEXTOS["pasar_nada"]
		if ultimo_paso != "" and fecha(ultimo_paso) != "":
			s += " " + TEXTOS["ultimo_paso"] % fecha(ultimo_paso)
		return s
	if encendido():
		return TEXTOS["pasar_cuenta"] % [n["vale"], n["total"]]
	return TEXTOS["pasar_falta"] % [n["vale"], n["total"]]

## El botón grande de abajo, apagado o encendido, con su renglón de debajo.
func _pintar_pie(ci: CanvasItem, r: Rect2, k: float) -> void:
	ci.draw_rect(r, TEMA["pie"])
	var sombra := _m("sombra_caja", k)
	var alto := minf(roundf(110 * k), r.size.y - 2 * roundf(10 * k) - sombra)
	var caja := Rect2(r.position.x + roundf(14 * k), r.position.y + (r.size.y - alto - sombra) / 2.0, r.size.x - 2 * roundf(14 * k), alto)
	var on := encendido()
	var senalado := fase == "lista" and sel >= cambios.size()
	_caja(ci, caja, TEMA["boton_principal"] if on else TEMA["boton_apagado"], PILDORA, k, sombra, true, senalado)
	var sub := texto_pie()
	var tam := _l("cuadro", k)
	var tam_s := _l("texto", k)
	var wi := caja.size.x - caja.size.y  # la píldora es redonda en las puntas: el texto no llega a ellas
	while tam_s > 11 and _alto(sub, wi, tam_s) > UI.fuente().get_height(tam_s) * 1.5:
		tam_s -= 1  # el renglón de debajo, en una sola línea
	var alto_s := _alto(sub, wi, tam_s)
	var alto_t := UI.fuente().get_height(tam)
	var hueco := roundf(2 * k)
	var y := caja.position.y + (caja.size.y - alto_t - (alto_s + hueco if sub != "" else 0.0)) / 2.0
	var ancho_t := UI.ancho_texto(TEXTOS["pasar"], tam)
	var flecha := tam * 1.1 if on else 0.0
	var x := caja.position.x + (caja.size.x - ancho_t - flecha) / 2.0
	if on:
		var cy := y + alto_t * 0.52
		ci.draw_colored_polygon(PackedVector2Array([Vector2(x, cy - tam * 0.4), Vector2(x, cy + tam * 0.4), Vector2(x + tam * 0.62, cy)]), TEMA["tinta"])
	_parrafo(ci, Vector2(x + flecha, y), TEXTOS["pasar"], -1, tam, TEMA["tinta"] if on else TEMA["texto_apagado"], true)
	if sub != "":
		_parrafo(ci, Vector2(caja.position.x + (caja.size.x - wi) / 2.0, y + alto_t + hueco), sub, wi, tam_s, TEMA["tinta"] if paso_pendiente else TEMA["gris"], paso_pendiente, HORIZONTAL_ALIGNMENT_CENTER)
	if fase in ["nota", "confirmar", "aviso", "error"] or ocupado:
		ci.draw_rect(r, TEMA["velo"])

func _pintar_pie_fuera() -> void:
	_pintar_pie(_pie, Rect2(Vector2.ZERO, _pie.size), 960.0 / 540.0)

# ---------------------------------------------------------------- pintar

func _draw() -> void:
	var pl := plan()
	var z: Rect2 = pl["z"]
	var k: float = pl["k"]
	# Fondo a rayas finas, como en la maqueta.
	draw_rect(Rect2(0, z.position.y - 900.0, 960, z.size.y + 1800.0), TEMA["fondo"])
	var paso := roundf(24 * k)
	var y := z.position.y
	while y < z.end.y:
		draw_rect(Rect2(0, y + paso - roundf(2 * k), 960, roundf(2 * k)), TEMA["fondo_raya"])
		y += paso
	# Título con los dos sellos.
	var t: Rect2 = pl["titulo"]
	_caja(self, t, TEMA["papel"], _m("radio_caja", k), k, _m("sombra_caja", k))
	var xi := t.position.x + 6 + roundf(18 * k)
	_parrafo(self, Vector2(xi, t.position.y + 6 + roundf(8 * k)), TEXTOS["titulo"], -1, _l("titulo", k), TEMA["tinta"], true)
	_parrafo(self, Vector2(xi, t.position.y + 6 + roundf(8 * k) + _l("titulo", k) * 1.3), TEXTOS["enviando"] if ocupado and fase != "cargando" else texto_version, t.size.x - 12 - 36 * k, _l("boton", k), TEMA["gris"])
	_boton(self, pl["volver"], TEMA["boton_neutro"], TEXTOS["volver"], k, false, false, TEMA["tinta"])
	_pintar_pestanas(pl, k)
	if (pl["filtro"] as Rect2).size.y > 0:
		var rf: Rect2 = pl["filtro"]
		_parrafo(self, Vector2(rf.position.x + roundf(8 * k), rf.position.y + (rf.size.y - UI.fuente().get_height(_l("nota", k))) / 2.0), TEXTOS["filtro"] % nombre_filtro(), rf.size.x, _l("nota", k), TEMA["tinta"], true)
	# Caja de la lista (las tarjetas las pinta _lienzo, que recorta).
	var l: Rect2 = pl["lista"]
	_caja(self, l, TEMA["papel"], _m("radio_caja", k), k, _m("sombra_caja", k))
	var vista: Rect2 = pl["vista"]
	_lienzo.position = vista.position
	_lienzo.size = vista.size
	_velo.position = Vector2.ZERO
	_velo.size = size
	if pestana == "notas":
		var aviso_n := ""
		if notas_estado == "cargando":
			aviso_n = TEXTOS["cargando_notas"]
		elif notas_estado == "ok" and notas_lista.is_empty():
			aviso_n = TEXTOS["vacio_notas"]
		_parrafo(self, Vector2(vista.position.x, vista.position.y + roundf(16 * k)), aviso_n, vista.size.x, _l("cuerpo", k), TEMA["gris"])
	elif pestana == "jugadores":
		var aviso_j := ""
		if jug_estado == "cargando":
			aviso_j = TEXTOS["cargando_jug"]
		elif jug_estado == "ok" and jug_lista.is_empty():
			aviso_j = TEXTOS["vacio_jug"] if jug_todas.is_empty() else TEXTOS["vacio_filtro"]
		_parrafo(self, Vector2(vista.position.x, vista.position.y + roundf(16 * k)), aviso_j, vista.size.x, _l("cuerpo", k), TEMA["gris"])
	elif fase == "cargando":
		_parrafo(self, Vector2(vista.position.x, vista.position.y + roundf(16 * k)), TEXTOS["cargando"], vista.size.x, _l("cuerpo", k), TEMA["gris"])
	elif fase != "error" and cambios.is_empty():
		_parrafo(self, Vector2(vista.position.x, vista.position.y + roundf(16 * k)), TEXTOS["vacio"], vista.size.x, _l("cuerpo", k), TEMA["gris"])
	# Barra de la lista, si no cabe entera.
	var contenido: float = pl["alto_contenido"]
	if contenido > vista.size.y + 1.0:
		var carril := Rect2(l.end.x - roundf(9 * k), vista.position.y + roundf(14 * k), roundf(4 * k), vista.size.y - 2 * roundf(14 * k))
		_redonda(self, carril, TEMA["punteado"], PILDORA)
		var largo := maxf(roundf(20 * k), carril.size.y * vista.size.y / contenido)
		var pos := (carril.size.y - largo) * desplazo / (contenido - vista.size.y)
		_redonda(self, Rect2(carril.position.x, carril.position.y + pos, carril.size.x, largo), TEMA["tinta"], PILDORA)
	if (pl["pie"] as Rect2).size.y > 0.0:
		_pintar_pie(self, pl["pie"], k)
	_colocar_editor()

func _pintar_tarjetas() -> void:
	if fase == "cargando" or (fase == "error" and pestana == "cambios") or (pestana == "notas" and notas_estado != "ok") or (pestana == "jugadores" and jug_estado != "ok"):
		return
	var pl := plan()
	var k: float = pl["k"]
	var vista: Rect2 = pl["vista"]
	var tar: Array = pl["tarjetas"]
	for i in tar.size():
		var m: Dictionary = tar[i]
		var r: Rect2 = m["r"]
		var o := Vector2(0, -desplazo)
		if r.end.y + o.y < -12.0 or r.position.y + o.y > vista.size.y + 12.0:
			continue  # fuera de la vista
		_caja(_lienzo, Rect2(r.position + o, r.size), TEMA["tarjeta_apagada"] if m.get("apagada", false) else TEMA["carta"], _m("radio_tarjeta", k), k, _m("sombra_tarjeta", k))
		var esquina := r.position + o
		for pz in m["piezas"]:
			var pr: Rect2 = pz["r"]
			var pos: Vector2 = esquina + pr.position
			match str(pz["que"]):
				"nombre":
					_parrafo(_lienzo, pos, str(pz["texto"]), pr.size.x, int(pz["tam"]), pz.get("color", TEMA["tinta"]), true)
				"chapa":
					_caja(_lienzo, Rect2(pos, pr.size), pz["color"], PILDORA, k, 0.0, false)
					_parrafo(_lienzo, Vector2(pos.x, pos.y + (pr.size.y - UI.fuente().get_height(int(pz["tam"]))) / 2.0), str(pz["texto"]), pr.size.x, int(pz["tam"]), pz["tinta"], true, HORIZONTAL_ALIGNMENT_CENTER)
				"texto":
					_parrafo(_lienzo, pos, str(pz["texto"]), pr.size.x, int(pz["tam"]), pz["color"])
				"franja":
					_caja(_lienzo, Rect2(pos, pr.size), pz["fondo"], _m("radio_franja", k), k, 0.0, false)
					_parrafo(_lienzo, pos + Vector2(roundf(8 * k), roundf(5 * k)), str(pz["texto"]), pr.size.x - 16 * k, int(pz["tam"]), TEMA["tinta"])
				"icono":
					_icono_nota(_lienzo, Rect2(pos, pr.size), str(pz["tipo"]), k)
				"imagen":
					_pintar_foto(_lienzo, Rect2(pos, pr.size), pz["id"], k)
		var foco := fase == "lista" and sel == i
		if pestana != "cambios":
			var nb := 0
			for b in m["botones"]:
				_boton(_lienzo, Rect2((b["r"] as Rect2).position + o, (b["r"] as Rect2).size), b.get("fondo", TEMA["boton_neutro"]), str(b["rotulo"]), k, foco and (pestana == "notas" or sel_boton == nb), b.get("visto", false), b.get("tinta", TEMA["tinta"]))
				nb += 1
			continue
		_boton(_lienzo, Rect2((m["vale"] as Rect2).position + o, (m["vale"] as Rect2).size), TEMA["boton_vale"], TEXTOS["vale"], k, foco and sel_boton == 0, true)
		_boton(_lienzo, Rect2((m["corregir"] as Rect2).position + o, (m["corregir"] as Rect2).size), TEMA["boton_corregir"], TEXTOS["corregir"], k, foco and sel_boton == 1)

## La foto de una nota, con su borde y, si se marcó un punto al mandarla, un círculo ahí.
func _pintar_foto(ci: CanvasItem, r: Rect2, id: int, k: float) -> void:
	var tex: Texture2D = fotos.get(id)
	if tex == null:
		return
	ci.draw_texture_rect(tex, r, false)
	_redonda(ci, r.grow(_m("borde", k) / 2.0), Color(0, 0, 0, 0), roundf(6 * k), _m("borde", k), TEMA["tinta"])
	for n in notas_lista:
		if int(n["id"]) == id:
			var pt = (n["contexto"] as Dictionary).get("punto")
			if typeof(pt) == TYPE_DICTIONARY and typeof(pt.get("x")) in [TYPE_INT, TYPE_FLOAT] and typeof(pt.get("y")) in [TYPE_INT, TYPE_FLOAT]:
				var c := r.position + Vector2(float(pt["x"]) / tex.get_width(), float(pt["y"]) / tex.get_height()) * r.size
				ci.draw_arc(c, roundf(14 * k), 0, TAU, 40, TEMA["marca_foto"], maxf(2.0, roundf(3 * k)), true)

func _pintar_cuadros() -> void:
	if not (fase in ["nota", "confirmar", "aviso", "error"]):
		return
	var pl := plan()
	var z: Rect2 = pl["z"]
	var k: float = pl["k"]
	var radio := _m("radio_caja", k)
	var sombra := _m("sombra_caja", k)
	_velo.draw_rect(Rect2(0, z.position.y - 900.0, 960, z.size.y + 1800.0), TEMA["velo"])
	match fase:
		"nota":
			var c := _cuadro_nota(pl)
			_caja(_velo, c["caja"], TEMA["papel"], radio, k, sombra)
			var xi: float = c["xi"]
			var wi: float = c["wi"]
			_parrafo(_velo, Vector2(xi, c["y_titulo"]), c["texto_titulo"], wi, _l("cuadro", k), TEMA["tinta"], true)
			_parrafo(_velo, Vector2(xi, c["y_pregunta"]), TEXTOS["nota_pregunta"], wi, _l("cuerpo", k), TEMA["tinta"])
			var escrito := _nota_escrita()
			if _editor == null:
				var campo: Rect2 = c["campo"]
				_caja(_velo, campo, TEMA["blanco"], _m("radio_campo", k), k)
				var dentro := 4 + roundf(10 * k)
				_parrafo(_velo, campo.position + Vector2(dentro, dentro), TEXTOS["nota_tocar"] if escrito == "" else escrito, campo.size.x - 2 * dentro, _l("campo", k), TEMA["texto_apagado"] if escrito == "" else TEMA["tinta"])
			var largo := limpiar_nota(escrito).length()
			_parrafo(_velo, Vector2(xi, c["y_cuenta"]), "%d / %d" % [largo, NOTA_MAX], wi, _l("menudo", k), TEMA["gris"], false, HORIZONTAL_ALIGNMENT_RIGHT)
			if _editor != null:
				_parrafo(_velo, Vector2(xi, c["y_cuenta"]), TEXTOS["nota_ayuda_teclado"], wi, _l("menudo", k), TEMA["gris"])
			if c.has("y_error"):
				_parrafo(_velo, Vector2(xi, c["y_error"]), nota_error, wi, _l("nota", k), TEMA["aviso"], true)
			_boton(_velo, c["mandar"], TEMA["boton_corregir"], TEXTOS["mandar"], k, sel_modal == 0)
			_boton(_velo, c["cancelar"], TEMA["boton_neutro"], TEXTOS["cancelar"], k, sel_modal == 1, false, TEMA["gris"])
			_parrafo(_velo, Vector2(xi, c["y_pie"]), TEXTOS["enviando"] if ocupado else TEXTOS["nota_pie"], wi, _l("menudo", k), TEMA["gris"])
		"confirmar":
			var c2 := _cuadro_confirmar(pl)
			_caja(_velo, c2["caja"], TEMA["papel"], radio, k, sombra)
			var xi2: float = c2["xi"]
			var wi2: float = c2["wi"]
			_parrafo(_velo, Vector2(xi2, c2["y_titulo"]), TEXTOS["confirmar_titulo"], wi2, _l("cuadro", k), TEMA["tinta"], true)
			_parrafo(_velo, Vector2(xi2, c2["y_texto"]), TEXTOS["confirmar_texto"], wi2, _l("cuerpo", k), TEMA["tinta"])
			var tam := _l("cuerpo", k)
			var alto_l: float = c2["alto_linea"]
			var lineas: Array = c2["lineas"]
			for i in lineas.size():
				var yl: float = float(c2["y_lineas"]) + i * alto_l
				var sangria := tam * 1.3 if lineas[i]["visto"] else 0.0
				if lineas[i]["visto"]:
					_visto(_velo, Vector2(xi2, yl + (alto_l - tam) / 2.0), tam * 0.9, TEMA["oliva"])
				_parrafo(_velo, Vector2(xi2 + sangria, yl + (alto_l - UI.fuente().get_height(tam)) / 2.0), _linea_corta(str(lineas[i]["texto"]), wi2 - sangria, tam), -1, tam, TEMA["tinta"])
				var xp := xi2  # raya de puntos bajo cada línea
				while xp < xi2 + wi2:
					_velo.draw_rect(Rect2(xp, yl + alto_l - 2, minf(roundf(6 * k), xi2 + wi2 - xp), 2), TEMA["punteado"])
					xp += roundf(10 * k)
			_boton(_velo, c2["si"], TEMA["boton_vale"], TEXTOS["confirmar_si"], k, sel_modal == 0)
			_boton(_velo, c2["no"], TEMA["boton_neutro"], TEXTOS["confirmar_no"], k, sel_modal == 1, false, TEMA["gris"])
			_parrafo(_velo, Vector2(xi2, c2["y_pie"]), TEXTOS["enviando"] if ocupado else TEXTOS["confirmar_pie"], wi2, _l("menudo", k), TEMA["gris"])
		"aviso":
			var c3 := _cuadro_aviso(pl)
			_caja(_velo, c3["caja"], TEMA["papel"], radio, k, sombra)
			_parrafo(_velo, Vector2(c3["xi"], c3["y_titulo"]), aviso_titulo, c3["wi"], _l("cuadro", k), TEMA["tinta"], true)
			_parrafo(_velo, Vector2(c3["xi"], c3["y_texto"]), aviso_texto, c3["wi"], _l("cuerpo", k), TEMA["tinta"])
			_boton(_velo, c3["boton"], TEMA["boton_vale"], TEXTOS["aviso_ok"], k, true)
		"error":
			var c4 := _cuadro_error(pl)
			_caja(_velo, c4["caja"], TEMA["papel"], radio, k, sombra)
			_parrafo(_velo, Vector2(c4["xi"], c4["y_titulo"]), _titulo_error(), c4["wi"], _l("cuadro", k), TEMA["tinta"], true)
			_parrafo(_velo, Vector2(c4["xi"], c4["y_texto"]), mensaje(error_estado), c4["wi"], _l("cuerpo", k), TEMA["tinta"])
			_boton(_velo, c4["reintentar"], TEMA["boton_vale"], TEXTOS["reintentar"], k, sel_modal == 0)
			_boton(_velo, c4["volver"], TEMA["boton_neutro"], TEXTOS["volver"], k, sel_modal == 1, false, TEMA["gris"])
