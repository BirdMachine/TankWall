extends Node3D

@export var fish_scene: PackedScene
@export_range(1, 3) var fish_count := 1
@export var background_mode := "solid" # solid, image, video, gif_frames
@export var solid_background := Color(0.02, 0.05, 0.09, 1.0)
@export var background_file := "" # user-selected file copied into user://backgrounds
@export var depth_range := 1.25

var fish_nodes: Array[Node3D] = []
var fish_speed := 0.78
var fish_turn_rate := 1.05
var fish_visual_scale := 1.0
var fish_animation_rate := 1.0
var fish_tint := Color.WHITE
var care
var play_mode := false
var touch_held := false
var companion_save_path := "user://companion.json"
var fish_model_variant := 0
var wallpaper_mode := false
var low_memory_mode := false
var wallpaper_mode_override := false # repeatable desktop/service-state testing
var wallpaper_bridge
var tank_room: Node3D
var pond_camera: Camera3D
var backdrop: CanvasLayer
var frame_meter: CanvasLayer
var room_layout_key := ""
var depth_lighting_key := ""
var fill_light: DirectionalLight3D
const Style = preload("res://scripts/AquariumStyle.gd")

func _ready() -> void:
	RenderingServer.set_default_clear_color(solid_background)
	_load_user_settings()
	fish_count = 1
	wallpaper_bridge = preload("res://scripts/WallpaperBridge.gd").new()
	add_child(wallpaper_bridge)
	wallpaper_mode = wallpaper_mode_override or wallpaper_bridge.wallpaper
	Engine.max_fps = 60 if wallpaper_mode else 120
	Engine.physics_ticks_per_second = 60
	care = preload("res://scripts/PetCompanion.gd").new()
	care.name = "Companion"
	care.save_path = companion_save_path
	care.read_only = wallpaper_mode
	add_child(care)
	care.delight.connect(_celebrate)
	fish_model_variant = care.state.model_variant
	pond_camera = Camera3D.new()
	pond_camera.name = "PondCamera"
	pond_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	pond_camera.keep_aspect = Camera3D.KEEP_HEIGHT
	add_child(pond_camera)
	backdrop = preload("res://scripts/AquariumBackdrop.gd").new()
	add_child(backdrop)
	frame_meter = preload("res://scripts/FrameMeter.gd").new()
	add_child(frame_meter)
	apply_render_rate()
	_spawn_fish()
	care._apply_rest()
	tank_room = preload("res://scripts/TankRoom.gd").new()
	add_child(tank_room)
	apply_companion_view()
	get_viewport().size_changed.connect(_on_viewport_size_changed)
	if OS.has_feature("native_fin_check"):
		var native_probe = preload("res://tests/NativeFinSmoke.gd").new()
		add_child(native_probe)
	print("TamoTank: ", "wallpaper" if wallpaper_mode else "companion", " ready; view=", care.state.view_mode)
	if wallpaper_mode and not DisplayServer.get_name() == "headless":
		RenderingServer.frame_post_draw.connect(func(): print("TamoTank: wallpaper frame drawn; viewport=", get_viewport().get_visible_rect().size), CONNECT_ONE_SHOT)

func _celebrate() -> void:
	if wallpaper_mode or fish_nodes.is_empty():
		return
	var bubbles := preload("res://scripts/WaterSparkles.gd").new()
	add_child(bubbles)
	bubbles.position = fish_nodes[0].position

func _process(delta: float) -> void:
	if play_mode and touch_held and care:
		care.follow_for(delta)

func _spawn_fish() -> void:
	for node in fish_nodes:
		remove_child(node)
		node.queue_free()
	fish_nodes.clear()
	var count := clampi(fish_count, 1, 3)
	for i in count:
		var fish := fish_scene.instantiate() as Node3D
		fish.model_variant = fish_model_variant
		fish.whole_fish_study = care != null and care.state.motion_profile == "fluid" and fish_model_variant < 2 and preload("res://scripts/GusaiRigAdapter.gd").available(fish_model_variant)
		add_child(fish)
		fish.position = Vector3(-(count - 1) * 0.35 + i * 0.7, 0.15 * i, 0)
		fish.set("lane", i)
		fish_nodes.append(fish)
		_apply_fish_settings(fish)
	_configure_swim_bounds()
	configure_brains()
	apply_fin_motion()
	if care:
		care._apply_appearance()
		care._apply_rest()

