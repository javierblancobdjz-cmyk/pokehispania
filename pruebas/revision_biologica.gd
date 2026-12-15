extends Node
## Prueba de la REVISIÓN BIOLÓGICA (15-12, solo beta; D-POKEHISPANIA-REVISION-BIOLOGICA): formas extra de cinco familias, zonas de
## pesca sin galápagos ni martín pescador, barbo fuera de la charca, y textos de la salamandra, la Orejarroja y la procesionaria.
## Uso: godot --headless --path . -- --prueba=res://pruebas/revision_biologica.gd --guardado=<copia de la partida de humo>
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
	var A: Dictionary = Datos.alimanas

	# ---------------- 1. Las cinco familias de tres formas
	var familias := [["cuchareta", "saltacola", 5, "charquera", 10], ["corcinin", "corzuelo", 10, "ladracorzo", 22], ["branquilla", "salamandrin", 10, "fuegandra", 22], ["procesiona", "capullona", 8, "pinomota", 16], ["gusarron", "cornucapa", 12, "cornudin", 24]]
	var mal: Array = []
	for f in familias:
		for id in [f[0], f[1], f[3]]:
			if not A.has(id):
				mal.append("falta " + str(id))
		if not mal.is_empty():
			continue
		if str(A[f[0]]["evoluciona_a"]) != f[1] or int(A[f[0]]["nivel_evolucion"]) != f[2] or str(A[f[1]]["evoluciona_a"]) != f[3] or int(A[f[1]]["nivel_evolucion"]) != f[4] or str(A[f[3]]["evoluciona_a"]) != "":
			mal.append("cadena " + str(f[0]))
		if str(A[f[0]]["etapa"]) != "cría" or str(A[f[1]]["etapa"]) != "joven" or str(A[f[3]]["etapa"]) != "adulto":
			mal.append("etapas " + str(f[0]))
		if JSON.stringify(A[f[0]]["aprende"]) != JSON.stringify(A[f[1]]["aprende"]) or JSON.stringify(A[f[1]]["aprende"]) != JSON.stringify(A[f[3]]["aprende"]):
			mal.append("ataques " + str(f[0]))
		if str(A[f[0]]["tipo"]) != str(A[f[3]]["tipo"]) or str(A[f[1]]["tipo"]) != str(A[f[3]]["tipo"]) or str(A[f[0]]["nombre_latin"]) != str(A[f[3]]["nombre_latin"]):
			mal.append("tipo o especie " + str(f[0]))
		# cada forma es más fuerte que la anterior
		var suma := func(id): return int(A[id]["vida"]) + int(A[id]["ataque"]) + int(A[id]["defensa"]) + int(A[id]["velocidad"])
		if suma.call(f[0]) >= suma.call(f[1]) or suma.call(f[1]) >= suma.call(f[3]):
			mal.append("fuerza " + str(f[0]))
	ok(mal.is_empty() and Datos.orden_alimanas.size() == 64, "cinco familias de tres formas (rana, corzo, salamandra, procesionaria y ciervo volante): cadena, etapas, tipo y ataques compartidos; 64 alimañas %s" % str(mal))
	var nuevas := ["saltacola", "corcinin", "ladracorzo", "branquilla", "salamandrin", "capullona", "pinomota", "gusarron", "cornucapa"]
	mal = []
	var comp: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://datos/companera.json"))["especies"]
	for id in nuevas:
		if Arte.textura("alimanas/" + id) == null:
			mal.append(id + " sin dibujo")
		for campo in ["habitat", "comportamiento", "dato", "fuente"]:
			if str(A[id].get(campo, "")).length() < 20:
				mal.append("%s sin %s" % [id, campo])
		if not comp.has(id):
			mal.append(id + " sin gesto")
		for par in A[id]["aprende"]:
			if int(Datos.ataques[par["id"]]["potencia"]) >= 70 and int(par["nivel"]) < 16:
				mal.append(id + " ataque fuerte pronto")
	ok(mal.is_empty(), "las nueve formas nuevas tienen dibujo, ficha con fuente y gesto de compañera %s" % str(mal))

	# ---------------- 2. Crecen de verdad
	var r := Alimana.crear("cuchareta", 4)
	Alimana.ganar_exp(r, Alimana.exp_para_subir(4))
	var r2 := Alimana.crear("saltacola", 9)
	Alimana.ganar_exp(r2, Alimana.exp_para_subir(9))
	var p := Alimana.crear("procesiona", 7)
	Alimana.ganar_exp(p, Alimana.exp_para_subir(7))
	var g := Alimana.crear("cornucapa", 23)
	Alimana.ganar_exp(g, Alimana.exp_para_subir(23))
	ok(r["especie"] == "saltacola" and (r["ataques"] as Array).has("lenguetazo") and r2["especie"] == "charquera" and p["especie"] == "capullona" and g["especie"] == "cornudin", "Cuchareta se hace Saltacola al 5 (y aprende Lengüetazo), Saltacola Charquera al 10, Procesiona Capullona al 8 y Cornucapa Cornudín al 24")

	# ---------------- 3. Zonas
	var E: Dictionary = Datos.encuentros
	var pesca_mal: Array = []
	for z in ["badajoz_pesca", "vegas_pesca", "tajo_pesca", "jerte_pesca"]:
		for en in E[z]:
			if str(en["id"]) in ["galapozo", "orejarroja", "pescadin"]:
				pesca_mal.append("%s %s" % [z, en["id"]])
	var charca: Array = []
	for en in E["dehesa_charca"]:
		charca.append(str(en["id"]))
	var orillas := 0
	for z in ["badajoz_rio", "vegas_rio"]:
		for en in E[z]:
			if str(en["id"]) in ["galapozo", "orejarroja"]:
				orillas += 1
	ok(pesca_mal.is_empty() and not charca.has("barbillo") and charca.has("saltacola") and orillas >= 3, "con la caña ya no salen galápagos ni martín pescador; el barbo no sale en la charca de la dehesa; los galápagos siguen en las orillas %s %s" % [str(pesca_mal), str(charca)])
	var pasadas: Array = []
	var sin_sitio: Array = []
	var salen := {}
	for z in E:
		if typeof(E[z]) != TYPE_ARRAY:
			continue
		for en in E[z]:
			salen[str(en["id"])] = true
			var f: Dictionary = A[str(en["id"])]
			if str(f["evoluciona_a"]) != "" and int(en["nivel_max"]) >= int(f["nivel_evolucion"]):
				pasadas.append("%s@%s" % [en["id"], z])
	for f in familias:
		if not salen.has(f[0]):
			sin_sitio.append(f[0])
	ok(pasadas.is_empty() and sin_sitio.is_empty(), "ninguna forma sale por el campo pasada de su nivel de crecer, y la primera forma de cada familia se encuentra en algún sitio %s %s" % [str(pasadas), str(sin_sitio)])
	var parque: Array = []
	for en in E["parque"]:
		if not parque.has(str(en["id"])):
			parque.append(str(en["id"]))
	ok(parque.size() >= 1 and Datos.mapa("sierra_san_pedro").has("objetos"), "la zona del parque no se ha tocado: %s" % str(parque))

	# ---------------- 4. Textos
	var junto := ""
	for id in ["branquilla", "salamandrin", "fuegandra"]:
		for campo in ["habitat", "comportamiento", "dato", "fuente"]:
			junto += str(A[id][campo]).to_lower() + " "
		junto += str(comp[id]["frase"]).to_lower() + " "
	ok(not junto.contains("fuego") and not junto.contains("leyenda") and not junto.contains("llama") and not junto.contains("quema") and str(A["fuegandra"]["tipo"]) == "fuego" and str(A["fuegandra"]["habitat"]).contains("Umbrías húmedas") and str(A["fuegandra"]["comportamiento"]).contains("de noche") and str(A["fuegandra"]["comportamiento"]).contains("llueve"), "la salamandra y su familia son de tipo fuego, pero sus fichas no hablan de fuego ni de leyendas: umbrías húmedas, lluvia y noche")
	ok(str(A["orejarroja"]["dato"]).contains("ES INVASORA") and str(A["orejarroja"]["dato"]).contains("nunca la sueltes"), "la Orejarroja avisa de que es invasora y de que nunca se suelta")
	ok(str(A["capullona"]["dato"]).contains("tampoco se toca") and str(A["procesiona"]["dato"]).contains("No hay que tocarlas"), "la procesionaria avisa de sus pelos: no se toca")
	print("RESULTADO: %s (%d fallos)" % ["BIEN" if fallos == 0 else "MAL", fallos])
	get_tree().quit(1 if fallos > 0 else 0)
