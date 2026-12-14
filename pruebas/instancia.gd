extends Node
## Prueba de la instancia del Ayuntamiento (codigo/instancia.gd) y de la pestaña «Jugadores» del panel de la beta.
## NO toca la red ni el servidor de verdad: usa el servidor simulado de pruebas/panel_beta.gd (clase Servidor), con la
## misma lógica que supabase/20261214155020_pkh_instancias_ayuntamiento.sql.
## Parte de una partida con equipo (la que deja humo.gd).
## Uso: godot --headless --path . -- --prueba=res://pruebas/instancia.gd --guardado=<copia de la partida de humo>
## Con ventana y --cap=<carpeta> deja capturas (móvil: --resolution 540x1170 y --tactil=1).

const PB = preload("res://pruebas/panel_beta.gd")
const PanelBeta = preload("res://codigo/panel_beta.gd")
const Instancia = preload("res://codigo/instancia.gd")
const Dialogo = preload("res://codigo/dialogo.gd")

const NOMBRE := "probeta"   ## cuenta de mentira: solo existe en el servidor simulado
const PIN := "4821"

var P
var M
var S
var fallos := 0
var dichos: Array = []

func _ready() -> void:
	P = get_parent()
	M = P.mundo
	_correr.call_deferred()

func cuadros(n: int = 2) -> void:
	for i in n:
		await get_tree().process_frame

func ok(cond: bool, que: String) -> void:
	print(("OK     " if cond else "FALLO  ") + que)
	if not cond:
		fallos += 1

func foto(nombre: String) -> void:
	if not Partida.args.has("cap") or DisplayServer.get_name() == "headless":
		return
	await cuadros(5)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(str(Partida.args["cap"]).path_join(nombre + ".png"))

func arriba() -> Variant:
	return P.pila.back() if not P.pila.is_empty() else null

func en_lista() -> bool:
	var t = arriba()
	return t is Dialogo and not t.opciones.is_empty() and t._ultima()

var _vistos := {}

func _apuntar() -> void:
	var t = arriba()
	if t is Dialogo and not _vistos.has(t.get_instance_id()):
		_vistos[t.get_instance_id()] = true
		for pg in t.paginas:
			dichos.append(str(pg))

func dicho(trozo: String, desde: int = 0) -> bool:
	for i in range(desde, dichos.size()):
		if str(dichos[i]).contains(trozo):
			return true
	return false

func pasar_textos() -> void:
	for i in 100:
		_apuntar()
		var t = arriba()
		if t == null or not (t is Dialogo) or en_lista():
			return
		P.pulsar("aceptar")
		await cuadros()

func elige(empieza: String) -> bool:
	await pasar_textos()
	if not en_lista():
		return false
	var t = arriba()
	for k in t.opciones.size():
		if str(t.opciones[k]).begins_with(empieza):
			t.sel = k
			P.pulsar("aceptar")
			await cuadros(4)
			return true
	return false

func papel() -> Variant:
	var t = arriba()
	return t if t != null and t.get_script() == Instancia else null

func panel() -> Variant:
	var t = arriba()
	return t if t != null and t.get_script() == PanelBeta else null

func ids(p) -> Array:
	var r: Array = []
	for z in p.zonas():
		r.append(str(z["id"]))
	return r

func zona(p, id: String) -> bool:
	var r: bool = p.pulsar_zona(id)
	await cuadros(4)
	return r

## Habla con el funcionario y elige «Rellenar instancia». Devuelve el papel abierto (o null).
func a_la_ventanilla() -> Variant:
	M.cargar_mapa("ayuntamiento", 5, 3, "arriba")
	await cuadros(4)
	await pasar_textos()
	P.pulsar("aceptar")
	await cuadros(3)
	await elige("Rellenar instancia")
	return papel()

