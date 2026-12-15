extends Node
## Prueba de «Qué hay y qué falta» (Modo creador > Decidir y corregir, codigo/obras.gd).
## NO toca la red: usa el servidor simulado de pruebas/panel_beta.gd, con la lógica de
## supabase/20261214172758_pkh_obras_lista.sql. Parte de una partida con equipo (la que deja humo.gd).
## Uso: godot --headless --path . -- --prueba=res://pruebas/obras.gd --guardado=<copia de la partida de humo>
## Con ventana y --cap=<carpeta> deja capturas (móvil: --resolution 540x1170 y --tactil=1).

const MenuPausa = preload("res://codigo/menu.gd")  ## el menú de pausa: lleva «opciones» y «sel» como un diálogo
const PB = preload("res://pruebas/panel_beta.gd")
const PanelBeta = preload("res://codigo/panel_beta.gd")
const Obras = preload("res://codigo/obras.gd")
const Creador = preload("res://codigo/creador.gd")
const Dialogo = preload("res://codigo/dialogo.gd")

const NOMBRE := "probeta"
const PIN := "4821"

var P
var M
var S
var fallos := 0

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
	return (t is Dialogo or t is MenuPausa) and not t.opciones.is_empty() and t._ultima()

func pasar_textos() -> void:
	for i in 100:
		var t = arriba()
		if t == null or not ((t is Dialogo or t is MenuPausa)) or en_lista():
			return
		P.pulsar("aceptar")
		await cuadros()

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
			P.pulsar("aceptar")
			await cuadros(5)
			return true
	return false

func pantalla() -> Variant:
	var t = arriba()
	return t if t != null and t.get_script() == Obras else null

func zona(p, id: String) -> bool:
	var r: bool = p.pulsar_zona(id)
	await cuadros(4)
	return r

func alta(id: String, titulo: String, resumen: String, estado: String, motivo: String, pedido, desde: String) -> void:
	S.obras.append({"id": id, "titulo": titulo, "resumen": resumen, "estado": estado, "motivo": motivo, "pedido_en": pedido, "estado_desde": desde, "actualizado": "2026-12-14T17:05:00+00:00"})

