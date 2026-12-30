class_name WhiteboardCanvasSim
extends RefCounted

const INK_COLOR := Color(0.08, 0.14, 0.34, 0.96)
const BOARD_WHITE := Color(0.94, 0.95, 0.93, 1.0)

var width: int = 512
var height: int = 320
var image: Image = null


func setup(w: int = 512, h: int = 320) -> void:
	width = maxi(16, w)
	height = maxi(16, h)
	image = Image.create(width, height, false, Image.FORMAT_RGBA8)
	image.fill(Color(0.0, 0.0, 0.0, 0.0))


func draw_segment(uv_from: Vector2, uv_to: Vector2, radius_px: int = 4) -> bool:
	if image == null:
		return false
	var p0: Vector2 = _uv_to_px(uv_from)
	var p1: Vector2 = _uv_to_px(uv_to)
	var dist: float = p0.distance_to(p1)
	var step_px: float = maxf(1.0, float(radius_px) * 0.45)
	var steps: int = maxi(1, int(ceil(dist / step_px)))
	var r2: float = float(radius_px * radius_px)

	for s in range(steps + 1):
		var t: float = float(s) / float(steps)
		var c: Vector2 = p0.lerp(p1, t)
		var cx: int = int(round(c.x))
		var cy: int = int(round(c.y))
		var min_x: int = maxi(0, cx - radius_px)
		var max_x: int = mini(width - 1, cx + radius_px)
		var min_y: int = maxi(0, cy - radius_px)
		var max_y: int = mini(height - 1, cy + radius_px)

		for y in range(min_y, max_y + 1):
			var dy: float = float(y - cy)
			for x in range(min_x, max_x + 1):
				var dx: float = float(x - cx)
				var d2: float = dx * dx + dy * dy
				if d2 > r2:
					continue
				var edge: float = 1.0 - (sqrt(d2) / maxf(1.0, float(radius_px)))
				var alpha: float = clampf(edge * 2.4, 0.0, 1.0) * INK_COLOR.a
				var prev: Color = image.get_pixel(x, y)
				var out_a: float = maxf(prev.a, alpha)
				var blend: float = clampf(alpha, 0.0, 1.0)
				var out_rgb := Color(
					lerpf(prev.r if prev.a > 0.01 else INK_COLOR.r, INK_COLOR.r, blend),
					lerpf(prev.g if prev.a > 0.01 else INK_COLOR.g, INK_COLOR.g, blend),
					lerpf(prev.b if prev.a > 0.01 else INK_COLOR.b, INK_COLOR.b, blend),
					out_a
				)
				image.set_pixel(x, y, out_rgb)
	return true


func erase_segment(uv_from: Vector2, uv_to: Vector2, radius_px: int = 16, strength: float = 0.55) -> bool:
	if image == null:
		return false
	var p0: Vector2 = _uv_to_px(uv_from)
	var p1: Vector2 = _uv_to_px(uv_to)
	var dist: float = p0.distance_to(p1)
	var step_px: float = maxf(2.0, float(radius_px) * 0.4)
	var steps: int = maxi(1, int(ceil(dist / step_px)))
	var r2: float = float(radius_px * radius_px)

	for s in range(steps + 1):
		var t: float = float(s) / float(steps)
		var c: Vector2 = p0.lerp(p1, t)
		var cx: int = int(round(c.x))
		var cy: int = int(round(c.y))
		var min_x: int = maxi(0, cx - radius_px)
		var max_x: int = mini(width - 1, cx + radius_px)
		var min_y: int = maxi(0, cy - radius_px)
		var max_y: int = mini(height - 1, cy + radius_px)

		for y in range(min_y, max_y + 1):
			var dy: float = float(y - cy)
			for x in range(min_x, max_x + 1):
				var dx: float = float(x - cx)
				var d2: float = dx * dx + dy * dy
				if d2 > r2:
					continue
				var norm_d: float = sqrt(d2) / maxf(1.0, float(radius_px))
				var falloff: float = clampf((1.0 - norm_d) * 1.45, 0.0, 1.0)
				var eff: float = clampf(strength * falloff, 0.0, 1.0)
				var prev: Color = image.get_pixel(x, y)

				# Si había tinta oscura, arrastra hacia blanco pizarra; si estaba transparente,
				# sube opacidad de blanco pizarra para emborronar y borrar las letras del tutorial
				var base_r: float = prev.r if prev.a > 0.05 else BOARD_WHITE.r
				var base_g: float = prev.g if prev.a > 0.05 else BOARD_WHITE.g
				var base_b: float = prev.b if prev.a > 0.05 else BOARD_WHITE.b
				var out_a: float = clampf(prev.a + eff, 0.0, 1.0)
				var rgb_blend: float = clampf(eff * 1.15, 0.0, 1.0)
				var out_col := Color(
					lerpf(base_r, BOARD_WHITE.r, rgb_blend),
					lerpf(base_g, BOARD_WHITE.g, rgb_blend),
					lerpf(base_b, BOARD_WHITE.b, rgb_blend),
					out_a
				)
				image.set_pixel(x, y, out_col)
	return true


func get_pixel_at_uv(uv: Vector2) -> Color:
	if image == null:
		return Color(0.0, 0.0, 0.0, 0.0)
	var p: Vector2 = _uv_to_px(uv)
	var x: int = clampi(int(round(p.x)), 0, width - 1)
	var y: int = clampi(int(round(p.y)), 0, height - 1)
	return image.get_pixel(x, y)


func _uv_to_px(uv: Vector2) -> Vector2:
	return Vector2(
		clampf(uv.x, 0.0, 1.0) * float(width - 1),
		clampf(uv.y, 0.0, 1.0) * float(height - 1)
	)