func _correr() -> void:
	await cuadros(6)
	P.pulsar("aceptar")  # Continuar
	await cuadros()
	await pasar_textos()
	await cuadros(4)
	ok(P.pila.is_empty() and M.visible, "partida cargada, en el mundo")
	ok(not Nube.activa(), "la prueba no tiene red: Nube.activa() es falso")
	var nube_antes = Partida.datos.get("nube")
	S = PB.Servidor.new()
	S.cuenta(NOMBRE, PIN, true)
	S.cuenta("normal", "1111", false)
	PanelBeta.servidor = S.llamar
	PanelBeta.desfase_min = 60
	Nube.creador = false
	await _edificio()
	await _anonima()
	await _firmada()
	await _fallos()
	await _pestana()
	PanelBeta.servidor = Callable()
	PanelBeta.desfase_min = PanelBeta.NADA
	Nube.creador = false
	if nube_antes == null:
		Partida.datos.erase("nube")
	else:
		Partida.datos["nube"] = nube_antes
	print("RESULTADO: %s (%d fallos)" % ["BIEN" if fallos == 0 else "MAL", fallos])
	get_tree().quit(0 if fallos == 0 else 1)

# ---------------------------------------------------------------- el edificio

func _edificio() -> void:
	var bz: Dictionary = Datos.mapa("badajoz")
	var hay := false
	for s in bz.get("salidas", []):
		if str(s.get("mapa", s.get("a", ""))) == "ayuntamiento":
			hay = true
	ok(hay, "en Badajoz hay una puerta que lleva al Ayuntamiento")
	M.cargar_mapa("badajoz", 31, 46, "izquierda")   # al Ayuntamiento nuevo se entra por su costado, desde la plaza
	await cuadros(4)
	await pasar_textos()
	M.sin_encuentros = 9
	M.paso("izquierda")
	for i in 40:
		await cuadros(2)
		if M.mapa_id == "ayuntamiento" and not M.bloqueado:
			break
	await pasar_textos()
	ok(M.mapa_id == "ayuntamiento", "desde la Plaza de España se entra andando por la puerta (%s %d,%d)" % [M.mapa_id, M.jx, M.jy])
	ok(str(M.mapa.get("rotulo", "")) == "AYUNTAMIENTO · REGISTRO", "el interior lleva el rótulo «AYUNTAMIENTO · REGISTRO»")
	var func_: Dictionary = {}
	for o in M.mapa.get("objetos", []):
		if str(o.get("id", "")) == "funcionario_registro":
			func_ = o
	ok(not func_.is_empty() and str(func_.get("guion", "")) == "instancia", "hay un funcionario en la ventanilla")
	await foto("instancia_0_ayuntamiento")

# ---------------------------------------------------------------- sin cuenta: anónima

