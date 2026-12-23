class_name Hud
extends CanvasLayer
## Interfaz de los mapas: estado de Mika (sus ojos, vida, sed con sus tramos y Humanidad),
## habilidades con su recarga, filos y mejoras, y el ojo de la alerta. Las piezas, en adornos.gd.
## También muestra la elección de mejora (con el juego en pausa), el Frenesí y la caída de Mika.

const COLOR_TEXTO := Paleta.BLANCO_HUESO
const COLOR_TENUE := Adornos.TENUE
const COLOR_VIDA := Paleta.CALMA
const COLOR_SED := Paleta.ROJO
const COLOR_SOSPECHA := Paleta.AMBAR
const COLOR_ALARMA := Paleta.ROJO
const MARGEN := 24.0
const OJOS := preload("res://arte/interfaz/mika_ojos.png")
const OJOS_SED := preload("res://arte/interfaz/mika_ojos_sed.png")
const LARGO_ESPADA := 270.0
const VELOCIDAD_RASTRO := 0.45 # fracción de barra por segundo que se borra tras un golpe
const LADO_HABILIDAD := 52.0

var mapa: Mapa
var mika: Mika
var _tiempo := 0.0
var _caida := -1.0 # s desde que cayó Mika; < 0 si sigue en pie
var _eleccion: Control = null
## Voz del otro Yuu en el Frenesí (del guion): la frase y los segundos que le quedan.
var voz_frenesi := ""
var _voz_restante := 0.0
var _sin_control_antes := false
var _respiro_antes := false
var _vida_vista := 1.0 # la barra de vida alcanza a la de verdad poco a poco
var _sed_vista := 0.0
var _jefe_visto := 1.0
var _desde_alerta := 9.0 # s desde que cambió el estado de alerta
var _alerta_antes := ""

@onready var lienzo: Control = $Lienzo


func iniciar(p_mapa: Mapa) -> void:
	mapa = p_mapa
	mika = mapa.mika
	mika.mejora_pendiente.connect(_mostrar_eleccion)
	mika.derrotada.connect(func() -> void: _caida = 0.0)
	lienzo.draw.connect(_dibujar)
	_vida_vista = float(mika.vida) / mika.vida_max
	_sed_vista = float(mika.sed) / Config.SED_MAX


func _process(delta: float) -> void:
	_tiempo += delta
	_desde_alerta += delta
	if mika:
		var vida := float(mika.vida) / mika.vida_max
		_vida_vista = maxf(vida, move_toward(_vida_vista, vida, delta * VELOCIDAD_RASTRO))
		_sed_vista = lerpf(_sed_vista, float(mika.sed) / Config.SED_MAX, minf(1.0, delta * 8.0))
		if mapa.jefe_combate:
			_jefe_visto = move_toward(_jefe_visto, float(mapa.jefe_combate.vida) / mapa.jefe_combate._p.VIDA, delta * VELOCIDAD_RASTRO * 0.6)
	_actualizar_voz(delta)
	if _caida >= 0.0:
		_caida += delta
	lienzo.queue_redraw()


# --- Elección de mejora de sangre ---

func _mostrar_eleccion(opciones: Array[String]) -> void:
	var centro := CenterContainer.new()
	centro.set_anchors_preset(Control.PRESET_FULL_RECT)
	var velo := ColorRect.new()
	velo.color = Color(0.03, 0.0, 0.01, 0.6)
	velo.set_anchors_preset(Control.PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	var estilo: StyleBoxFlat = ThemeDB.get_project_theme().get_stylebox("panel", "PanelContainer").duplicate()
	estilo.shadow_color = COLOR_SED
	panel.add_theme_stylebox_override("panel", estilo)
	var caja := VBoxContainer.new()
	caja.add_theme_constant_override("separation", 20)
	var titulo := Label.new()
	titulo.text = "Bebiste sangre humana. Elige una mejora:"
	titulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	titulo.add_theme_font_override("font", Adornos.TITULOS)
	titulo.add_theme_font_size_override("font_size", 27)
	caja.add_child(titulo)
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 16)
	for id in opciones:
		var boton := Button.new()
		boton.text = "%s\n%s" % [Mejoras.nombre(id), Mejoras.descripcion(id)]
		boton.custom_minimum_size = Vector2(270, 104)
		boton.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		boton.pressed.connect(_elegir.bind(id))
		fila.add_child(boton)
	caja.add_child(fila)
	panel.add_child(caja)
	centro.add_child(panel)
	velo.add_child(centro)
	add_child(velo)
	_eleccion = velo
	get_tree().paused = true
	fila.get_child(0).grab_focus()


