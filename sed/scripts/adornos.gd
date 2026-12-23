class_name Adornos
## Piezas de la interfaz, con aspecto de manga en tinta: viñetas cortadas en diagonal, pinceladas,
## la hoja de la espada (vida), el chorro de sangre (sed) y los palotes (Humanidad). Las usan el
## HUD, el mapa de paradas y los menús; todas reciben el CanvasItem sobre el que dibujan.
## El rojo sigue siendo solo para la sangre, la sed y la alarma; lo elegido va en blanco hueso.

# Letras del prototipo: IM Fell English SC para rótulos y Chivo Mono para lo demás y los números.
const TITULOS := preload("res://arte/fuentes/IMFellEnglishSC.ttf")
const NEGRITA := preload("res://arte/fuentes/ChivoMono-Bold.ttf")
const TEXTO := preload("res://arte/fuentes/ChivoMono-Regular.ttf")
const PINCELADA := preload("res://arte/interfaz/pincelada.png")
const MANCHA := preload("res://arte/interfaz/mancha.png")
const TINTA := Color("0b0b0d")
const HUESO := Paleta.BLANCO_HUESO
const TENUE := Color("858a96")
const ORO := Color("c9a24a")


## Las cuatro esquinas de una viñeta: un rectángulo cortado en diagonal.
static func esquinas(r: Rect2, corte := 0.16) -> PackedVector2Array:
	var s := r.size.y * corte
	return PackedVector2Array([r.position + Vector2(s, 0), Vector2(r.end.x, r.position.y + r.size.y * 0.03), Vector2(r.end.x - s, r.end.y), Vector2(r.position.x, r.end.y - r.size.y * 0.04)])


## Viñeta: tinta negra con marco grueso y una sombra dura de color detrás.
static func vineta(ci: CanvasItem, r: Rect2, sombra := Color.TRANSPARENT, fondo := TINTA, marco := HUESO, grosor := 3.0, corte := 0.16) -> void:
	if sombra.a > 0.0:
		ci.draw_colored_polygon(esquinas(Rect2(r.position + Vector2(6, 6), r.size), corte), sombra)
	var p := esquinas(r, corte)
	ci.draw_colored_polygon(p, fondo)
	if marco.a > 0.0:
		p.append(p[0])
		p.append(p[1])
		ci.draw_polyline(p, marco, grosor, true)


## Una pincelada de tinta que llena el rectángulo.
static func pincelada(ci: CanvasItem, r: Rect2, color := HUESO) -> void:
	ci.draw_texture_rect(PINCELADA, r, false, color)


## La raya bajo los títulos.
static func separador(ci: CanvasItem, centro: Vector2, medio: float, color := HUESO) -> void:
	pincelada(ci, Rect2(centro - Vector2(medio, 5), Vector2(medio * 2.0, 10)), color)


## La espada de Mika como barra de vida: la hoja llega hasta donde llega la vida; lo perdido queda
## solo en contorno, y lo que se acaba de perder se ve en gris un momento.
static func espada_vida(ci: CanvasItem, e: Vector2, largo: float, alto: float, fraccion: float, rastro := 0.0) -> void:
	var m := e.y + alto / 2.0
	# empuñadura y guarda
	ci.draw_colored_polygon(PackedVector2Array([Vector2(e.x - alto * 1.9, m - alto * 0.2), Vector2(e.x, m - alto * 0.24), Vector2(e.x, m + alto * 0.24), Vector2(e.x - alto * 1.9, m + alto * 0.28)]), Color("3a1a30"))
	for i in 4:
		var x := e.x - alto * (0.4 + i * 0.42)
		ci.draw_line(Vector2(x, m - alto * 0.24), Vector2(x - alto * 0.22, m + alto * 0.26), ORO, 1.5, true)
	var hoja := func(f: float) -> PackedVector2Array:
		var fin := e.x + largo * clampf(f, 0.0, 1.0)
		var punta := e.x + largo - alto * 1.3
		if fin <= punta:
			return PackedVector2Array([Vector2(e.x, e.y + 1), Vector2(fin, e.y + 1), Vector2(fin - alto * 0.35, e.y + alto), Vector2(e.x, e.y + alto)])
		var u := (fin - punta) / (alto * 1.3)
		var p := PackedVector2Array([Vector2(e.x, e.y + 1), Vector2(fin, lerpf(e.y + 1, e.y + 1, u))])
		if u < 1.0:
			p.append(Vector2(fin - alto * 0.2, lerpf(e.y + alto, e.y + alto * 0.15, u)))
		p.append_array([Vector2(punta - alto * 0.3, e.y + alto), Vector2(e.x, e.y + alto)])
		return p
	var entera: PackedVector2Array = hoja.call(1.0)
	ci.draw_colored_polygon(entera, Color(TINTA, 0.85))
	if rastro > fraccion + 0.005:
		ci.draw_colored_polygon(hoja.call(rastro), Color(TENUE, 0.8))
	if fraccion > 0.0:
		var llena: PackedVector2Array = hoja.call(fraccion)
		var tonos := PackedColorArray()
		for q in llena:
			tonos.append(Color("ffffff") if q.y < m else Color("a9b2c6"))
		ci.draw_polygon(llena, tonos)
		var fin := minf(e.x + largo * fraccion, e.x + largo - alto * 1.6)
		if fin > e.x + 6.0:
			ci.draw_line(Vector2(e.x + 2, m + alto * 0.12), Vector2(fin - alto * 0.3, m + alto * 0.12), Color("5d667c"), 1.5, true)
	entera.append(entera[0])
	ci.draw_polyline(entera, HUESO, 2.0, true)
	vineta(ci, Rect2(e.x - alto * 0.18, m - alto * 0.85, alto * 0.42, alto * 1.7), Color.TRANSPARENT, ORO, TINTA, 1.5, 0.05)