func _anonima() -> void:
	Partida.datos.erase("nube")
	var marca := dichos.size()
	M.cargar_mapa("ayuntamiento", 5, 3, "arriba")
	await cuadros(4)
	P.pulsar("aceptar")
	await cuadros(3)
	await pasar_textos()
	ok(dicho("me rellena la instancia", marca) and dicho("todo va por papeles", marca), "el funcionario ofrece la instancia")
	var formas_fuertes := false
	for f in Instancia.FRASES.values():
		for mal in [" er ", " pa ", " mu ", " to ", "pedil", "argo", "farta", "arcarde", " ar ", "usté ", "m'ha", "caío"]:
			if (" " + str(f) + " ").contains(mal):
				formas_fuertes = true
	ok(not formas_fuertes, "el funcionario habla en castúo ligero, sin las formas fuertes (fichas de personajes)")
	var t = arriba()
	ok(en_lista() and t.opciones == ["Rellenar instancia", "Otro día"], "con las opciones «Rellenar instancia» y «Otro día»")
	await elige("Otro día")
	await pasar_textos()
	ok(papel() == null and P.pila.is_empty() and S.llamadas.is_empty(), "«Otro día» no abre nada ni llama al servidor")
	var p = await a_la_ventanilla()
	ok(p != null, "«Rellenar instancia» abre el papel")
	if p == null:
		return
	ok(Instancia.TEXTOS["cabecera"] == "EXCMO. AYUNTAMIENTO DE BADAJOZ" and Instancia.TEXTOS["sub"] == "INSTANCIA GENERAL · Registro de entrada", "con la cabecera del Ayuntamiento")
	ok(p.anonima and p._nombre_firma() == "Anónimo" and not ids(p).has("casilla"), "sin partida guardada en internet va como «Anónimo», sin casilla")
	ok(ids(p).has("asunto:me_gusta") and ids(p).has("asunto:algo_falla") and ids(p).has("asunto:pido_algo") and ids(p).has("entregar") and ids(p).has("otro_dia"), "tres asuntos, «Entregar en ventanilla» y «Otro día»: %s" % str(ids(p)))
	ok(Instancia.TEXTOS["aviso"].contains("No pongas tu teléfono, correo ni dirección"), "avisa de no poner teléfono, correo ni dirección")
	await foto("instancia_1_papel")
	await zona(p, "entregar")
	ok(S.llamadas.is_empty() and p.fase == "papel" and p.nota_error != "", "vacía no se entrega y lo dice: «%s»" % p.nota_error)
	p.poner_texto("ab")
	await zona(p, "entregar")
	ok(S.llamadas.is_empty() and p.nota_error != "", "con dos letras tampoco")
	await zona(p, "asunto:algo_falla")
	ok(p.asunto == "algo_falla", "se elige el asunto «Algo falla»")
	var largo := ""
	while largo.length() < 620:
		largo += "En la posada me quedo atascado detrás de la mesa. "
	p.poner_texto(largo)
	ok(p._texto_escrito().length() == 500, "el campo no deja pasar de 500 letras (%d)" % p._texto_escrito().length())
	p.poner_texto("En la posada me quedo atascado detrás de la mesa y no puedo salir.")
	await foto("instancia_2_escrita")
	await zona(p, "entregar")
	ok(S.llamadas == ["pkh_instancia_entregar"] and p.fase == "registrada", "entregada: una llamada y el papel queda sellado")
	var fila: Dictionary = S.instancias[-1] if not S.instancias.is_empty() else {}
	ok(fila.get("firma") == null and fila.get("asunto") == "algo_falla" and fila.get("mapa") == "ayuntamiento" and str(fila.get("texto", "")).begins_with("En la posada"), "el servidor la tiene anónima, con su asunto, el sitio y el texto")
	ok(str(p.ultimo_envio.get("p_nombre", "x")) == "" and str(p.ultimo_envio.get("p_pin", "x")) == "", "anónima: no se manda nombre ni PIN")
	ok(p.ultimo_envio.keys().size() == 6, "solo viajan asunto, texto, mapa, sello y la firma: ningún dato más (%s)" % str(p.ultimo_envio.keys()))
	ok(p.fecha_sello != "" and ids(p) == ["vale"], "sello «REGISTRADO» con la fecha (%s) y solo queda «Vale»" % p.fecha_sello)
	await foto("instancia_3_registrada")
	marca = dichos.size()
	await zona(p, "vale")
	await pasar_textos()
	ok(dicho("Apuntao queda. Se lo paso al alcalde.", marca) and P.pila.is_empty(), "al cerrar, el funcionario dice «Apuntao queda. Se lo paso al alcalde.»")

# ---------------------------------------------------------------- con cuenta: firmada (o anónima si se marca)

func _firmada() -> void:
	Partida.datos["nube"] = {"nombre": "normal", "pin": "1111"}
	var p = await a_la_ventanilla()
	ok(p != null and not p.anonima and p._nombre_firma() == "normal" and ids(p).has("casilla"), "con partida en internet sale su nombre y la casilla de «Anónimo»")
	if p == null:
		return
	p.poner_texto("Me encanta el lince de fuego. Solicito poder pescar en el Guadiana.")
	var antes: int = S.llamadas.size()
	await zona(p, "entregar")
	var fila: Dictionary = S.instancias[-1]
	ok(S.llamadas.size() == antes + 1 and p.fase == "registrada" and fila["firma"] == "normal" and fila["asunto"] == "me_gusta", "firmada con la partida (no hace falta ser creador)")
	await zona(p, "vale")
	await pasar_textos()
	p = await a_la_ventanilla()
	await zona(p, "casilla")
	ok(p.anonima and p._nombre_firma() == "Anónimo", "marcando la casilla pasa a «Anónimo»")
	await zona(p, "asunto:pido_algo")
	p.poner_texto("Que se pueda cambiar el color de la ropa del personaje.")
	await zona(p, "entregar")
	fila = S.instancias[-1]
	ok(p.fase == "registrada" and fila["firma"] == null and fila["asunto"] == "pido_algo" and str(p.ultimo_envio["p_nombre"]) == "", "y se entrega sin nombre ni PIN aunque haya cuenta")
	await zona(p, "vale")
	await pasar_textos()

