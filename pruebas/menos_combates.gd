extends Node
## Prueba de MENOS COMBATES (15-12, solo beta; D-POKEHISPANIA-MENOS-COMBATES): como mucho un entrenador que reta al verte por mapa
## (los demás llevan un bocadillo y pelean solo si les hablas), hierba al 0,08 y revanchas que ya no preguntan al verte.
## Uso: godot --headless --path . -- --prueba=res://pruebas/menos_combates.gd --guardado=<copia de la partida de humo> [--cap=carpeta]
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


func _correr() -> void:
	await cuadros(5)
	P.pulsar("aceptar")  # Continuar
	await cuadros(5)
	M = P.mundo
	Datos._noche_forzada = 0
	M.sin_encuentros = 99999
	var B: Dictionary = Partida.datos["banderas"]

	# ---------------- 1. Como mucho un entrenador que rete al verte por mapa (2 o 3 en el laberinto), ninguno en pueblos
	var d := DirAccess.open("res://datos/mapas")
	var con_vista := 0
	var hablando := 0
	var mal: Array = []
	var jefes_con_reta := 0
	for f in d.get_files():
		if not f.ends_with(".json"):
			continue
		var id: String = f.get_basename()
		var mp: Dictionary = Datos.mapa(id)
		var aqui_vista := 0
		for o in mp.get("objetos", []):
			if str(o.get("guion", "")) != "combate":
				continue
			if int(o.get("vista", 0)) > 0:
				aqui_vista += 1
			if str(o.get("reta", "")) == "hablando":
				hablando += 1
				if str(o.get("entrada", "")) == "jefe" or int(o.get("vista", 0)) > 0:
					jefes_con_reta += 1
		con_vista += aqui_vista
		var tope: int = 3 if id.begins_with("laberinto_cerezos") else 1
		if aqui_vista > tope or (aqui_vista > 0 and (bool(mp.get("interior", false)) or mp.get("encuentros", {}).is_empty())):
			mal.append("%s %d" % [id, aqui_vista])
	ok(mal.is_empty() and con_vista == 25 and hablando == 23 and jefes_con_reta == 0, "un entrenador que reta al verte por mapa como mucho (3 en cada nivel del laberinto) y ninguno en pueblos: quedan %d, y %d pelean solo si les hablas %s" % [con_vista, hablando, str(mal)])
	ok(is_equal_approx(float(Datos.cfg("prob_encuentro", 0.0)), 0.08), "la hierba salta menos: 0,08 por paso (antes 0,14)")

	# ---------------- 2. El pescador de la charca (dehesa del norte): ya no llama; bocadillo; pelea si le hablas
	B.erase("vencido_pescador_charca")
	var fuerte: Dictionary = Alimana.crear("rabolumbre", 40)
	Partida.datos["equipo"] = [fuerte]
	await en("dehesa_norte", 17, 13, "derecha")
	var pes: Dictionary = {}
	for o in M.mapa["objetos"]:
		if str(o.get("id", "")) == "pescador_charca":
			pes = o
	await andar("derecha", 1)
	ok(aqui("dehesa_norte", 18, 13) and M.quien_me_ve() == null and el_combate() == null and P.pila.is_empty(), "pasando por delante del pescador de la charca (a dos casillas, donde antes te veía) no te para")
	ok(Revanchas.reta_hablando(M, pes) and Arte.textura("iconos/combate") != null, "lleva el bocadillo pequeño de combate")
	await foto("menos_1_bocadillo_reto")
	await andar("derecha", 1)
	var marca: int = vistos.size()
	await hablar("derecha")
	ok(el_combate() != null and str(el_combate().rival["especie"]) == "charquera", "hablándole, pelea como antes")
	var res: String = await combatir()
	await cerrar_todo()
	ok(res == "victoria" and Partida.bandera("vencido_pescador_charca") and not Revanchas.reta_hablando(M, pes), "y una vez vencido se le quita el bocadillo (%s)" % res)

	# ---------------- 3. El que queda con vista sigue retando al verte (el vaquero de los Llanos)
	B.erase("vencido_vaquero_llanos")
	B.erase("rev_vaquero_llanos")
	await en("llanos", 22, 13, "abajo")
	var vaq: Dictionary = {}
	for o in M.mapa["objetos"]:
		if str(o.get("id", "")) == "vaquero_llanos":
			vaq = o
	ok(is_same(M.quien_me_ve(), vaq) and not Revanchas.reta_hablando(M, vaq), "el vaquero de los Llanos (el único del mapa) sí te ve a dos casillas")

	# ---------------- 4. Revanchas: ya no preguntan al verte; solo el bocadillo, y se ofrece al hablar
	Partida.poner_bandera("vencido_vaquero_llanos")
	Revanchas.apuntar(M)
	Tiempo.pasar(Revanchas.pasos_de_espera() + 5)
	var llama = Revanchas.quien_llama(M)
	var pregunto: bool = await Revanchas.al_pisar(M)
	ok(Revanchas.lista(M, vaq) and is_same(llama, vaq) and not pregunto and P.pila.is_empty(), "con la revancha lista y delante de él, ya no pregunta al verte")
	await foto("menos_2_bocadillo_revancha")
	await en("llanos", 22, 14, "abajo")
	marca = vistos.size()
	await hablar("abajo")
	var ofrece: bool = con_opciones()
	if ofrece:
		await elige(1)
		await pasar_textos()
	await cerrar_todo()
	ok(ofrece, "al hablarle, ofrece la revancha (y se puede decir que no)")
	B.erase("vencido_vaquero_llanos")
	B.erase("rev_vaquero_llanos")
	M.sin_encuentros = 0
	Datos._noche_forzada = -1
	print("RESULTADO: %s (%d fallos)" % ["BIEN" if fallos == 0 else "MAL", fallos])
	get_tree().quit(1 if fallos > 0 else 0)