func _elegir(id: String) -> void:
	mika.elegir_mejora(id)
	_eleccion.queue_free()
	_eleccion = null
	get_tree().paused = false


# --- Dibujo ---

func _dibujar() -> void:
	if mika == null:
		return
	var charla := mapa.get_node_or_null("DialogoJefe") as Dialogo
	if charla and not charla.acabado:
		return # la escena con el jefe tapa el mapa: sin HUD detrás de los retratos
	var tam := lienzo.size
	if mika.sin_control():
		_dibujar_frenesi(tam)
	_dibujar_voz(tam)
	_dibujar_vida_del_jefe(tam)
	_dibujar_avisos(tam)
	_dibujar_estado()
	if not mapa.prueba_de_la_sed:
		_dibujar_habilidades(tam)
	_dibujar_sangre_y_filos(tam)
	_dibujar_alerta(tam)
	if _caida >= 0.0:
		_dibujar_caida(tam)


## Arriba a la izquierda: los ojos de Mika en una viñeta (se le ponen rojos con la sed), la vida
## como la hoja de su espada, la sed como la sangre que escurre debajo y la Humanidad en palotes.
func _dibujar_estado() -> void:
	var sediento := mika.sed >= mika.tramo_lento
	var r := Rect2(MARGEN - 6, MARGEN - 8, 196, 78)
	Adornos.vineta(lienzo, r, COLOR_SED if sediento else Color(Adornos.TINTA, 0.9), Adornos.TINTA, Color.TRANSPARENT)
	var p := Adornos.esquinas(r)
	var uv := PackedVector2Array()
	for q in p:
		uv.append((q - r.position) / r.size)
	var gris := Color(0.45, 0.45, 0.5) if mika.caida else Color.WHITE
	lienzo.draw_polygon(p, PackedColorArray([gris]), uv, OJOS)
	# De azules a rojos entre la mitad del tramo estable y el Frenesí; cerca del final, parpadean.
	var rojo := smoothstep(float(Config.SED_TRAMO_REGENERA + 15), float(mika.tramo_lento), _sed_vista * Config.SED_MAX)
	if mika.sed >= Config.SED_TRAMO_FRENESI - 10:
		rojo = 0.75 + 0.25 * sin(_tiempo * 9.0)
	if rojo > 0.0 and not mika.caida:
		lienzo.draw_polygon(p, PackedColorArray([Color(1, 1, 1, rojo)]), uv, OJOS_SED)
	Adornos.vineta(lienzo, r, Color.TRANSPARENT, Color.TRANSPARENT, COLOR_TEXTO, 3.5)

	var x := r.end.x + 34.0
	var y := MARGEN + 2.0
	var temblor := Vector2(randf_range(-2, 2), randf_range(-2, 2)) if _vida_vista > float(mika.vida) / mika.vida_max + 0.01 else Vector2.ZERO
	Adornos.espada_vida(lienzo, Vector2(x, y) + temblor, LARGO_ESPADA, 17, float(mika.vida) / mika.vida_max, _vida_vista)
	Adornos.texto(lienzo, Vector2(x + LARGO_ESPADA + 12, y + 16), "%d/%d" % [mika.vida, mika.vida_max], 15, COLOR_TEXTO, HORIZONTAL_ALIGNMENT_LEFT, -1, Adornos.NEGRITA)
	y += 28
	var muescas := []
	for m in [Config.SED_TRAMO_REGENERA + 1, mika.tramo_lento, Config.SED_TRAMO_FRENESI]:
		muescas.append(float(m) / Config.SED_MAX)
	Adornos.chorro_sed(lienzo, Vector2(x, y), LARGO_ESPADA - 24, 9, _sed_vista, muescas, _tiempo, sediento)
	Adornos.texto(lienzo, Vector2(x + LARGO_ESPADA - 12, y + 11), "%d" % mika.sed, 14, COLOR_SED.lightened(0.25), HORIZONTAL_ALIGNMENT_LEFT, -1, Adornos.NEGRITA)
	y += 34
	Adornos.texto(lienzo, Vector2(x - 14, y), _tramo_sed(), 14, COLOR_TEXTO if not sediento else COLOR_SED.lightened(0.3), HORIZONTAL_ALIGNMENT_LEFT, -1, Adornos.NEGRITA)
	Adornos.texto(lienzo, Vector2(x + 104, y), "Humanidad", 14, COLOR_TENUE)
	Adornos.palotes(lienzo, Vector2(x + 190, y - 14), Config.HUMANIDAD_INICIAL, mika.humanidad, 18)