# ---------------------------------------------------------------- cupo, sin conexión y PIN

func _fallos() -> void:
	# Cupo: 5 al día por partida (ya lleva 1 firmada).
	for i in 4:
		S.instancia_entregar("normal", "1111", "me_gusta", "Relleno número %d" % i, "ayuntamiento", "")
	var p = await a_la_ventanilla()
	if p == null:
		ok(false, "no se abre el papel")
		return
	var texto := "Sexta instancia del día, a ver qué dice el funcionario."
	p.poner_texto(texto)
	var n: int = S.instancias.size()
	await zona(p, "entregar")
	ok(p.fase == "papel" and S.instancias.size() == n and p.nota_error == "Por hoy ya está bien de papeles, vuelva usted mañana.", "con el cupo lleno: «%s»" % p.nota_error)
	ok(p._texto_escrito() == texto, "y lo escrito no se pierde")
	await foto("instancia_4_cupo")
	# Sin conexión.
	S.cortado = true
	await zona(p, "casilla")
	await zona(p, "entregar")
	ok(p.fase == "papel" and p.nota_error.begins_with("Se me ha caído el sistema, vuelva usted luego") and p._texto_escrito() == texto, "sin internet: «%s», con el texto en su sitio" % p.nota_error)
	S.cortado = false
	await zona(p, "entregar")
	ok(p.fase == "registrada" and S.instancias.size() == n + 1 and S.instancias[-1]["firma"] == null, "al volver la conexión, la misma instancia se entrega (anónima)")
	await zona(p, "vale")
	await pasar_textos()
	# PIN equivocado guardado en el aparato.
	Partida.datos["nube"] = {"nombre": "normal", "pin": "0000"}
	p = await a_la_ventanilla()
	p.poner_texto("Con el PIN que no es.")
	n = S.instancias.size()
	await zona(p, "entregar")
	ok(p.fase == "papel" and S.instancias.size() == n and p.nota_error.contains("Anónimo"), "con un PIN que no cuadra no se registra y propone entregarla anónima")
	var marca := dichos.size()
	await zona(p, "otro_dia")
	await pasar_textos()
	ok(P.pila.is_empty() and dicho("de ocho a tres", marca), "«Otro día» cierra el papel y el funcionario se despide")
	# Teclado: Esc lo cierra.
	p = await a_la_ventanilla()
	p.entrada("cancelar")
	await cuadros(4)
	await pasar_textos()
	ok(P.pila.is_empty(), "con «cancelar» también se cierra")

# ---------------------------------------------------------------- el panel: pestaña «Jugadores»