func _correr() -> void:
	await cuadros(6)
	P.pulsar("aceptar")
	await cuadros()
	await pasar_textos()
	await cuadros(4)
	ok(P.pila.is_empty() and M.visible, "partida cargada, en el mundo")
	var nube_antes = Partida.datos.get("nube")
	S = PB.Servidor.new()
	S.cuenta(NOMBRE, PIN, true)
	S.cuenta("normal", "1111", false)
	alta("lab", "Laboratorio de combates", "Peleas de prueba", "para_todos", "", "2026-12-13T10:00:00+00:00", "2026-12-14T10:57:00+00:00")
	alta("casas", "Casas de Cáceres con misiones", "", "para_todos", "", null, "2026-12-14T10:57:00+00:00")
	alta("panel", "Panel de la beta", "Vale / A corregir y pasar a todos", "en_beta", "", "2026-12-13T22:00:00+00:00", "2026-12-14T08:00:00+00:00")
	alta("mal", "«Esto está mal» y Tus notas", "Foto + nota al Mac", "en_beta", "", "2026-12-13T22:00:00+00:00", "2026-12-14T09:00:00+00:00")
	alta("inst", "Instancia del Ayuntamiento", "Comentarios de jugadores", "en_marcha", "", "2026-12-14T15:50:00+00:00", "2026-12-14T16:30:00+00:00")
	alta("pescar", "Pescar con la caña", "Alimañas del agua en las orillas", "pedido", "", "2026-12-14T12:00:00+00:00", "2026-12-14T12:00:00+00:00")
	alta("noche", "Día y noche", "De noche salen búho, gineta y erizo", "pedido", "", null, "2026-12-14T12:10:00+00:00")
	alta("bici", "Bicicleta", "La tercera velocidad", "parado", "Falta que digas dónde se consigue la bici.", "2026-12-14T12:00:00+00:00", "2026-12-14T16:00:00+00:00")
	S.obras.append({"id": "rara", "titulo": "Fila con un estado que no existe", "resumen": "", "estado": "inventado", "motivo": "", "pedido_en": null, "estado_desde": "2026-12-14T16:00:00+00:00", "actualizado": "2026-12-14T16:00:00+00:00"})
	PanelBeta.servidor = S.llamar
	PanelBeta.desfase_min = 60
	# Sin la marca: ni opción ni llamadas.
	Nube.creador = false
	Partida.datos["nube"] = {"nombre": "normal", "pin": "1111"}
	P.abrir_menu()
	await cuadros(4)
	ok(not opciones().has("Creador"), "sin la marca, el menú no tiene «Creador»")
	P.pulsar("cancelar")
	await cuadros(3)
	await Obras.abrir(P)
	var r0: Dictionary = await Obras.pedir()
	ok(pantalla() == null and r0["estado"] == "apagado" and S.llamadas.is_empty(), "sin la marca no se abre ni se llama al servidor (%d llamadas)" % S.llamadas.size())
	Nube.creador = true
	var r1: Dictionary = await Obras.pedir()
	ok(r1["estado"] == "no_creador" and r1["obras"].is_empty(), "y aunque el aparato mintiera, el servidor contesta «no_creador»")
	# Con la marca.
	Creador.preparar()
	Partida.datos["nube"] = {"nombre": NOMBRE, "pin": PIN}
	var filas: Array = Creador.filas_menu(P)
	var mia := {}
	for f in filas:
		if str(f["id"]) == "obras":
			mia = f
	ok(not mia.is_empty() and mia["bloque"] == "Decidir y corregir" and mia["titulo"] == "Qué hay y qué falta" and str(mia["ayuda"]).begins_with("Todo lo que has pedido y en qué punto está"), "el modo creador la tiene en «Decidir y corregir», con su ayuda")
	P.abrir_menu()
	await cuadros(4)
	await elige("Creador")
	ok(opciones().has("Qué hay y qué falta"), "sale en el menú del creador")
	var antes: int = S.llamadas.size()
	await elige("Qué hay y qué falta")
	await cuadros(4)
	var p = pantalla()
	ok(p != null and p.fase == "lista" and S.llamadas.size() == antes + 1 and S.llamadas[-1] == "pkh_panel_obras", "se abre con una sola llamada a pkh_panel_obras")
	if p == null:
		print("RESULTADO: MAL (%d fallos)" % fallos)
		get_tree().quit(1)
		return
	ok(p.obras.size() == 8, "trae las 8 filas buenas y deja fuera la de estado desconocido (%d)" % p.obras.size())
	var n: Dictionary = Obras.cuenta(p.obras)
	ok(n["para_todos"] == 2 and n["en_beta"] == 2 and n["en_marcha"] == 1 and n["pedido"] == 2 and n["parado"] == 1, "recuentos: 2 para todos, 2 en tu beta, 1 en marcha, 2 pedido y 1 parado")
	ok(p.texto_al_dia() == "Puesto al día por el Mac · 14-12 18:05", "«%s»" % p.texto_al_dia())
	var orden: Array = []
	for b in p.bloques():
		orden.append(b["estado"])
	ok(orden == ["parado", "en_beta", "en_marcha", "pedido", "para_todos"], "bloques en orden: parado, en tu beta, en marcha, pedido, para todos")
	ok(Obras.BLOQUE["en_beta"] == "EN TU BETA · FALTA TU «VALE»" and Obras.BLOQUE["pedido"] == "PEDIDO · SIN EMPEZAR", "con los títulos de bloque de la maqueta")
	var bl: Array = p.bloques()
	ok(Obras.linea(bl[0]["filas"][0]) == "Falta que digas dónde se consigue la bici.", "la parada dice el motivo")
	ok(Obras.linea(bl[1]["filas"][0]) == "Foto + nota al Mac · desde 14-12" and bl[1]["filas"][0]["id"] == "mal", "en tu beta: la más reciente arriba, con «desde»: «%s»" % Obras.linea(bl[1]["filas"][0]))
	ok(Obras.linea(bl[2]["filas"][0]) == "Comentarios de jugadores · pedido 14-12 16:50", "en marcha: con cuándo se pidió: «%s»" % Obras.linea(bl[2]["filas"][0]))
	ok(Obras.linea(bl[4]["filas"][1]) == "Para todos desde 14-12" or Obras.linea(bl[4]["filas"][0]) == "Para todos desde 14-12", "para todos sin resumen: «Para todos desde 14-12»")
	ok(Obras.color_estado("para_todos") == PanelBeta.TEMA["oliva"] and Obras.color_estado("en_beta") == PanelBeta.TEMA["amarillo"] and Obras.color_estado("en_marcha") == PanelBeta.TEMA["pizarra"] and Obras.color_estado("parado") == PanelBeta.TEMA["teja"], "chapas: oliva, amarillo, pizarra y teja")
	await foto("obras_1_lista")
	# Filtros.
	await zona(p, "filtro:en_beta")
	ok(p.filtro == "en_beta" and p.bloques().size() == 1 and p.bloques()[0]["filas"].size() == 2, "tocar «EN TU BETA» deja solo esas dos")
	await foto("obras_2_filtro")
	await zona(p, "filtro:pedido")
	ok(p.filtro == "pedido" and p.bloques()[0]["estado"] == "pedido", "tocar otro recuadro cambia el filtro")
	await zona(p, "filtro:pedido")
	ok(p.filtro == "" and p.bloques().size() == 5, "tocarlo otra vez quita el filtro")
	# Se desplaza.
	p.zona_forzada = Rect2(0, 0, 960, 520)
	p.entrada("abajo")
	await cuadros(2)
	ok(p.desplazo > 0.0, "la lista se corre cuando no cabe")
	p.zona_forzada = Rect2()
	p.desplazo = 0.0
	# Sin conexión.
	await zona(p, "volver")
	ok(pantalla() == null, "«Volver» la cierra")
	S.cortado = true
	Obras.abrir(P)
	await cuadros(6)
	p = pantalla()
	ok(p != null and p.fase == "error", "sin conexión lo dice en un cuadro")
	S.cortado = false
	await zona(p, "reintentar")
	ok(p.fase == "lista" and p.obras.size() == 8, "«Reintentar» la trae")
	await zona(p, "volver")
	for i in 6:
		if P.pila.is_empty():
			break
		P.pulsar("cancelar")
		await cuadros(3)
	PanelBeta.servidor = Callable()
	PanelBeta.desfase_min = PanelBeta.NADA
	Nube.creador = false
	if nube_antes == null:
		Partida.datos.erase("nube")
	else:
		Partida.datos["nube"] = nube_antes
	print("RESULTADO: %s (%d fallos)" % ["BIEN" if fallos == 0 else "MAL", fallos])
	get_tree().quit(0 if fallos == 0 else 1)