## La sed: un chorro de sangre que avanza, con muescas donde empieza cada tramo. Desde el tramo
## lento gotea (`tiempo` mueve las gotas).
static func chorro_sed(ci: CanvasItem, e: Vector2, largo: float, alto: float, fraccion: float, muescas: Array, tiempo := 0.0, gotea := false) -> void:
	ci.draw_line(e + Vector2(0, alto / 2.0), e + Vector2(largo, alto / 2.0), Color(TINTA, 0.85), alto + 4.0)
	ci.draw_line(e + Vector2(0, alto / 2.0), e + Vector2(largo, alto / 2.0), Color(HUESO, 0.28), 1.5)
	var fin := largo * clampf(fraccion, 0.0, 1.0)
	if fin > 3.0:
		var arriba := PackedVector2Array()
		var abajo := PackedVector2Array()
		var n := maxi(3, int(fin / 7.0))
		for i in n + 1:
			var x := fin * i / n
			var cierre := clampf((fin - x) / 12.0, 0.25, 1.0)
			arriba.append(e + Vector2(x, alto / 2.0 - (alto / 2.0) * cierre * (0.86 + 0.14 * sin(x * 0.21 + tiempo * 2.0))))
			abajo.append(e + Vector2(x, alto / 2.0 + (alto / 2.0) * cierre * (0.8 + 0.3 * sin(x * 0.13 + 1.7 + tiempo * 1.4))))
		abajo.reverse()
		arriba.append_array(abajo)
		ci.draw_colored_polygon(arriba, Paleta.ROJO)
		ci.draw_circle(e + Vector2(fin - 2.0, alto / 2.0), alto * 0.42, Paleta.ROJO, true, -1.0, true)
		ci.draw_line(e + Vector2(5, alto * 0.3), e + Vector2(maxf(5.0, fin - 10.0), alto * 0.3), Color(1, 0.75, 0.75, 0.5), 1.5, true)
		if gotea:
			for i in 4:
				var x := fin * (0.18 + 0.23 * i)
				var t := fposmod(tiempo * (0.55 + 0.12 * i) + i * 0.37, 1.0)
				var cae := t * t * 30.0
				ci.draw_line(e + Vector2(x, alto * 0.7), e + Vector2(x, alto + minf(cae, 9.0)), Paleta.ROJO, 3.0 * (1.0 - t * 0.6))
				ci.draw_circle(e + Vector2(x, alto + cae), 3.0, Color(Paleta.ROJO, 1.0 - t * t), true, -1.0, true)
	for m: float in muescas:
		var x := largo * m
		ci.draw_line(e + Vector2(x + 2, -3), e + Vector2(x - 2, alto + 3), TINTA, 4.0, true)
		ci.draw_line(e + Vector2(x + 2, -3), e + Vector2(x - 2, alto + 3), HUESO, 1.8, true)


## La Humanidad como palotes en la pared: los perdidos quedan tachados con sangre.
static func palotes(ci: CanvasItem, e: Vector2, total: int, vivos: int, alto := 18.0) -> void:
	for i in total:
		var x := e.x + i * alto * 0.72
		var vivo := i < vivos
		var p := PackedVector2Array([Vector2(x + 4.5, e.y - 1 + i % 2), Vector2(x + 8, e.y), Vector2(x + 3.5, e.y + alto), Vector2(x + 0.5, e.y + alto - 1.5)])
		ci.draw_colored_polygon(p, HUESO if vivo else Color(TENUE, 0.45))
		if not vivo:
			ci.draw_line(Vector2(x - 4, e.y + alto * 0.72), Vector2(x + 12, e.y + alto * 0.26), Paleta.ROJO, 3.0, true)