func configure_brains() -> void:
	if care == null:
		return
	for fish in fish_nodes:
		if fish.brain == null:
			fish.brain = preload("res://scripts/FishBrain.gd").new()
			fish.add_child(fish.brain)
		fish.brain.configure(care.state.personality, int(care.state.adopted_at * 1000.0))
		var calmness := 0.80 if care.state.personality == "calm" else 0.68 if care.state.personality == "dreamy" else 1.0
		fish.set_cruise_speed(fish_speed * calmness)
		fish.set_animation_rate(fish_animation_rate * lerpf(0.75, 1.0, calmness))
		fish.retarget_time = 0.0

func _apply_fish_settings(fish: Node3D) -> void:
	if fish.has_method("set_cruise_speed"):
		fish.set_cruise_speed(fish_speed)
	if fish.has_method("set_turn_rate"):
		fish.set_turn_rate(fish_turn_rate)
	if fish.has_method("set_visual_scale"):
		fish.set_visual_scale(fish_visual_scale)
	if fish.has_method("set_animation_rate"):
		fish.set_animation_rate(fish_animation_rate)
	if fish.has_method("set_body_tint"):
		fish.set_body_tint(fish_tint)

func _on_viewport_size_changed() -> void:
	call_deferred("_configure_swim_bounds")

func _configure_swim_bounds() -> void:
	if fish_nodes.is_empty():
		return
	var rect := get_viewport().get_visible_rect()
	var points: Array[Vector3] = []
	var top := rect.size.y * 0.18
	var bottom := rect.size.y * 0.86
	var left := 0.0
	var right := rect.size.x
	if rect.size.x > rect.size.y:
		top = rect.size.y * 0.06
		bottom = rect.size.y * 0.94
		left = rect.size.x * 0.31
		right = rect.size.x * 0.70
	if wallpaper_mode:
		top = 0
		bottom = rect.size.y
		left = 0
		right = rect.size.x
	for screen_point in [
		Vector2(left, top),
		Vector2(right, top),
		Vector2(left, bottom),
		Vector2(right, bottom),
	]:
		var p = _screen_to_plane(screen_point, 0.0)
		if p != null:
			points.append(p)
	if points.size() < 4:
		return

	var min_x := points[0].x
	var max_x := points[0].x
	var min_y := points[0].y
	var max_y := points[0].y
	for p in points:
		min_x = minf(min_x, p.x)
		max_x = maxf(max_x, p.x)
		min_y = minf(min_y, p.y)
		max_y = maxf(max_y, p.y)

	# Keep the fish's center slightly inside the screen while allowing fins to
	# disappear beyond the edge, as in Betta 120Hz. This automatically expands
	# in landscape instead of trapping the fish in a narrow portrait-sized box.
	var margin_x := maxf(0.42, (max_x - min_x) * 0.055)
	var margin_y := maxf(0.36, (max_y - min_y) * 0.07)
	var bounds_min := Vector3(min_x + margin_x, min_y + margin_y, -depth_range)
	var bounds_max := Vector3(max_x - margin_x, max_y - margin_y, depth_range)
	for fish in fish_nodes:
		if fish.has_method("set_swim_bounds"):
			fish.set_swim_bounds(bounds_min, bounds_max)
	_refresh_tank_room()
	_update_pond_framing()

