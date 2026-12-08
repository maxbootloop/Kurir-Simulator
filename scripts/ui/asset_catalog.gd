class_name AssetCatalog
extends RefCounted

const ICON_DIR := "res://assets/icons/"
const STICKER_DIR := "res://assets/stickers/"

static var _cache: Dictionary = {}
static var _initialized_disk: bool = false


static func get_package_icon_id(category: String) -> String:
	match category:
		"Minuman":
			return "pkg_boba"
		"Makanan":
			return "pkg_nasi"
		"Belanja":
			return "pkg_belanja"
		_:
			return "pkg_kardus"


static func get_package_texture(category: String) -> Texture2D:
	var icon_id := get_package_icon_id(category)
	return _get_or_build_texture(ICON_DIR, icon_id)


static func get_sticker_texture(sticker_id: String) -> Texture2D:
	var clean_id := sticker_id if sticker_id != "" else "ev_happy"
	return _get_or_build_texture(STICKER_DIR, clean_id)


static func _get_or_build_texture(folder: String, item_id: String) -> Texture2D:
	var key := folder + item_id
	if _cache.has(key):
		return _cache[key]

	var res_path := "%s%s.png" % [folder, item_id]
	if ResourceLoader.exists(res_path):
		var loaded := load(res_path) as Texture2D
		if loaded:
			_cache[key] = loaded
			return loaded

	var img := _generate_procedural_image(item_id)
	_save_starter_png_if_missing(folder, res_path, img)
	var tex := ImageTexture.create_from_image(img)
	_cache[key] = tex
	return tex


static func _save_starter_png_if_missing(folder: String, res_path: String, img: Image) -> void:
	if not _initialized_disk:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(ICON_DIR))
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(STICKER_DIR))
		_initialized_disk = true

	var abs_path := ProjectSettings.globalize_path(res_path)
	if not FileAccess.file_exists(abs_path):
		img.save_png(abs_path)


static func _generate_procedural_image(item_id: String) -> Image:
	var img := Image.create(128, 128, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))

	match item_id:
		"pkg_boba":
			# Sedotan
			_fill_rect(img, 60, 10, 10, 32, Color(0.95, 0.25, 0.35))
			# Tutup & Gelas Boba
			_fill_rect(img, 36, 36, 56, 8, Color(0.95, 0.95, 0.98))
			_fill_rect(img, 40, 44, 48, 66, Color(0.82, 0.62, 0.42))
			_fill_rect(img, 44, 48, 40, 56, Color(0.90, 0.74, 0.54))
			# Mutiara Boba di dasar gelas
			for bx in [48, 58, 68, 76, 53, 64, 73]:
				var by := 96 if bx % 2 == 0 else 88
				_fill_circle(img, bx, by, 4, Color(0.18, 0.11, 0.08))
		"pkg_nasi":
			# Uap hangat di atas kotak
			_fill_rect(img, 46, 18, 5, 16, Color(1.0, 1.0, 1.0, 0.75))
			_fill_rect(img, 62, 14, 5, 18, Color(1.0, 1.0, 1.0, 0.75))
			_fill_rect(img, 78, 18, 5, 16, Color(1.0, 1.0, 1.0, 0.75))
			# Kotak Nasi / Lunchbox
			_fill_rect(img, 24, 46, 80, 52, Color(0.98, 0.96, 0.90))
			_fill_rect(img, 24, 62, 80, 10, Color(0.95, 0.35, 0.15))
			_fill_rect(img, 28, 40, 72, 8, Color(1.0, 0.82, 0.25))
		"pkg_belanja":
			# Gagang Tas Belanja
			_fill_rect(img, 42, 22, 8, 24, Color(0.2, 0.75, 0.4))
			_fill_rect(img, 78, 22, 8, 24, Color(0.2, 0.75, 0.4))
			# Sayur & Roti menyembul
			_fill_circle(img, 50, 44, 12, Color(0.25, 0.82, 0.3))
			_fill_circle(img, 74, 44, 11, Color(0.95, 0.65, 0.2))
			# Badan Kantong
			_fill_rect(img, 30, 46, 68, 64, Color(0.98, 0.85, 0.22))
			_fill_rect(img, 30, 46, 68, 8, Color(0.88, 0.72, 0.12))
		"pkg_kardus":
			# Kardus Paket E-Commerce
			_fill_rect(img, 26, 32, 76, 72, Color(0.76, 0.54, 0.32))
			_fill_rect(img, 26, 32, 76, 14, Color(0.84, 0.64, 0.42))
			# Lakban & Resi
			_fill_rect(img, 58, 32, 12, 72, Color(0.95, 0.85, 0.55))
			_fill_rect(img, 34, 54, 20, 16, Color(0.96, 0.96, 0.96))
		_:
			# Stiker Reaksi Melingkar dengan Border Putih Tebal
			var bg_col := Color(0.2, 0.78, 0.42)
			var mood := "happy"
			match item_id:
				"drop_perfect", "ev_lucky":
					bg_col = Color(1.0, 0.78, 0.15)
					mood = "star"
				"drop_ok", "ev_happy":
					bg_col = Color(0.22, 0.78, 0.45)
					mood = "happy"
				"ev_sweat":
					bg_col = Color(0.25, 0.65, 0.95)
					mood = "sweat"
				"drop_bad", "ev_angry":
					bg_col = Color(0.92, 0.26, 0.24)
					mood = "angry"
				"ev_sad":
					bg_col = Color(0.45, 0.48, 0.62)
					mood = "sad"

			_fill_circle(img, 64, 64, 58, Color.WHITE)
			_fill_circle(img, 64, 64, 51, bg_col)
			_draw_sticker_face(img, mood)

	return img


