## Makes the Android launcher icons from icon.svg (run once when the icon changes):
##   godot --headless --path . --script res://tools/make_android_icons.gd
extends SceneTree

func _init() -> void:
	var svg := FileAccess.get_file_as_bytes("res://icon.svg")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://icons/android"))
	# Regular icon, 192 px.
	var main := Image.new()
	main.load_svg_from_buffer(svg, 192.0 / 128.0)
	main.save_png("res://icons/android/icon_192.png")
	# Adaptive icon: Android crops it to a circle or squircle and only the middle
	# 66% is always visible, so the barn goes in the middle of a 432 px canvas
	# and the background is the icon's green.
	var green := Color("#6f9a3a")
	var bg := Image.create(432, 432, false, Image.FORMAT_RGBA8)
	bg.fill(green)
	bg.save_png("res://icons/android/icon_background_432.png")
	var art := Image.new()
	art.load_svg_from_buffer(svg, 264.0 / 128.0)
	var fg := Image.create(432, 432, false, Image.FORMAT_RGBA8)
	fg.fill(Color(0, 0, 0, 0))
	fg.blit_rect(art, Rect2i(0, 0, 264, 264), Vector2i(84, 84))
	fg.save_png("res://icons/android/icon_foreground_432.png")
	print("android icons written")
	quit()
