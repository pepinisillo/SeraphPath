extends Pantalla
## Pantalla de título: seguir la expedición guardada, empezar otra, releer los recuerdos, ver
## los finales vistos, las opciones o salir.


const MIKA := preload("res://arte/interfaz/mika_titulo.png")
const LOGO := preload("res://arte/interfaz/logo.png")
const ANCHO_MENU := 400.0

var _mika: TextureRect
var _mancha: TextureRect # sangre detrás de Mika


func _ready() -> void:
	super()
	fondo.desde = Vector2(0.95, 0.9)
	_mancha = TextureRect.new()
	_mancha.texture = Adornos.MANCHA
	_mancha.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_mancha.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mancha.modulate = Paleta.ROJO
	add_child(_mancha)
	move_child(_mancha, fondo.get_index() + 1)
	_mika = TextureRect.new()
	_mika.texture = MIKA
	_mika.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_mika.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT
	_mika.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_mika)
	move_child(_mika, _mancha.get_index() + 1)
	resized.connect(_colocar)
	_colocar()
	_mika.modulate.a = 0.0
	create_tween().tween_property(_mika, "modulate:a", 1.0, 0.8)


## Mika a la derecha, cortado a medio muslo; el menú, a la izquierda.
func _colocar() -> void:
	var alto := size.y * 1.42
	_mika.size = Vector2(alto * MIKA.get_width() / MIKA.get_height(), alto)
	_mika.position = Vector2(size.x * 0.81 - _mika.size.x * 0.5, size.y * 0.04)
	var lado := size.y * 1.45
	_mancha.size = Vector2(lado, lado)
	_mancha.position = Vector2(size.x * 0.75, size.y * 0.47) - _mancha.size / 2.0
	var centro: Control = columna.get_parent()
	centro.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	centro.custom_minimum_size.x = size.x * 0.5


func boton(contenido: String, accion: Callable, activo := true) -> Button:
	var b := super(contenido, accion, activo)
	b.custom_minimum_size.x = ANCHO_MENU
	b.add_theme_font_override("font", Adornos.TITULOS)
	b.add_theme_font_size_override("font_size", 27)
	return b


func texto(contenido: String, color := Paleta.DETALLES, tamano := 18) -> Label:
	var e := super(contenido, color, tamano)
	e.custom_minimum_size.x = ANCHO_MENU
	return e


func construir() -> void:
	columna.custom_minimum_size.x = ANCHO_MENU
	var logo := TextureRect.new()
	logo.texture = LOGO
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT
	logo.custom_minimum_size = Vector2(330, 330.0 * LOGO.get_height() / LOGO.get_width())
	columna.add_child(logo)
	texto("Fan juego de Owari no Seraph · La ruta de Mika", Paleta.BLANCO_HUESO, 16)
	texto("Gratuito y sin fines de lucro. Arte y música propios.", Paleta.DETALLES, 14)
	espacio(10)
	if expedicion.hay_partida():
		boton("Continuar la expedición", expedicion.continuar_partida)
		texto("Si cerraste el juego en mitad de una parada, Mika cayó en ella.", Paleta.DETALLES, 13)
	boton("Nueva expedición", _empezar)
	var n := expedicion.recuerdos.size()
	boton("Recuerdos (%d/%d)" % [n, EstadoExpedicion.TOTAL_RECUERDOS], _recuerdos, n > 0)
	var f := expedicion.finales_vistos.size()
	boton("Finales (%d/3)" % f, get_tree().change_scene_to_file.bind("res://escenas/galeria_finales.tscn"), f > 0)
	boton("Opciones", get_tree().change_scene_to_file.bind("res://escenas/menu_opciones.tscn"))
	boton("Salir", get_tree().quit)


func _empezar() -> void:
	expedicion.borrar_partida()
	expedicion.empezar()


func _recuerdos() -> void:
	get_tree().change_scene_to_file(EstadoExpedicion.ESCENA_RECUERDO)
