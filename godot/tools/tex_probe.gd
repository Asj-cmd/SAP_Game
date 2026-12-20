extends SceneTree
## Scratch (PT20-6): per model scene, each textured surface's albedo texture as a
## histogram of linear luminance (10 bins) among grey texels (saturation < 0.12)
## and the share of coloured texels.
##   node autobuild/run_tool.mjs tex_probe -- res://art/props/x.glb [...]

var _frame: int = 0

func _process(_delta: float) -> bool:
	_frame += 1
	if _frame == 2:
		for path: String in OS.get_cmdline_user_args():
			if path.begins_with("res://"):
				_model(path)
		quit(0)
	return false

func _model(path: String) -> void:
	for piece: Array in ModelLod.pieces(path):
		var mesh: Mesh = piece[0]
		for s: int in mesh.get_surface_count():
			var mat: BaseMaterial3D = mesh.surface_get_material(s) as BaseMaterial3D
			if mat == null or mat.albedo_texture == null:
				continue
			var img: Image = mat.albedo_texture.get_image()
			if img == null:
				print("%s %s: no image" % [path.get_file(), mat.resource_name])
				continue
			if img.is_compressed():
				img.decompress()
			var bins: PackedInt32Array = PackedInt32Array()
			bins.resize(20)
			var coloured: int = 0
			var total: int = 0
			var raw_sum: float = 0.0
			var raw_n: int = 0
			var step: int = maxi(1, img.get_width() / 256)
			for y: int in range(0, img.get_height(), step):
				for x: int in range(0, img.get_width(), step):
					var c: Color = img.get_pixel(x, y)
					total += 1
					var hi: float = maxf(c.r, maxf(c.g, c.b))
					var lo: float = minf(c.r, minf(c.g, c.b))
					var sat: float = (hi - lo) / maxf(hi, 0.0001)
					if sat >= 0.12:
						coloured += 1
						continue
					raw_sum += c.r * 0.2126 + c.g * 0.7152 + c.b * 0.0722
					raw_n += 1
					var lin: Color = c.srgb_to_linear()
					var l: float = lin.r * 0.2126 + lin.g * 0.7152 + lin.b * 0.0722
					bins[mini(19, int(l * 20.0))] += 1
			print("%s %s: %dx%d albedo_color=%s rough=%.2f metal=%.2f coloured=%.1f%%" % [path.get_file(),
				mat.resource_name, img.get_width(), img.get_height(), mat.albedo_color.to_html(false),
				mat.roughness, mat.metallic, 100.0 * coloured / total])
			print("   grey texels' mean raw (sRGB) lum %.3f" % (raw_sum / maxf(1.0, raw_n)))
			var line: String = "   grey by linear lum (0.05 bins):"
			for b: int in bins:
				line += " %.1f" % (100.0 * b / total)
			print(line)