## Abajo a la derecha, una viñeta por habilidad con su tecla. La tinta sube mientras se recupera.
## Con controles táctiles van debajo de los ojos, porque los botones ocupan esa esquina.
func _dibujar_habilidades(tam: Vector2) -> void:
	var espada := mika.espada_activa()
	var lista := [ # icono, acción, fracción lista, ¿se puede usar?, ¿activa?, número, color
		["impulso", "impulso", 1.0 - maxf(0.0, mika._enfriamiento_impulso) / Config.IMPULSO_ENFRIAMIENTO, true, mika.esta_impulsando(), "", COLOR_TEXTO],
		["vial", "vial", 1.0, mika.viales > 0, false, str(mika.viales), Paleta.TURQUESA],
		["ojo", "sentidos", 1.0 - maxf(0.0, mika._enfriamiento_sentidos) / Config.SENTIDOS_ENFRIAMIENTO, mika.sed < mika.tramo_lento, mika.revelando(), "", COLOR_TEXTO],
		["espada", "espada", 1.0, espada or mika.vida > mika.coste_espada(), espada, "%.0f s" % mika._espada_restante if espada else "−%d" % mika.coste_espada(), COLOR_SED],
	]
	var tactil := ControlesTactiles.hacen_falta()
	var paso := LADO_HABILIDAD + 18.0
	var e := Vector2(MARGEN - 4, MARGEN + 96) if tactil else Vector2(tam.x - MARGEN - paso * lista.size() + 12.0, tam.y - MARGEN - LADO_HABILIDAD - 14.0)
	for i in lista.size():
		_habilidad(e + Vector2(i * paso, -4.0 if i % 2 else 0.0), lista[i], tactil)