## Globo de grito: un estallido de puntas alrededor del rectángulo.
static func estallido(ci: CanvasItem, r: Rect2, color: Color, fuerza := 1.0, semilla := 0) -> void:
	var p := PackedVector2Array()
	var c := r.get_center()
	var n := 30
	for i in n:
		var a := TAU * i / n
		var largo := 1.0
		if i % 2 == 0:
			largo = 1.0 + (0.24 + 0.2 * absf(sin(i * 12.9898 + semilla * 3.1))) * fuerza
		p.append(c + Vector2(cos(a) * r.size.x * 0.56, sin(a) * r.size.y * 0.66) * largo)
	ci.draw_colored_polygon(p, color)


## Líneas de velocidad de manga, de los bordes hacia el centro.
static func lineas_de_golpe(ci: CanvasItem, tam: Vector2, color: Color, semilla: int, dentro := 0.62) -> void:
	var c := tam / 2.0
	var fuera := tam.length() * 0.56
	for i in 88:
		var azar := fposmod(sin(i * 78.233 + semilla * 37.719) * 43758.5453, 1.0)
		var otro := fposmod(sin(i * 12.9898 + semilla * 4.1414) * 24634.6345, 1.0)
		var a := TAU * (i + azar * 0.8) / 88.0
		var d := Vector2.from_angle(a)
		var borde := Vector2(d.x * tam.x, d.y * tam.y) * 0.5
		var n := d.orthogonal() * (3.0 + 11.0 * otro)
		ci.draw_colored_polygon(PackedVector2Array([c + d * fuera + n, c + borde * (dentro + 0.3 * azar), c + d * fuera - n]), color)


## Barra sencilla (volumen, vida del jefe): una pincelada que llega hasta la fracción.
static func barra(ci: CanvasItem, e: Vector2, tam: Vector2, fraccion: float, color: Color, rastro := 0.0) -> void:
	vineta(ci, Rect2(e, tam), Color.TRANSPARENT, Color(TINTA, 0.9), Color.TRANSPARENT, 0.0, 0.5)
	for f in [[rastro, Color(HUESO, 0.6)], [fraccion, color]]:
		if f[0] > 0.0:
			vineta(ci, Rect2(e, Vector2(maxf(tam.y, tam.x * minf(f[0], 1.0)), tam.y)), Color.TRANSPARENT, f[1], Color.TRANSPARENT, 0.0, 0.5)
	vineta(ci, Rect2(e, tam), Color.TRANSPARENT, Color.TRANSPARENT, HUESO, 2.0, 0.5)


static func texto(ci: CanvasItem, pos: Vector2, contenido: String, tam: int, color: Color, alineado := HORIZONTAL_ALIGNMENT_LEFT, ancho := -1.0, fuente: Font = TEXTO) -> void:
	ci.draw_string_outline(fuente, pos, contenido, alineado, ancho, tam, 5, TINTA)
	ci.draw_string(fuente, pos, contenido, alineado, ancho, tam, color)


