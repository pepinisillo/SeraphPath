class_name FondoMenu
extends ColorRect
## Fondo de los menús y las escenas: negro con una trama de puntos de manga (recursos/trama.gdshader).

var desde := Vector2(1.0, 1.0): # esquina donde la trama es más densa
	set(v):
		desde = v
		_poner()
var tinta := Color(0.17, 0.18, 0.21):
	set(v):
		tinta = v
		_poner()


func _init() -> void:
	material = ShaderMaterial.new()
	material.shader = load("res://recursos/trama.gdshader")


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(_poner)
	_poner()


func _poner() -> void:
	material.set_shader_parameter("tam", size)
	material.set_shader_parameter("desde", desde)
	material.set_shader_parameter("tinta", tinta)