func apply_companion_view() -> void:
	if care == null:
		return
	var colour: Color = care.state.world_colour()
	if care.state.resting:
		colour = colour.darkened(0.60)
	solid_background = colour
	var environment: Environment = $WorldEnvironment.environment
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = colour
	if backdrop:
		if care.state.view_mode == "showcase" and care.state.backdrop_kind == "image" and backdrop.apply_image(care.state.backdrop_key, care.state.backdrop_fit, care.state.resting, colour):
			environment.background_mode = Environment.BG_CANVAS
			environment.background_canvas_max_layer = -1
		elif care.state.view_mode == "showcase" and care.state.backdrop_kind == "gradient":
			backdrop.apply_gradient(Color.html(care.state.gradient_top), Color.html(care.state.gradient_middle), Color.html(care.state.gradient_bottom), care.state.gradient_shape, care.state.resting)
			environment.background_mode = Environment.BG_CANVAS
			environment.background_canvas_max_layer = -1
		else:
			backdrop.clear_image()
	RenderingServer.set_default_clear_color(colour)
	_refresh_tank_room()
	_apply_camera_view()

func _refresh_tank_room() -> void:
	if tank_room == null or care == null or fish_nodes.is_empty():
		return
	tank_room.visible = care.state.view_mode == "tank"
	if not tank_room.visible:
		return
	var pet = fish_nodes[0]
	var key := str(pet.swim_bounds_min) + str(pet.swim_bounds_max) + solid_background.to_html()
	if key != room_layout_key:
		room_layout_key = key
		tank_room.build(pet.swim_bounds_min, pet.swim_bounds_max, solid_background)

func set_view_mode(mode: String) -> void:
	care.state.view_mode = "tank" if mode == "tank" else "showcase"
	apply_companion_view()
	care._finish("A little room with a view." if mode == "tank" else "Just your fish and a quiet backwall.")

func set_backwall(colour: Color) -> void:
	if care.state.view_mode == "tank":
		care.state.tank_backwall = colour.to_html()
	else:
		care.state.backwall = colour.to_html()
	apply_companion_view()
	care.queue_preferences_save()
	care.changed.emit()

func set_model_variant(index: int) -> void:
	care.state.model_variant = clampi(index, 0, 2)
	fish_model_variant = care.state.model_variant
	_spawn_fish()
	care._finish("A lovely new silhouette.")

func set_personality(kind: String) -> void:
	care.state.personality = kind
	configure_brains()
	care._finish("A little %s soul." % kind)

func apply_fin_motion() -> void:
	if care == null:
		return
	for fish in fish_nodes:
		if fish.rig_adapter and fish.rig_adapter.get("fin_physics") != null:
			fish.rig_adapter.live_fins = care.state.live_fins
			fish.rig_adapter.fin_freedom = care.state.fin_freedom
			fish.rig_adapter.fin_backend = care.state.fin_backend

func set_fin_motion(enabled: bool) -> void:
	care.state.live_fins = enabled
	apply_fin_motion()
	care.save()
	care.changed.emit()

func set_fin_freedom(value: float) -> void:
	care.state.fin_freedom = clampf(value, 0.5, 2.2)
	apply_fin_motion()
	care.save()
	care.changed.emit()