static func _draw_sticker_face(img: Image, mood: String) -> void:
	var ink := Color(0.12, 0.12, 0.15)
	# Mata
	if mood == "star":
		_fill_circle(img, 46, 52, 8, Color.WHITE)
		_fill_circle(img, 82, 52, 8, Color.WHITE)
		_fill_circle(img, 46, 52, 4, ink)
		_fill_circle(img, 82, 52, 4, ink)
	else:
		_fill_circle(img, 46, 54, 6, ink)
		_fill_circle(img, 82, 54, 6, ink)

	# Alis / Keringat
	if mood == "angry":
		_fill_rect(img, 36, 40, 18, 5, ink)
		_fill_rect(img, 74, 40, 18, 5, ink)
	elif mood == "sweat":
		_fill_circle(img, 96, 42, 6, Color(0.75, 0.95, 1.0))

	# Mulut
	if mood in ["star", "happy"]:
		_fill_rect(img, 46, 76, 36, 8, ink)
		_fill_rect(img, 50, 82, 28, 6, Color(0.95, 0.35, 0.4))
	elif mood == "sweat":
		_fill_rect(img, 50, 78, 28, 6, ink)
	else:
		_fill_rect(img, 46, 82, 36, 6, ink)
		_fill_rect(img, 44, 86, 6, 6, ink)
		_fill_rect(img, 78, 86, 6, 6, ink)


static func _fill_rect(img: Image, x0: int, y0: int, w: int, h: int, col: Color) -> void:
	for y in range(maxi(0, y0), mini(img.get_height(), y0 + h)):
		for x in range(maxi(0, x0), mini(img.get_width(), x0 + w)):
			img.set_pixel(x, y, col)


static func _fill_circle(img: Image, cx: int, cy: int, r: int, col: Color) -> void:
	var r2 := r * r
	for y in range(maxi(0, cy - r), mini(img.get_height(), cy + r + 1)):
		for x in range(maxi(0, cx - r), mini(img.get_width(), cx + r + 1)):
			var dx := x - cx
			var dy := y - cy
			if dx * dx + dy * dy <= r2:
				img.set_pixel(x, y, col)