func _habilidad(e: Vector2, h: Array, tactil: bool) -> void:
	var r := Rect2(e, Vector2(LADO_HABILIDAD, LADO_HABILIDAD))
	var fraccion: float = clampf(h[2], 0.0, 1.0)
	var lista: bool = h[3] and fraccion >= 1.0
	var activa: bool = h[4]
	var icono: Color = h[6] if lista else Color(COLOR_TENUE, 0.7)
	Adornos.vineta(lienzo, r, Color.TRANSPARENT, h[6] if activa else Color(Adornos.TINTA, 0.92), Color.TRANSPARENT)
	if activa:
		icono = Adornos.TINTA
	elif fraccion < 1.0:
		var alto := LADO_HABILIDAD * fraccion
		var p := Adornos.esquinas(r)
		var t := 1.0 - fraccion
		lienzo.draw_colored_polygon(PackedVector2Array([p[0].lerp(p[3], t), p[1].lerp(p[2], t), p[2], p[3]]), Color(h[6], 0.28)) if alto > 1.0 else null
	Adornos.vineta(lienzo, r, Color.TRANSPARENT, Color.TRANSPARENT, h[6] if lista or activa else Color(COLOR_TENUE, 0.6), 3.0 if lista else 2.0)
	Adornos.icono(lienzo, h[0], r.get_center(), 14.0, icono)
	if h[5] != "":
		Adornos.texto(lienzo, Vector2(r.end.x - 26, r.position.y + 6), h[5], 14, COLOR_TEXTO if h[3] else COLOR_TENUE, HORIZONTAL_ALIGNMENT_CENTER, 40, Adornos.NEGRITA)
	if tactil:
		return
	# La tecla, en una cartela blanca como las de narración.
	var tecla := Opciones.nombre_tecla(h[1])
	var ancho := maxf(20.0, Adornos.NEGRITA.get_string_size(tecla, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x + 10.0)
	var caja := Rect2(r.position.x - 5, r.end.y - 9, ancho, 18)
	lienzo.draw_rect(caja, COLOR_TEXTO if lista or activa else COLOR_TENUE)
	lienzo.draw_string(Adornos.NEGRITA, caja.position + Vector2(0, 14), tecla, HORIZONTAL_ALIGNMENT_CENTER, ancho, 14, Adornos.TINTA)


## Abajo a la izquierda: los filos de la espada y las mejoras de sangre.
func _dibujar_sangre_y_filos(tam: Vector2) -> void:
	var y := tam.y - MARGEN
	for grupo in [["sangre", mika.mejoras.map(func(id): return Mejoras.nombre(id)), COLOR_SED.lightened(0.25)], ["espada", mika.filos.map(func(id): return Filos.nombre(id)), COLOR_TEXTO]]:
		if grupo[1].is_empty():
			continue
		Adornos.icono(lienzo, grupo[0], Vector2(MARGEN + 8, y - 6), 9, grupo[2])
		Adornos.texto(lienzo, Vector2(MARGEN + 24, y), " · ".join(grupo[1]), 17, grupo[2])
		y -= 26


## Arriba a la derecha, como se rotula en un manga: callado si está oculto, una cartela ámbar si
## sospechan y un grito en rojo si suena la alarma.
func _dibujar_alerta(tam: Vector2) -> void:
	var estado := _estado_alerta()
	if estado[0] != _alerta_antes:
		_alerta_antes = estado[0]
		_desde_alerta = 0.0
	var alarma: bool = estado[0] == "ALARMA"
	var sospecha: bool = estado[0] == "SOSPECHA"
	var golpe := maxf(0.0, 1.0 - _desde_alerta * 4.0) # entra de golpe al cambiar
	var letra := 36 if alarma else (30 if sospecha else 25)
	var ancho := Adornos.TITULOS.get_string_size(estado[0], HORIZONTAL_ALIGNMENT_LEFT, -1, letra).x
	var icono: String = {"ALARMA": "ojo", "SOSPECHA": "ojo_medio", "OCULTO": "ojo_cerrado"}.get(estado[0], "sangre")
	var r := Rect2(tam.x - MARGEN - ancho - 66, MARGEN - 6, ancho + 62, 44)
	var c := r.get_center()
	var giro := deg_to_rad(-3.0 if alarma else (-1.5 if sospecha else 0.0))
	lienzo.draw_set_transform(c, giro, Vector2.ONE * (1.0 + 0.5 * golpe))
	r.position -= c
	var tinta: Color = estado[1]
	if alarma:
		r.position += Vector2(-10, 4)
		Adornos.estallido(lienzo, r.grow(4), Adornos.TINTA, 1.15, int(_tiempo * 7.0))
		Adornos.estallido(lienzo, r, COLOR_ALARMA, 1.0, int(_tiempo * 7.0))
		tinta = COLOR_TEXTO
	elif sospecha:
		Adornos.vineta(lienzo, r, Adornos.TINTA, COLOR_SOSPECHA, Adornos.TINTA, 3.0, 0.3)
		tinta = Adornos.TINTA
	else:
		Adornos.vineta(lienzo, r, Color.TRANSPARENT, Color(Adornos.TINTA, 0.8), Color(COLOR_TEXTO, 0.55), 2.0, 0.3)
	Adornos.icono(lienzo, icono, r.position + Vector2(28, r.size.y / 2.0), 13, tinta)
	lienzo.draw_string(Adornos.TITULOS, r.position + Vector2(48, r.size.y / 2.0 + letra * 0.36), estado[0], HORIZONTAL_ALIGNMENT_LEFT, -1, letra, tinta)
	lienzo.draw_set_transform(Vector2.ZERO)

	var y := MARGEN + 72.0
	if mapa.prueba_de_la_sed:
		var cerca := mika.ecos_cerca()
		var texto := "Ningún eco cerca" if cerca == 0 else "Ecos cerca: %d · la sed sube ×%d" % [cerca, cerca + 1]
		Adornos.texto(lienzo, Vector2(tam.x - MARGEN - 300, y - 8), texto, 14, COLOR_SED.lightened(0.25) if cerca > 0 else COLOR_TENUE, HORIZONTAL_ALIGNMENT_RIGHT, 300)
	elif mapa.alerta and mapa.alerta.activa:
		Adornos.texto(lienzo, Vector2(tam.x - MARGEN - 330, y), "Refuerzos %d/%d" % [mapa.alerta.refuerzos, Config.ALARMA_REFUERZOS_MAX], 14, COLOR_TEXTO, HORIZONTAL_ALIGNMENT_RIGHT, 320, Adornos.NEGRITA)


func _dibujar_caida(tam: Vector2) -> void:
	lienzo.draw_rect(Rect2(Vector2.ZERO, tam), Color(0.02, 0.0, 0.01, minf(0.8, _caida * 0.9)))
	var entra := clampf(_caida * 3.0 - 0.4, 0.0, 1.0)
	var c := tam / 2.0
	if entra <= 0.0:
		return
	lienzo.draw_texture_rect(Adornos.MANCHA, Rect2(c - Vector2(330, 330) * entra, Vector2(660, 660) * entra), false, COLOR_SED)
	Adornos.pincelada(lienzo, Rect2(c.x - 360, c.y - 58, 760 * entra, 116), Adornos.TINTA)
	lienzo.draw_string(Adornos.TITULOS, Vector2(0, c.y + 18), "Mika ha caído", HORIZONTAL_ALIGNMENT_CENTER, tam.x, 66, Color(COLOR_TEXTO, clampf(_caida * 3.0 - 1.0, 0.0, 1.0)))


## Líneas de golpe en rojo desde los bordes, que cambian varias veces por segundo.
func _dibujar_frenesi(tam: Vector2) -> void:
	var cuadro := int(_tiempo * 12.0)
	Adornos.lineas_de_golpe(lienzo, tam, Color(Adornos.TINTA, 0.85), cuadro + 50, 0.66)
	Adornos.lineas_de_golpe(lienzo, tam, COLOR_SED, cuadro, 0.7)
	var c := Vector2(maxf(tam.x / 2.0, 735.0), MARGEN + 34) # a la derecha de la vida
	lienzo.draw_set_transform(c + Vector2(randf_range(-2, 2), randf_range(-2, 2)), deg_to_rad(-3.0))
	lienzo.draw_string_outline(Adornos.TITULOS, Vector2(-200, 20), "FRENESÍ", HORIZONTAL_ALIGNMENT_CENTER, 400, 58, 16, Adornos.TINTA)
	lienzo.draw_string(Adornos.TITULOS, Vector2(-200, 20), "FRENESÍ", HORIZONTAL_ALIGNMENT_CENTER, 400, 58, COLOR_TEXTO)
	lienzo.draw_set_transform(Vector2.ZERO)


## Al empezar el Frenesí, una frase al azar; si se le pasa sin beber, la de devolver el control.
func _actualizar_voz(delta: float) -> void:
	if mika == null:
		return
	var sin_control := mika.en_frenesi()
	var respiro := mika.en_respiro()
	var voces := Guion.voz_frenesi()
	if sin_control and not _sin_control_antes and not voces.normales.is_empty():
		_decir(voces.normales[randi() % voces.normales.size()])
	elif respiro and not _respiro_antes and not voces.sin_beber.is_empty():
		_decir(voces.sin_beber[0])
	_sin_control_antes = sin_control
	_respiro_antes = respiro
	_voz_restante -= delta
	if _voz_restante <= 0.0:
		voz_frenesi = ""


## Una frase arriba, en rojo, durante VOZ_FRENESI_DURACION s (la voz del Frenesí, el otro Yuu en un jefe).
func decir(frase: String) -> void:
	_decir(frase)


func _decir(frase: String) -> void:
	voz_frenesi = frase
	_voz_restante = Config.VOZ_FRENESI_DURACION


## La primera vez que se juega, en el primer mapa: los controles básicos un rato.
func _dibujar_avisos(tam: Vector2) -> void:
	if not EstadoExpedicion.en_curso() or not EstadoExpedicion.actual().primera_vez() or EstadoExpedicion.actual().indice != 0:
		return
	if mapa.estadisticas.tiempo > Config.AVISOS_DURACION or mapa.prueba_de_la_sed:
		return
	var t := func(accion: String) -> String: return Opciones.nombre_tecla(accion)
	var lineas := [
		"Moverse: %s · Impulso: %s" % [MenuPausa.teclas_de(MenuPausa.CONTROLES[0]), t.call("impulso")],
		"Por la espalda, sin que te vean: %s (Golpe silencioso) · Tajo: %s (hace ruido)" % [t.call("golpe_silencioso"), t.call("tajo")],
		"Junto a un humano derribado, mantén %s para beber (cuesta Humanidad) · Vial: %s" % [t.call("beber"), t.call("vial")],
		"Sentidos: %s · %s: pausa y controles · Llega a la salida (turquesa)" % [t.call("sentidos"), t.call("pausa")],
	]
	var ancho := 0.0
	for l in lineas:
		ancho = maxf(ancho, Adornos.TEXTO.get_string_size(l, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x + 44.0)
	var caja := Rect2(MARGEN, tam.y - MARGEN - 24 * lineas.size() - 14, ancho, 24 * lineas.size() + 14)
	Adornos.vineta(lienzo, caja, Color.TRANSPARENT, Color(Adornos.TINTA, 0.92), COLOR_TEXTO, 2.5, 0.08)
	for i in lineas.size():
		lienzo.draw_string(Adornos.TEXTO, Vector2(caja.position.x + 22, caja.position.y + 24 + 24 * i), lineas[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 14, COLOR_TEXTO)


## Barra de vida del jefe de combate (Crowley, Guren), abajo en el centro.
func _dibujar_vida_del_jefe(tam: Vector2) -> void:
	var jefe := mapa.jefe_combate
	if jefe == null:
		return
	var ancho := minf(520.0, tam.x - 2 * MARGEN)
	var x := (tam.x - ancho) / 2.0
	var y := tam.y - MARGEN - 16.0
	Adornos.texto(lienzo, Vector2(x, y - 12), mapa.jefe, 30, COLOR_TEXTO, HORIZONTAL_ALIGNMENT_CENTER, ancho, Adornos.TITULOS)
	Adornos.barra(lienzo, Vector2(x, y), Vector2(ancho, 14), float(jefe.vida) / jefe._p.VIDA, jefe._p.COLOR, _jefe_visto)
	var fase: float = x + ancho * jefe._p.FASE2_VIDA # dónde empieza la segunda fase
	lienzo.draw_line(Vector2(fase + 5, y - 5), Vector2(fase - 5, y + 19), Adornos.TINTA, 7.0, true)
	lienzo.draw_line(Vector2(fase + 5, y - 5), Vector2(fase - 5, y + 19), COLOR_TEXTO, 3.0, true)


func _dibujar_voz(tam: Vector2) -> void:
	if voz_frenesi == "":
		return
	var alfa := minf(1.0, minf(_voz_restante * 2.0, (Config.VOZ_FRENESI_DURACION - _voz_restante) * 4.0 + 0.1))
	var ancho := minf(Adornos.TITULOS.get_string_size(voz_frenesi, HORIZONTAL_ALIGNMENT_LEFT, -1, 28).x + 150.0, tam.x)
	var x := (tam.x - ancho) / 2.0
	var y := MARGEN + 82.0
	Adornos.pincelada(lienzo, Rect2(x - 10, y, ancho + 40, 54), Color(Adornos.TINTA, alfa))
	lienzo.draw_string(Adornos.TITULOS, Vector2(x, y + 36), voz_frenesi, HORIZONTAL_ALIGNMENT_CENTER, ancho, 28, Color(COLOR_SED.lightened(0.25), alfa))


func _tramo_sed() -> String:
	if mika.sed >= Config.SED_TRAMO_FRENESI:
		return "Frenesí"
	if mika.sed >= mika.tramo_lento:
		return "Sediento"
	if mika.sed > Config.SED_TRAMO_REGENERA:
		return "Estable"
	return "Saciado"


## Peor estado entre los soldados en pie: [texto, color].
func _estado_alerta() -> Array:
	if mapa.prueba_de_la_sed:
		return ["PRUEBA DE LA SED", Paleta.DETALLES]
	if mapa.alerta and mapa.alerta.activa:
		return ["ALARMA", COLOR_ALARMA]
	for soldado in mapa.soldados():
		if not soldado.derribado and soldado.estado == Soldado.Estado.SOSPECHA:
			return ["SOSPECHA", COLOR_SOSPECHA]
	return ["OCULTO", Paleta.DETALLES]
