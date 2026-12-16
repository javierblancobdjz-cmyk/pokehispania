extends Node
## La zapatería de Jorge (Javier, 16-12): una partida nueva empieza sin zapatillas; la Profesora Encina, al darte la
## alimaña, te manda a la zapatería de Jorge (Plaza de los Vecinos, entre tu casa y la espartería); se entra por la
## puerta, Jorge te las pone y sales al trote; luego Encina da la misión de la Dra. Blanco. Quien ya las tenía no
## recibe la misión. La Fermina ya no está. Con --cap=<carpeta> deja fotos.
const Ficha = preload("res://codigo/ficha_mision.gd")
var P
var M
var fallos := 0
var dicho: Array = []

func ok(c: bool, t: String) -> void:
	print("OK   " if c else "FALLO ", t)
	if not c: fallos += 1
func cuadros(n: int = 4) -> void:
	for i in n: await get_tree().process_frame
func arriba():
	return P.pila.back() if not P.pila.is_empty() else null
func foto(nombre: String) -> void:
	if not Partida.args.has("cap"): return
	M.rotulo_t = 0.0
	await cuadros(8)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(str(Partida.args["cap"]).path_join(nombre + ".png"))
## Lee todo lo que salga; con «fotos» saca una foto de la primera caja que contenga ese trozo de texto.
func lee(fotos: Dictionary = {}) -> void:
	for i in 400:
		if P.pila.is_empty():
			await cuadros(3)
			if P.pila.is_empty(): return
		var d = arriba()
		var txt := ""
		if d != null and d.get("paginas") != null and not d.paginas.is_empty():
			txt = str(d.paginas[d.i])
			dicho.append(txt)
		for k in fotos.keys():
			if txt.contains(k):
				await cuadros(30)  # que se escriba entero
				await foto(fotos[k]); fotos.erase(k); break
		P.pulsar("aceptar")
		await cuadros(2)
func objeto(id: String) -> Dictionary:
	for o in M.mapa["objetos"]:
		if str(o.get("id", "")) == id: return o
	return {}
func pasa(d: String) -> void:
	M.mover(d)
	for i in 400:
		await get_tree().process_frame
		if i > 12 and not M.moviendo and not M.bloqueado and M._fundido <= 0.0: break
func dijo(trozo: String) -> bool:
	return dicho.any(func(s): return str(s).contains(trozo))

func _ready() -> void:
	P = get_tree().current_scene
	_correr()

func _correr() -> void:
	await cuadros(8)
	for i in 60:
		if P.mundo.visible and P.pila.is_empty(): break
		if not P.pila.is_empty(): P.pulsar("aceptar")
		await cuadros(2)
	M = P.mundo
	M.sin_escena = true
	Partida.nueva()
	ok(not Partida.tiene_calzado(), "partida nueva: sin zapatillas")
	# 1. La Profesora Encina da la alimaña y te manda a Jorge
	M.cargar_mapa("laboratorio", 4, 3, "arriba"); await cuadros(3)
	M._guion_inicial({"especie": "raposin"})
	await lee({"zapatería de Jorge": "1_encina_te_manda"})
	ok(Partida.bandera("inicial_elegido"), "alimaña elegida")
	ok(Misiones.estado("las_zapatillas_de_jorge") == "activa", "Encina da «Las zapatillas de Jorge»")
	ok(Misiones.estado("cuaderno_dra_blanco") == "", "la de la Dra. Blanco espera a las zapatillas")
	ok(dijo("zapatería de Jorge"), "Encina dice dónde está la zapatería")
	# 2. La tienda se ve en el barrio y se entra por su puerta
	M.cargar_mapa("badajoz", 57, 22, "arriba"); await cuadros(3)
	await foto("2_barrio_con_la_zapateria")
	await pasa("arriba")
	await pasa("arriba")
	ok(M.mapa_id == "zapateria_jorge", "por la puerta del toldo se entra en la zapatería (%s %d,%d)" % [M.mapa_id, M.jx, M.jy])
	await foto("3_zapateria_por_dentro")
	# 3. Jorge te las pone
	var j := objeto("jorge")
	ok(not j.is_empty(), "Jorge está dentro")
	ok(Misiones.marca(j) == "!", "Jorge lleva el «!» de la misión")
	M.cargar_mapa("zapateria_jorge", 4, 3, "arriba"); await cuadros(3)
	M._guion_de_siempre(objeto("jorge"))
	await lee({"Un 38": "4_jorge_te_las_pone"})
	ok(Partida.cuantos("zapatillas") == 1 and Partida.tiene_calzado(), "tienes las zapatillas")
	ok(bool(Partida.datos.get("corriendo", false)) and M.modo_de_ir() == "trote", "sales con ellas puestas, al trote")
	ok(Partida.bandera("zapatillas_regaladas") and Misiones.estado("las_zapatillas_de_jorge") == "hecha", "misión cumplida")
	dicho.clear()
	M._guion_de_siempre(objeto("jorge")); await lee()
	ok(dijo("te las coso") and Partida.cuantos("zapatillas") == 1, "después Jorge solo charla y no da otras")
	# 4. Vuelta con Encina: la misión de la Dra. Blanco
	M.cargar_mapa("laboratorio", 4, 3, "arriba"); await cuadros(3)
	M._guion_de_siempre({"id": "profesora", "guion": "profesora", "nombre": "la Profesora Encina"}); await lee()
	ok(Misiones.estado("cuaderno_dra_blanco") == "activa", "de vuelta, Encina da «El cuaderno de la Dra. Blanco»")
	# 5. Quien ya tenía las zapatillas (de la Fermina) no recibe la misión
	Partida.nueva()
	Partida.datos["objetos"]["zapatillas"] = 1
	Partida.poner_bandera("zapatillas_regaladas")
	M.cargar_mapa("laboratorio", 4, 3, "arriba"); await cuadros(3)
	M._guion_inicial({"especie": "raposin"}); await lee()
	ok(Misiones.estado("las_zapatillas_de_jorge") == "" and Misiones.estado("cuaderno_dra_blanco") == "activa", "con zapatillas de antes, Encina va directa a la Dra. Blanco")
	# 6. La Fermina ya no está y la Juani manda a Jorge
	M.cargar_mapa("badajoz", 57, 22, "arriba"); await cuadros(3)
	ok(objeto("vecina_zapatillas").is_empty(), "la Fermina ya no está")
	var juani := false
	for o in M.mapa["objetos"]:
		if str(o.get("id", "")) == "juani_san_juan" and str(o.get("si_no_bandera", "")) != "":
			juani = str(o["texto"]).contains("Jorge")
	ok(juani, "la Juani manda a la zapatería de Jorge")
	print("RESULTADO: %s (%d fallos)" % ["BIEN" if fallos == 0 else "MAL", fallos])
	get_tree().quit()
