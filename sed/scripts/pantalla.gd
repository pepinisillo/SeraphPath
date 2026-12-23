class_name Pantalla
extends Control
## Base de las pantallas fuera de los mapas (título, ruta, evento, refugio, recuerdo, final):
## fondo, una columna centrada y ayudas para títulos, textos y botones con la paleta del juego.
## Cada pantalla rellena la columna en construir(); para cambiar de contenido, llama a rehacer().

const ANCHO_COLUMNA := 680.0
const COLOR_FONDO := Color(0.03, 0.035, 0.05)

var columna: VBoxContainer
var fondo: FondoMenu
## Dónde se ponen los textos y botones: la columna, o una fila o rejilla abierta con dentro_de().
var _destino: Container
var _foco_en := -1 # botón que recupera el foco al rehacer (-1 = el primero activo)
## La expedición en curso (el autoload).
var expedicion: EstadoExpedicion:
	get:
		return EstadoExpedicion.actual()


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var base := ColorRect.new()
	base.color = COLOR_FONDO
	base.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(base)
	fondo = FondoMenu.new()
	add_child(fondo)
	var desplazable := ScrollContainer.new()
	desplazable.set_anchors_preset(Control.PRESET_FULL_RECT)
	desplazable.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(desplazable)
	var centro := CenterContainer.new()
	centro.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	centro.size_flags_vertical = Control.SIZE_EXPAND_FILL
	desplazable.add_child(centro)
	columna = VBoxContainer.new()
	columna.custom_minimum_size = Vector2(ANCHO_COLUMNA, 0)
	columna.add_theme_constant_override("separation", 10)
	centro.add_child(columna)
	rehacer()


## Vacía la columna, la vuelve a construir y da el foco al primer botón activo.
func rehacer() -> void:
	for hijo in columna.get_children():
		columna.remove_child(hijo)
		hijo.queue_free()
	_destino = columna
	construir()
	_destino = columna
	var botones := columna.find_children("*", "Button", true, false)
	if _foco_en >= 0 and _foco_en < botones.size() and not botones[_foco_en].disabled:
		botones[_foco_en].call_deferred("grab_focus")
		return
	for hijo in botones:
		if not hijo.disabled:
			hijo.call_deferred("grab_focus")
			break


## Rehace la pantalla sin mover el foco del botón que se acaba de pulsar.
func rehacer_en_el_sitio() -> void:
	_foco_en = columna.find_children("*", "Button", true, false).find(get_viewport().gui_get_focus_owner())
	rehacer()
	_foco_en = -1


func construir() -> void:
	pass


## Título con la letra de los títulos y una línea debajo.
func titulo(texto_titulo: String, color := Paleta.BLANCO_HUESO, tamano := 36) -> Label:
	var etiqueta := texto(texto_titulo, color, tamano)
	etiqueta.add_theme_font_override("font", Adornos.TITULOS)
	etiqueta.add_theme_font_size_override("font_size", tamano)
	var linea := Control.new()
	linea.custom_minimum_size = Vector2(0, 12)
	linea.draw.connect(func() -> void:
		var medio := linea.size.x * 0.3
		var centrado := etiqueta.horizontal_alignment == HORIZONTAL_ALIGNMENT_CENTER
		Adornos.separador(linea, Vector2(linea.size.x / 2.0 if centrado else medio - 4.0, 4), medio, color))
	columna.add_child(linea)
	return etiqueta


func texto(contenido: String, color := Paleta.DETALLES, tamano := 18) -> Label:
	var etiqueta := Label.new()
	etiqueta.text = contenido
	etiqueta.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	etiqueta.custom_minimum_size = Vector2(ANCHO_COLUMNA, 0)
	etiqueta.add_theme_font_size_override("font_size", roundi(tamano * 0.86)) # la monoespaciada es ancha
	etiqueta.add_theme_color_override("font_color", color)
	_destino.add_child(etiqueta)
	return etiqueta


func boton(contenido: String, accion: Callable, activo := true) -> Button:
	var b := Button.new()
	b.text = contenido
	b.disabled = not activo
	b.custom_minimum_size = Vector2(ANCHO_COLUMNA if _destino == columna else 0.0, 46)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.pressed.connect(accion)
	_destino.add_child(b)
	return b


## Abre una rejilla: lo que se añada va dentro hasta llamar a en_columna().
func en_rejilla(columnas: int) -> GridContainer:
	var g := GridContainer.new()
	g.columns = columnas
	g.add_theme_constant_override("h_separation", 12)
	g.add_theme_constant_override("v_separation", 10)
	columna.add_child(g)
	_destino = g
	return g


func en_columna() -> void:
	_destino = columna


func espacio(alto := 12.0) -> void:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, alto)
	columna.add_child(c)


## Lo que Mika lleva encima en la expedición: vida, sed, Humanidad, viales, sangre y filos.
func estado_expedicion() -> void:
	var tira := Control.new()
	tira.custom_minimum_size = Vector2(ANCHO_COLUMNA, 62)
	tira.draw.connect(_dibujar_estado.bind(tira))
	columna.add_child(tira)
	var fila := HFlowContainer.new()
	fila.add_theme_constant_override("h_separation", 28)
	var e := expedicion
	for grupo in [["Sangre: ", e.mejoras.map(func(id): return Mejoras.nombre(id)), Paleta.ROJO.lightened(0.2)], ["Filos: ", e.filos.map(func(id): return Filos.nombre(id)), Paleta.BLANCO_HUESO]]:
		if grupo[1].is_empty():
			continue
		var etiqueta := Label.new()
		etiqueta.text = grupo[0] + " · ".join(grupo[1])
		etiqueta.add_theme_font_size_override("font_size", 15)
		etiqueta.add_theme_color_override("font_color", grupo[2])
		fila.add_child(etiqueta)
	if fila.get_child_count() > 0:
		columna.add_child(fila)
	else:
		fila.free()


func _dibujar_estado(ci: Control) -> void:
	var e := expedicion
	var nombre := func(x: float, t: String) -> void: Adornos.texto(ci, Vector2(x, 18), t, 14, Paleta.DETALLES, HORIZONTAL_ALIGNMENT_LEFT, -1, Adornos.NEGRITA)
	nombre.call(34.0, "Vida %d/%d" % [e.vida, e.vida_max])
	Adornos.espada_vida(ci, Vector2(34, 31), 170, 14, float(e.vida) / e.vida_max)
	nombre.call(238.0, "Sed %d" % e.sed)
	Adornos.chorro_sed(ci, Vector2(238, 34), 170, 9, float(e.sed) / Config.SED_MAX, [0.3, 0.6, 0.9])
	nombre.call(448.0, "Humanidad")
	Adornos.palotes(ci, Vector2(456, 28), Config.HUMANIDAD_INICIAL, e.humanidad, 22)
	nombre.call(572.0, "Viales")
	Adornos.icono(ci, "vial", Vector2(584, 40), 13, Paleta.TURQUESA)
	Adornos.texto(ci, Vector2(602, 48), "×%d" % e.viales, 17, Paleta.BLANCO_HUESO, HORIZONTAL_ALIGNMENT_LEFT, -1, Adornos.NEGRITA)
