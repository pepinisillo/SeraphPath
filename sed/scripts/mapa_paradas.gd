class_name MapaParadas
extends Control
## El camino de la zona dibujado: una viñeta por parada, con su icono, y la bifurcación. Lo hecho
## queda apagado, la parada actual va en blanco y la ruta que no se eligió se desvanece.

const ALTO := 218.0
const RADIO := 25.0

var expedicion: EstadoExpedicion
var _tiempo := 0.0


func _ready() -> void:
	custom_minimum_size = Vector2(Pantalla.ANCHO_COLUMNA, ALTO)


func _process(delta: float) -> void:
	_tiempo += delta
	queue_redraw()


func _draw() -> void:
	var e := expedicion
	var x := func(i: int) -> float: return 62.0 + i * (size.x - 124.0) / 4.0
	var medio := ALTO / 2.0 - 12.0
	var filas := {"segura": medio - 54.0, "arriesgada": medio + 54.0}
	var inicio := Vector2(x.call(0), medio)
	var prueba := Vector2(x.call(3), medio)
	var jefe := Vector2(x.call(4), medio)
	for ruta: String in filas:
		var y: float = filas[ruta]
		var elegida: bool = e.ruta == ruta
		var alfa := 1.0 if e.ruta == "" or elegida else 0.22
		var puntos := [inicio, Vector2(x.call(1), y), Vector2(x.call(2), y), prueba]
		for i in 3:
			_linea(puntos[i], puntos[i + 1], elegida and e.indice > i, alfa)
	_linea(prueba, jefe, e.indice > 3, 1.0)
	for ruta: String in filas:
		var y: float = filas[ruta]
		var elegida: bool = e.ruta == ruta
		var alfa := 1.0 if e.ruta == "" or elegida else 0.22
		for i in 2:
			var parada: String = EstadoExpedicion.RUTAS[ruta][i]
			var sabida: bool = e.tiene_recuerdo(3) or elegida
			_parada(Vector2(x.call(i + 1), y), parada if sabida else "?", i + 1, elegida, alfa)
		if e.ruta == "":
			Adornos.texto(self, Vector2(x.call(1), y - RADIO - 6), "Ruta segura" if ruta == "segura" else "Ruta arriesgada", 11, Adornos.TENUE, HORIZONTAL_ALIGNMENT_CENTER, x.call(2) - x.call(1))
	_parada(inicio, "infiltracion", 0, true, 1.0)
	_parada(prueba, "prueba", 3, true, 1.0)
	_parada(jefe, "jefe", 4, true, 1.0)


func _linea(a: Vector2, b: Vector2, hecha: bool, alfa: float) -> void:
	var d := (b - a).normalized() * (RADIO + 8.0)
	if hecha: # el camino recorrido es una pincelada
		draw_set_transform(a + d, (b - a).angle())
		Adornos.pincelada(self, Rect2(0, -6, (b - a).length() - 2.0 * d.length(), 12), Color(Paleta.BLANCO_HUESO, alfa))
		draw_set_transform(Vector2.ZERO)
	else:
		draw_dashed_line(a + d, b - d, Color(Paleta.DETALLES, 0.7 * alfa), 2.5, 9.0, true, true)


## Una viñeta por parada: la actual, en blanco con sombra; las hechas, tachadas; el jefe, más grande.
func _parada(c: Vector2, parada: String, i: int, en_camino: bool, alfa: float) -> void:
	var hecha := en_camino and i < expedicion.indice
	var actual := en_camino and i == expedicion.indice
	var peligro := parada == "jefe" or parada == "prueba"
	var lado := RADIO * (2.5 if parada == "jefe" else 2.0)
	var r := Rect2(c - Vector2(lado, lado) / 2.0, Vector2(lado, lado))
	var marco := Color(Paleta.BLANCO_HUESO if not hecha else Adornos.TENUE, alfa)
	var dibujo := Color(Paleta.ROJO.lightened(0.1) if peligro else Paleta.BLANCO_HUESO, alfa)
	if actual:
		var late := 1.5 + 1.5 * sin(_tiempo * 4.0)
		Adornos.vineta(self, Rect2(r.position + Vector2(late, late), r.size), Color.TRANSPARENT, Paleta.TURQUESA, Color.TRANSPARENT)
		Adornos.vineta(self, Rect2(r.position - Vector2(4, 4), r.size), Color.TRANSPARENT, Paleta.BLANCO_HUESO, Adornos.TINTA)
		Adornos.icono(self, parada, c - Vector2(4, 4), 15.0, Adornos.TINTA if not peligro else Paleta.ROJO)
	else:
		Adornos.vineta(self, r, Color.TRANSPARENT, Color(Adornos.TINTA, maxf(alfa, 0.6)), marco, 2.5)
		Adornos.icono(self, parada, c, lado * 0.27, dibujo if not hecha else Color(Adornos.TENUE, 0.6))
	if hecha:
		draw_set_transform(c, -0.7)
		Adornos.pincelada(self, Rect2(-lado * 0.62, -5, lado * 1.3, 10), Paleta.BLANCO_HUESO)
		draw_set_transform(Vector2.ZERO)
	var nombre: String = "" if parada == "?" else (expedicion.datos_zona().jefe if parada == "jefe" else EstadoExpedicion.NOMBRES[parada])
	var y := c.y + lado / 2.0 + 20.0
	for linea in _partir(nombre):
		Adornos.texto(self, Vector2(c.x - 70, y), linea, 13, Color(Paleta.BLANCO_HUESO if actual else Paleta.DETALLES, alfa), HORIZONTAL_ALIGNMENT_CENTER, 140, Adornos.NEGRITA)
		y += 17.0


## Los nombres largos, en dos líneas.
func _partir(nombre: String) -> PackedStringArray:
	if nombre.length() <= 13 or not " " in nombre:
		return PackedStringArray([nombre])
	var corte := nombre.rfind(" ") if nombre.begins_with("Prueba") == false else nombre.find(" ")
	return PackedStringArray([nombre.substr(0, corte), nombre.substr(corte + 1)])
