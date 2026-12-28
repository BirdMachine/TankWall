extends CanvasLayer
## Opt-in, read-only frame telemetry. Reports runtime engine FPS, not physical
## scanout. No logging in a hot loop; disabled has zero process work.
var label: Label
var elapsed := 0.0
func _ready():
	layer=8
	label=Label.new()
	label.name="FrameReading"
	label.mouse_filter=Control.MOUSE_FILTER_IGNORE
	label.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	label.add_theme_font_size_override("font_size", 13)
	label.add_theme_color_override("font_color",Color("e3f4ef"))
	label.add_theme_color_override("font_shadow_color",Color("10232b"))
	label.add_theme_constant_override("shadow_offset_x",1)
	label.add_theme_constant_override("shadow_offset_y",1)
	add_child(label)
	label.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	label.offset_top=8
	label.offset_right=-12
	set_enabled(false)

func set_enabled(value: bool):
	if not is_instance_valid(label): return
	label.visible=value
	set_process(value)
	if value: _read()

func _process(delta:float):
	elapsed+=delta
	if elapsed >= 0.75:
		elapsed=0.0
		_read()

func _read():
	var hz := DisplayServer.screen_get_refresh_rate()
	var display := "%dHz" % roundi(hz) if is_finite(hz) and hz > 0.0 else "display ?"
	label.text="%d FPS / %d target · %d sim · %s" % [Engine.get_frames_per_second(),Engine.max_fps,Engine.physics_ticks_per_second,display]