func _unhandled_input(event: InputEvent) -> void:
	var hud = get_node_or_null("AeroHUD")
	if hud and hud.modal and hud.modal.visible:
		return
	if not play_mode:
		if (event is InputEventScreenTouch and event.pressed) or (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
			for fish in fish_nodes:
				var point = _screen_to_fish_plane(event.position, fish.position)
				if point != null and fish.brain and not fish.resting:
					fish.brain.notice(point)
					fish.retarget_time = minf(fish.retarget_time, 0.6)
		return
	if event is InputEventScreenTouch:
		if event.pressed:
			_set_touch_target(event.position, true)
		else:
			_clear_touch_target()
	elif event is InputEventScreenDrag:
		_set_touch_target(event.position, true)
	elif event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				_set_touch_target(event.position, true)
			else:
				_clear_touch_target()
	elif event is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_set_touch_target(event.position, true)

func _set_touch_target(screen_pos: Vector2, active: bool) -> void:
	touch_held = active
	if care and not care.pellets.is_empty():
		return
	# Preserve the fish's current depth while steering toward the touched x/y.
	# This avoids every touch collapsing the animal onto the z=0 plane.
	for fish in fish_nodes:
		var world_target = _screen_to_fish_plane(screen_pos, fish.position)
		if world_target != null and fish.has_method("set_follow_target"):
			fish.set_follow_target(world_target, active)

func _clear_touch_target() -> void:
	touch_held = false
	for fish in fish_nodes:
		if fish.has_method("clear_follow_target"):
			fish.clear_follow_target()

func _screen_to_plane(screen_pos: Vector2, z_value: float):
	var camera := $Camera3D as Camera3D
	var ray_origin := camera.project_ray_origin(screen_pos)
	var ray_direction := camera.project_ray_normal(screen_pos)
	var tank_plane := Plane(Vector3(0, 0, 1), z_value)
	return tank_plane.intersects_ray(ray_origin, ray_direction)

# --- Live settings API -----------------------------------------------------
# These methods are intentionally small and stable. The HUD uses them now;
# later the Android BroadcastReceiver/Tasker/KWGT bridge can call the same API.

func set_fish_speed(value: float) -> void:
	fish_speed = clampf(value, 0.25, 1.8)
	for fish in fish_nodes:
		if fish.has_method("set_cruise_speed"):
			fish.set_cruise_speed(fish_speed)

func set_fish_turn_rate(value: float) -> void:
	fish_turn_rate = clampf(value, 0.35, 2.6)
	for fish in fish_nodes:
		if fish.has_method("set_turn_rate"):
			fish.set_turn_rate(fish_turn_rate)

func set_fish_size(value: float) -> void:
	fish_visual_scale = clampf(value, 0.45, 1.7)
	for fish in fish_nodes:
		if fish.has_method("set_visual_scale"):
			fish.set_visual_scale(fish_visual_scale)
	_update_pond_framing()

func set_fish_animation_rate(value: float) -> void:
	fish_animation_rate = clampf(value, 0.35, 1.8)
	for fish in fish_nodes:
		if fish.has_method("set_animation_rate"):
			fish.set_animation_rate(fish_animation_rate)

func set_fish_tint(value: Color) -> void:
	fish_tint = value
	for fish in fish_nodes:
		if fish.has_method("set_body_tint"):
			fish.set_body_tint(fish_tint)

func set_depth_range(value: float) -> void:
	depth_range = clampf(value, 0.4, 3.2)
	_configure_swim_bounds()

func set_background_color(value: Color) -> void:
	solid_background = value
	RenderingServer.set_default_clear_color(value)

func set_light_energy(value: float) -> void:
	var light := $DirectionalLight3D as DirectionalLight3D
	light.light_energy = clampf(value, 0.1, 6.0)

func _load_user_settings() -> void:
	var path := "user://settings.json"
	if not FileAccess.file_exists(path):
		return
	var text := FileAccess.get_file_as_string(path)
	var parsed = JSON.parse_string(text)
	if typeof(parsed) == TYPE_DICTIONARY:
		fish_count = int(parsed.get("fish_count", fish_count))
		background_mode = str(parsed.get("background_mode", background_mode))
		background_file = str(parsed.get("background_file", background_file))

func apply_fish_colours() -> void:
	if care == null:
		return
	for fish in fish_nodes:
		if fish.rig_adapter and fish.rig_adapter.has_method("set_colour_style"):
			fish.rig_adapter.set_colour_style(care.state.style.fish)

func apply_fish_shape() -> void:
	if care == null: return
	for fish in fish_nodes:
		if fish.rig_adapter and fish.rig_adapter.has_method("set_eye_scale"):
			fish.rig_adapter.set_eye_scale(care.state.eye_scale)
		if fish.rig_adapter and fish.rig_adapter.has_method("set_iris_style"):
			fish.rig_adapter.set_iris_style(Color.html(care.state.iris_colour),care.state.iris_amount)

func set_iris_colour(colour: Color) -> void:
	care.state.iris_colour = colour.to_html(false)+"ff"
	if care.state.iris_amount <= 0.001: care.state.iris_amount=0.92
	apply_fish_shape()
	care.queue_preferences_save()
	care.changed.emit()

func set_iris_amount(value: float) -> void:
	care.state.iris_amount = clampf(value,0.0,1.0) if is_finite(value) else 0.0
	apply_fish_shape()
	care.queue_preferences_save()
	care.changed.emit()

func set_iris_preset(name: String) -> void:
	var presets: Dictionary=preload("res://scripts/IrisStyle.gd").PRESETS
	if name=="Original":
		set_iris_amount(0.0)
	elif name in presets:
		care.state.iris_colour=presets[name]+"ff"
		set_iris_amount(0.92)

func set_eye_scale(value: float) -> void:
	care.state.eye_scale = clampf(value, 1.0, 1.24) if is_finite(value) else 1.0
	apply_fish_shape()
	care.queue_preferences_save()
	care.changed.emit()

func apply_lighting() -> void:
	if care == null:
		return
	var settings: Dictionary = care.state.style.lights
	var restful := 0.2 if care.state.resting else 1.0
	var light := $DirectionalLight3D as DirectionalLight3D
	light.light_color = Color.html(settings.key)
	light.light_energy = settings.energy * restful
	light.rotation_degrees = Vector3(-settings.elevation, settings.yaw, 0)
	light.shadow_enabled = settings.shadows
	light.shadow_opacity = settings.shadow_strength
	light.shadow_bias = 0.08
	light.shadow_normal_bias = 1.0
	light.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	light.directional_shadow_max_distance = 20.0
	var environment: Environment = $WorldEnvironment.environment
	environment.ssao_enabled = settings.occlusion
	environment.ssao_radius = settings.occlusion_radius
	environment.ssao_intensity = settings.occlusion_strength
	environment.ambient_light_color = Color.html(settings.ambient_colour)
	var depth_key := str(settings.occlusion) + str(settings.shadows)
	if depth_key != depth_lighting_key:
		depth_lighting_key = depth_key
		print("TamoTank: depth lighting applied; occlusion=", settings.occlusion, " shadows=", settings.shadows)
	if fill_light == null:
		fill_light = DirectionalLight3D.new()
		fill_light.name = "ColourFillLight"
		add_child(fill_light)
	fill_light.light_color = Color.html(settings.fill)
	fill_light.light_energy = settings.fill_energy * restful
	fill_light.visible = settings.fill_energy > 0.0
	fill_light.rotation_degrees = Vector3(-15, settings.yaw - 125, 0)
	$WorldEnvironment.environment.ambient_light_energy = settings.ambient * restful

func set_style_value(section: String, key: String, value: Variant) -> void:
	if section not in care.state.style or key not in care.state.style[section]:
		return
	care.state.style[section][key] = value
	_commit_style(section)

func _commit_style(section: String) -> void:
	care.state.style = Style.sanitize(care.state.style)
	if section == "fish":
		care.state.look = 0
		care._apply_appearance()
	else:
		apply_lighting()
	care.queue_preferences_save()
	care.changed.emit()

func choose_palette(palette_name: String) -> void:
	var prior: Dictionary=care.state.style.fish
	var next := Style.palette(palette_name)
	# Colour and physical surface finish are independent controls.
	next.surface_smooth=prior.surface_smooth
	next.surface_detail=prior.surface_detail
	care.state.style.fish = next
	_commit_style("fish")

func choose_finish(preset: String) -> void:
	if preset not in Style.FINISH_PRESETS: return
	var settings: Array=Style.FINISH_PRESETS[preset]
	care.state.style.fish.surface_smooth=settings[0]
	care.state.style.fish.surface_detail=settings[1]
	_commit_style("fish")

func reset_lighting() -> void:
	care.state.style.lights = Style.LIGHTS.duplicate()
	_commit_style("lights")

func randomise_fish() -> void:
	var hue := randf()
	care.state.style.fish.merge({"enabled": true,
		"base": Color.from_hsv(hue, randf_range(0.45, 0.85), randf_range(0.7, 1.0)).to_html(),
		"details": Color.from_hsv(fposmod(hue + randf_range(0.18, 0.55), 1.0), 0.65, 1.0).to_html(),
		"shimmer": Color.from_hsv(hue, 0.25, 1.0).to_html(), "shimmer_amount": 0.28}, true)
	_commit_style("fish")

func choose_lighting(preset_name: String) -> void:
	care.state.style.lights = Style.lighting(preset_name)
	_commit_style("lights")

func set_fin_backend(value: String) -> void:
	care.state.fin_backend = "cloth" if value == "cloth" else "water"
	apply_fin_motion()
	care.queue_preferences_save()
	care.changed.emit()

# An explicit experimental motion choice uses the same resident and care
# preferences. Recreate the adapter because it captures a different rig pose.
func refresh_motion_profile() -> void:
	var old_position := Vector3.ZERO
	var old_heading := Vector3.RIGHT
	var old_orientation := Quaternion.IDENTITY
	var old_speed := 0.0
	var old_target := Vector3.ZERO
	var old_follow := false
	var old_follow_target := Vector3.ZERO
	if not fish_nodes.is_empty():
		var old = fish_nodes[0]
		old_position = old.position
		old_heading = old.heading
		old_orientation = old.quaternion
		old_speed = old.speed
		old_target = old.wander_target
		old_follow = old.follow_active
		old_follow_target = old.follow_target
	_spawn_fish()
	if not fish_nodes.is_empty():
		var fish = fish_nodes[0]
		fish.position = fish._clamp_to_bounds(old_position)
		fish.heading = old_heading
		fish.quaternion = old_orientation
		fish.speed = old_speed
		fish.wander_target = fish._clamp_to_bounds(old_target)
		if old_follow: fish.set_follow_target(old_follow_target)

func set_motion_profile(value: String) -> void:
	var profile := "fluid" if value == "fluid" else "classic"
	if profile == care.state.motion_profile: return
	care.state.motion_profile = profile
	refresh_motion_profile()
	care.queue_preferences_save()
	care.changed.emit()

func apply_render_rate() -> void:
	var rate := 60 if wallpaper_mode else 120
	if care != null:
		match care.state.wallpaper_rate if wallpaper_mode else care.state.foreground_rate:
			"eco": rate = 30
			"balanced": rate = 60
			"display":
				var refresh := DisplayServer.screen_get_refresh_rate()
				rate = clampi(roundi(refresh), 30, 144) if is_finite(refresh) and refresh > 0.0 else 120
	if low_memory_mode: rate = mini(rate, 30)
	Engine.max_fps = rate
	# A high render cap alone is not high-frequency movement. Keep physics
	# at least 60 Hz, and raise it with the opt-in display rate.
	Engine.physics_ticks_per_second = maxi(60, rate)
	if frame_meter and care:
		frame_meter.set_enabled(care.state.show_frame_meter)

func set_foreground_rate(value: String) -> void:
	care.state.foreground_rate = value if value in ["eco", "balanced", "display"] else "display"
	apply_render_rate()
	care.queue_preferences_save()
	care.changed.emit()

func set_frame_meter(value: bool) -> void:
	care.state.show_frame_meter = value
	frame_meter.set_enabled(value)
	care.queue_preferences_save()
	care.changed.emit()

func set_wallpaper_rate(value: String) -> void:
	care.state.wallpaper_rate = value if value in ["eco", "balanced", "display"] else "balanced"
	apply_render_rate()
	care.queue_preferences_save()
	care.changed.emit()

# Camera choice is independent of the tank/backwall choice. Preserve the
# same world, fish, care history and side-camera swimming bounds.
func active_scene_camera() -> Camera3D:
	if care and care.state.camera_view == "pond" and is_instance_valid(pond_camera):
		return pond_camera
	return $Camera3D

func _update_pond_framing() -> void:
	if not is_instance_valid(pond_camera) or fish_nodes.is_empty(): return
	var fish = fish_nodes[0]
	var lo: Vector3 = fish.swim_bounds_min
	var hi: Vector3 = fish.swim_bounds_max
	var centre: Vector3 = (lo + hi) * 0.5
	pond_camera.position = Vector3(centre.x, hi.y + 9.0, centre.z)
	pond_camera.look_at(centre, Vector3.FORWARD)
	var rect := get_viewport().get_visible_rect()
	var aspect := maxf(rect.size.x / maxf(rect.size.y, 1.0), 0.1)
	# Allow for the body trailing behind its head/pivot at screen edges.
	var padding := 1.65 * fish_visual_scale
	pond_camera.size = maxf(hi.z-lo.z+2.0*padding,(hi.x-lo.x+2.0*padding)/aspect)

func _apply_camera_view() -> void:
	if not is_instance_valid(pond_camera): return
	_update_pond_framing()
	var hud = get_node_or_null("AeroHUD")
	if hud and hud.preview_page: return
	active_scene_camera().make_current()

func set_camera_view(mode: String) -> void:
	care.state.camera_view = "pond" if mode == "pond" else "side"
	_clear_touch_target()
	_apply_camera_view()
	care.queue_preferences_save()
	care.changed.emit()

func _screen_to_fish_plane(screen_pos: Vector2, fish_position: Vector3):
	if care and care.state.camera_view == "pond" and is_instance_valid(pond_camera):
		var ray_origin := pond_camera.project_ray_origin(screen_pos)
		var ray_direction := pond_camera.project_ray_normal(screen_pos)
		return Plane(Vector3.UP, fish_position.y).intersects_ray(ray_origin,ray_direction)
	return _screen_to_plane(screen_pos, fish_position.z)

func import_backdrop(path: String) -> bool:
	if care == null or care.read_only: return false
	var imported := preload("res://scripts/AquariumBackdrop.gd").import_image(path)
	if not imported.ok:
		care.message.emit(imported.error)
		return false
	care.state.backdrop_key = imported.key
	care.state.backdrop_kind = "image"
	apply_companion_view()
	care.queue_preferences_save()
	care.changed.emit()
	return true

func set_backdrop_kind(kind: String) -> void:
	care.state.backdrop_kind = "image" if kind == "image" and not care.state.backdrop_key.is_empty() else "gradient" if kind == "gradient" else "solid"
	apply_companion_view()
	care.queue_preferences_save()
	care.changed.emit()

func set_gradient_colour(key: String, colour: Color) -> void:
	if key not in ["gradient_top", "gradient_middle", "gradient_bottom"]: return
	care.state.set(key, colour.to_html(false)+"ff")
	apply_companion_view()
	care.queue_preferences_save()
	care.changed.emit()

func set_gradient_shape(shape: String) -> void:
	if shape not in ["vertical", "diagonal", "halo"]: return
	care.state.gradient_shape = shape
	apply_companion_view()
	care.queue_preferences_save()
	care.changed.emit()

func set_gradient_preset(preset: String) -> void:
	var presets: Dictionary = preload("res://scripts/AquariumBackdrop.gd").GRADIENT_PRESETS
	if preset not in presets: return
	var colours: Array = presets[preset]
	care.state.gradient_top = colours[0]+"ff"
	care.state.gradient_middle = colours[1]+"ff"
	care.state.gradient_bottom = colours[2]+"ff"
	care.state.backdrop_kind = "gradient"
	apply_companion_view()
	care.queue_preferences_save()
	care.changed.emit()
	_refresh_backdrop_picker_controls()

func set_backdrop_fit(fit: String) -> void:
	care.state.backdrop_fit = "contain" if fit == "contain" else "cover"
	apply_companion_view()
	care.queue_preferences_save()
	care.changed.emit()

func choose_backdrop_file() -> void:
	if care == null or care.read_only: return
	var dialog := FileDialog.new()
	dialog.access = FileDialog.ACCESS_FILESYSTEM
	dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	dialog.use_native_dialog = true
	dialog.filters = PackedStringArray(["*.png ; PNG ; image/png","*.jpg,*.jpeg ; JPEG ; image/jpeg","*.webp ; WebP ; image/webp"])
	add_child(dialog)
	dialog.file_selected.connect(func(path):
		import_backdrop(path)
		dialog.queue_free()
		_refresh_backdrop_picker_controls())
	dialog.canceled.connect(func():
		dialog.queue_free()
		_refresh_backdrop_picker_controls())
	dialog.popup_centered_ratio(0.85)

func _refresh_backdrop_picker_controls() -> void:
	var hud = get_node_or_null("AeroHUD")
	if hud and hud.page_key=="Your world" and hud.modal.visible:
		hud._show_world()