func _pestana() -> void:
	# Una cuenta sin la marca no las ve: ni la función contesta ni hay panel.
	Partida.datos["nube"] = {"nombre": "normal", "pin": "1111"}
	Nube.creador = false
	var r0: Dictionary = await PanelBeta.instancias()
	var antes: int = S.llamadas.size()
	ok(r0["estado"] == "apagado" and r0["instancias"].is_empty(), "sin la marca de creador el juego no pide las instancias")
	Nube.creador = true  # aunque el aparato mintiera, el servidor dice que no
	var r1: Dictionary = await PanelBeta.instancias()
	ok(r1["estado"] == "no_creador" and r1["instancias"].is_empty(), "y si las pidiera, el servidor contesta «no_creador» y no da ninguna")
	# El creador.
	Partida.datos["nube"] = {"nombre": NOMBRE, "pin": PIN}
	var total: int = S.instancias.size()
	PanelBeta.abrir(P)
	await cuadros(6)
	var p = panel()
	ok(p != null and p.fase == "lista", "el creador abre el panel")
	if p == null:
		return
	ok(p.jug_nuevas == total and p.rotulo_pestana("jugadores") == "Jugadores · %d" % total, "la pestaña dice cuántas hay nuevas: «%s»" % p.rotulo_pestana("jugadores"))
	await zona(p, "pestana:jugadores")
	ok(p.pestana == "jugadores" and p.plan()["tarjetas"].size() == total, "«Jugadores» trae las %d instancias, una tarjeta cada una" % total)
	var primera: Dictionary = p.jug_lista[0]
	ok(primera["firma"] == "Anónimo" and primera["texto"].begins_with("Sexta instancia"), "la más nueva arriba; la anónima firma «Anónimo»")
	var firmas := {}
	for n in p.jug_lista:
		firmas[n["firma"]] = true
	ok(firmas.has("normal") and firmas.has("Anónimo"), "se ven las firmadas y las anónimas")
	ok(PanelBeta.CHAPAS_ASUNTO["me_gusta"] == "ME GUSTA" and PanelBeta.CHAPAS_ASUNTO["algo_falla"] == "ALGO FALLA" and PanelBeta.CHAPAS_ASUNTO["pido_algo"] == "PIDO ALGO" and PanelBeta.TEMA["chapa_me_gusta"] == PanelBeta.TEMA["oliva"] and PanelBeta.TEMA["chapa_algo_falla"] == PanelBeta.TEMA["teja"] and PanelBeta.TEMA["chapa_pido_algo"] == PanelBeta.TEMA["pizarra"], "chapas de asunto: oliva, teja y pizarra")
	ok(ids(p).has("leido:0") and ids(p).has("almac:0") and not ids(p).has("pasar"), "cada tarjeta nueva lleva «Leído» y «Mandar al Mac»; aquí no hay botón de pasar a todos")
	await foto("instancia_5_jugadores")
	antes = S.llamadas.size()
	await zona(p, "leido:0")
	ok(S.llamadas.size() == antes + 1 and S.llamadas[-1] == "pkh_panel_instancia_marcar" and p.jug_lista[0]["leida"] and p.jug_nuevas == total - 1, "«Leído» la marca en el servidor y baja la cuenta")
	ok(not ids(p).has("leido:0") and bool(p.plan()["tarjetas"][0]["apagada"]), "la leída queda apagada y sin botones")
	var notas_antes: int = S.notas.size()
	await zona(p, "almac:1")
	var nota: Dictionary = S.notas[-1] if S.notas.size() > notas_antes else {}
	ok(S.notas.size() == notas_antes + 1 and nota.get("tipo") == "instancia" and str(nota.get("texto", "")).begins_with("Instancia de un jugador (") and nota.get("decidido_por") == NOMBRE, "«Mandar al Mac» crea una nota de tipo «instancia» a nombre del creador")
	ok(p.jug_lista[1]["al_mac"] and p.jug_lista[1]["leida"] and p.jug_nuevas == total - 2, "y queda leída y marcada como mandada")
	await foto("instancia_6_marcadas")
	await zona(p, "pestana:notas")
	ok(p.pestana == "notas" and p.notas_lista.size() == 1 and PanelBeta.titulo_nota(p.notas_lista[0]).begins_with("Instancia"), "en «Tus notas» sale como una nota más: «%s»" % PanelBeta.titulo_nota(p.notas_lista[0]))
	await foto("instancia_7_tus_notas")
	await zona(p, "pestana:jugadores")
	S.cortado = true
	var j := -1
	for i in p.jug_lista.size():
		if not p.jug_lista[i]["leida"]:
			j = i
			break
	p._accion("leido:%d" % j)
	await cuadros(4)
	ok(p.fase == "aviso" and not p.jug_lista[j]["leida"], "sin conexión avisa y no la da por leída")
	S.cortado = false
	await zona(p, "cerrar_aviso")
	await zona(p, "volver")
	ok(panel() == null, "«Volver» cierra el panel")