## Iconos por nombre, centrados en `c` y con radio `r`.
static func icono(ci: CanvasItem, nombre: String, c: Vector2, r: float, color: Color) -> void:
	var g := maxf(1.6, r * 0.14)
	match nombre:
		"sangre", "prueba":
			var p := PackedVector2Array([c + Vector2(0, -r)])
			for i in 13:
				var a := lerpf(-0.35, PI + 0.35, i / 12.0)
				p.append(c + Vector2(cos(a) * r * 0.62, r * 0.32 + sin(a) * r * 0.62))
			ci.draw_colored_polygon(p, color)
			ci.draw_arc(c + Vector2(0, r * 0.32), r * 0.36, 0.5, 1.7, 8, Color(1, 1, 1, 0.45 * color.a), g * 0.7, true)
		"vial":
			var cuerpo := PackedVector2Array([c + Vector2(-r * 0.36, -r * 0.45), c + Vector2(r * 0.36, -r * 0.45), c + Vector2(r * 0.36, r * 0.7), c + Vector2(r * 0.16, r * 0.95), c + Vector2(-r * 0.16, r * 0.95), c + Vector2(-r * 0.36, r * 0.7)])
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.36, 0), c + Vector2(r * 0.36, -r * 0.12), cuerpo[2], cuerpo[3], cuerpo[4], cuerpo[5]]), Color(color, color.a * 0.75))
			cuerpo.append(cuerpo[0])
			ci.draw_polyline(cuerpo, color, g, true)
			ci.draw_line(c + Vector2(-r * 0.5, -r * 0.62), c + Vector2(r * 0.5, -r * 0.62), color, g * 1.8)
		"ojo", "ojo_medio", "ojo_cerrado":
			var arriba := PackedVector2Array()
			var abajo := PackedVector2Array()
			var alto: float = {"ojo": 0.62, "ojo_medio": 0.32, "ojo_cerrado": 0.0}[nombre]
			for i in 13:
				var t := i / 12.0
				var x := lerpf(-r, r, t)
				arriba.append(c + Vector2(x, -sin(t * PI) * r * alto))
				abajo.append(c + Vector2(x, sin(t * PI) * r * maxf(alto, 0.38)))
			if nombre == "ojo_cerrado":
				ci.draw_polyline(abajo, color, g, true)
				for t in [0.25, 0.5, 0.75]:
					var q := c + Vector2(lerpf(-r, r, t), sin(t * PI) * r * 0.38)
					ci.draw_line(q, q + Vector2((t - 0.5) * r * 0.7, r * 0.32), color, g, true)
			else:
				ci.draw_polyline(arriba, color, g, true)
				ci.draw_polyline(abajo, color, g, true)
				ci.draw_circle(c, r * (0.32 if nombre == "ojo" else 0.24), color, true, -1.0, true)
		"espada", "filo", "emboscada":
			var angulos := [PI * 0.25] if nombre != "emboscada" else [PI * 0.25, -PI * 0.25]
			for a in angulos:
				var d := Vector2.UP.rotated(a)
				var n := d.orthogonal()
				ci.draw_colored_polygon(PackedVector2Array([c + d * r, c + d * r * 0.7 + n * r * 0.12, c - d * r * 0.4 + n * r * 0.12, c - d * r * 0.4 - n * r * 0.12, c + d * r * 0.7 - n * r * 0.12]), color)
				ci.draw_line(c - d * r * 0.42 + n * r * 0.38, c - d * r * 0.42 - n * r * 0.38, color, g * 1.3, true)
				ci.draw_line(c - d * r * 0.45, c - d * r * 0.95, color, g * 1.3, true)
		"impulso":
			for i in 3:
				var x := (i - 1) * r * 0.55
				ci.draw_polyline(PackedVector2Array([c + Vector2(x - r * 0.28, -r * 0.6), c + Vector2(x + r * 0.28, 0), c + Vector2(x - r * 0.28, r * 0.6)]), Color(color, color.a * (0.4 + 0.3 * i)), g * 1.2, true)
		"infiltracion":
			icono(ci, "ojo_cerrado", c - Vector2(0, r * 0.15), r * 0.9, color)
		"refugio":
			ci.draw_polyline(PackedVector2Array([c + Vector2(-r * 0.9, 0), c + Vector2(0, -r * 0.8), c + Vector2(r * 0.9, 0)]), color, g * 1.2, true)
			ci.draw_polyline(PackedVector2Array([c + Vector2(-r * 0.6, 0), c + Vector2(-r * 0.6, r * 0.8), c + Vector2(r * 0.6, r * 0.8), c + Vector2(r * 0.6, 0)]), color, g * 1.2, true)
		"evento":
			var h := PackedVector2Array([c + Vector2(-r * 0.75, -r * 0.6), c + Vector2(r * 0.75, -r * 0.6), c + Vector2(r * 0.75, r * 0.35), c + Vector2(0, r * 0.35), c + Vector2(-r * 0.4, r * 0.85), c + Vector2(-r * 0.4, r * 0.35), c + Vector2(-r * 0.75, r * 0.35), c + Vector2(-r * 0.75, -r * 0.6)])
			ci.draw_polyline(h, color, g, true)
			for i in 3:
				ci.draw_circle(c + Vector2((i - 1) * r * 0.38, -r * 0.12), g * 0.8, color)
		"jefe":
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.85, r * 0.55), c + Vector2(-r, -r * 0.5), c + Vector2(-r * 0.42, 0), c + Vector2(0, -r * 0.85), c + Vector2(r * 0.42, 0), c + Vector2(r, -r * 0.5), c + Vector2(r * 0.85, r * 0.55)]), color)
			ci.draw_line(c + Vector2(-r * 0.8, r * 0.8), c + Vector2(r * 0.8, r * 0.8), color, g * 1.2)
		"?":
			ci.draw_string(TITULOS, c + Vector2(-r, r * 0.72), "?", HORIZONTAL_ALIGNMENT_CENTER, r * 2.0, int(r * 2.0), color)
