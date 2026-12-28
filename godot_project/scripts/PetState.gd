extends RefCounted
## An additive companion history. Time away never removes progress or comfort.

var pet_name := "Miso"
var adopted_at := 0.0
var last_seen := 0.0
var bond := 0
var snacks := 0
var games := 0
var refreshes := 0
var resting := false
var look := 0
var visits := 1
var journal: Array = []
var view_mode := "showcase"
var camera_view := "side"
var backwall := "14313eff"
var backdrop_kind := "solid"
var backdrop_key := ""
var backdrop_fit := "cover"
# Legacy backwall holds the Flat solid color. The physical aquarium can keep
# its own color without discarding look choices when switching environments.
var tank_backwall := ""
var gradient_top := "163a4eff"
var gradient_middle := "594176ff"
var gradient_bottom := "101828ff"
var gradient_shape := "vertical"

func world_colour() -> Color:
	return Color.html(tank_backwall if view_mode == "tank" and Color.html_is_valid(tank_backwall) else backwall)

var model_variant := 0
var eye_scale := 1.0 # opt-in, modest rig-aware morphology
var iris_colour := "e4e8d0ff"
var iris_amount := 0.0
var personality := "curious"
var live_fins := true
var fin_freedom := 2.2
var fin_backend := "water"
var motion_profile := "classic"
var wallpaper_rate := "balanced"
# Foreground previously requested 120 FPS; default to detected display rate
# to preserve the high-refresh intent without forcing the wallpaper budget.
var foreground_rate := "display"
var show_frame_meter := false
var style := preload("res://scripts/AquariumStyle.gd").defaults()

func initialize(now: float) -> void:
	if tank_backwall.is_empty(): tank_backwall = backwall
	adopted_at = now
	last_seen = now
	remember("A little friendship begins.")

func remember(line: String) -> void:
	journal.push_front(line)
	journal = journal.slice(0, 8)

func level() -> int:
	return 1 + int(sqrt(float(bond) / 8.0))

func age_days(now: float) -> int:
	return maxi(0, int((now - adopted_at) / 86400.0))

func record_care(kind: String) -> void:
	match kind:
		"snack":
			snacks += 1
			bond += 3
			if snacks == 1:
				remember("Our first shared snack.")
		"play":
			games += 1
			bond += 2
			if games == 1:
				remember("Followed your finger for the first time.")
		"refresh":
			refreshes += 1
			bond += 1
			if refreshes == 1:
				remember("Made the water sparkle together.")

func to_data() -> Dictionary:
	return {"version": 1, "pet_name": pet_name, "adopted_at": adopted_at,
		"last_seen": last_seen, "bond": bond, "snacks": snacks, "games": games,
		"refreshes": refreshes, "resting": resting, "look": look,
		"visits": visits, "journal": journal, "view_mode": view_mode, "camera_view": camera_view,
		"backwall": backwall, "backdrop_kind": backdrop_kind, "backdrop_key": backdrop_key, "backdrop_fit": backdrop_fit, "tank_backwall": tank_backwall, "gradient_top": gradient_top, "gradient_middle": gradient_middle, "gradient_bottom": gradient_bottom, "gradient_shape": gradient_shape, "model_variant": model_variant, "eye_scale": eye_scale, "iris_colour": iris_colour, "iris_amount": iris_amount, "personality": personality,
		"live_fins": live_fins, "fin_freedom": fin_freedom, "fin_backend": fin_backend, "motion_profile": motion_profile, "wallpaper_rate": wallpaper_rate, "foreground_rate": foreground_rate, "show_frame_meter": show_frame_meter, "style": style.duplicate(true)}

func from_data(data: Dictionary, now: float) -> void:
	pet_name = str(data.get("pet_name", "Miso")).strip_edges().left(24)
	if pet_name.is_empty():
		pet_name = "Miso"
	adopted_at = clampf(float(data.get("adopted_at", now)), 0.0, now)
	last_seen = clampf(float(data.get("last_seen", now)), adopted_at, now)
	bond = maxi(0, int(data.get("bond", 0)))
	snacks = maxi(0, int(data.get("snacks", 0)))
	games = maxi(0, int(data.get("games", 0)))
	refreshes = maxi(0, int(data.get("refreshes", 0)))
	resting = bool(data.get("resting", false))
	look = clampi(int(data.get("look", 0)), 0, 3)
	visits = maxi(1, int(data.get("visits", 1)))
	view_mode = "tank" if str(data.get("view_mode", "showcase")) == "tank" else "showcase"
	camera_view = "pond" if str(data.get("camera_view", "side")) == "pond" else "side"
	backwall = str(data.get("backwall", "14313eff"))
	if not Color.html_is_valid(backwall):
		backwall = "14313eff"
	backdrop_kind = str(data.get("backdrop_kind", "solid"))
	if backdrop_kind not in ["solid", "image", "gradient"]:
		backdrop_kind = "solid"
	tank_backwall = str(data.get("tank_backwall", backwall))
	if not Color.html_is_valid(tank_backwall):
		tank_backwall = backwall
	gradient_top = _colour(data, "gradient_top", "163a4eff")
	gradient_middle = _colour(data, "gradient_middle", "594176ff")
	gradient_bottom = _colour(data, "gradient_bottom", "101828ff")
	gradient_shape = str(data.get("gradient_shape", "vertical"))
	if gradient_shape not in ["vertical", "diagonal", "halo"]:
		gradient_shape = "vertical"
	backdrop_key = str(data.get("backdrop_key", ""))
	if not preload("res://scripts/AquariumBackdrop.gd").key_valid(backdrop_key):
		backdrop_key = ""
		if backdrop_kind == "image": backdrop_kind = "solid"
	backdrop_fit = "contain" if str(data.get("backdrop_fit", "cover"))=="contain" else "cover"
	model_variant = clampi(int(data.get("model_variant", 0)), 0, 2)
	var requested_eye = data.get("eye_scale", 1.0)
	eye_scale = clampf(float(requested_eye), 1.0, 1.24) if (requested_eye is float or requested_eye is int) and is_finite(float(requested_eye)) else 1.0
	iris_colour = _colour(data, "iris_colour", "e4e8d0ff")
	var requested_iris = data.get("iris_amount", 0.0)
	iris_amount = clampf(float(requested_iris),0.0,1.0) if (requested_iris is float or requested_iris is int) and is_finite(float(requested_iris)) else 0.0
	personality = str(data.get("personality", "curious"))
	live_fins = bool(data.get("live_fins", true))
	fin_backend = "cloth" if str(data.get("fin_backend", "water")) == "cloth" else "water"
	motion_profile = "fluid" if str(data.get("motion_profile", "classic")) == "fluid" else "classic"
	wallpaper_rate = str(data.get("wallpaper_rate", "balanced"))
	if wallpaper_rate not in ["eco", "balanced", "display"]:
		wallpaper_rate = "balanced"
	foreground_rate = str(data.get("foreground_rate","display"))
	if foreground_rate not in ["eco","balanced","display"]: foreground_rate = "display"
	show_frame_meter = data.get("show_frame_meter",false) == true
	fin_freedom = clampf(float(data.get("fin_freedom", 2.2)), 0.5, 2.2)
	style = preload("res://scripts/AquariumStyle.gd").sanitize(data.get("style", {}))
	if personality not in ["curious", "calm", "dreamy"]:
		personality = "curious"
	var entries = data.get("journal", [])
	journal.clear()
	if entries is Array:
		for entry in entries.slice(0, 8):
			journal.append(str(entry).left(100))
	# Deliberately no offline decay, sickness, death, lost bond, or streaks.

static func _colour(data: Dictionary, key: String, fallback: String) -> String:
	var value := str(data.get(key, fallback))
	return Color.html(value).to_html(false)+"ff" if Color.html_is_valid(value) else fallback

func save_to(path: String) -> Error:
	var temporary := path + ".tmp"
	var file := FileAccess.open(temporary, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(JSON.stringify(to_data()))
	file.close()
	# Keep the previous valid save as recovery if a later file is damaged.
	if FileAccess.file_exists(path):
		var prior := JSON.new()
		if prior.parse(FileAccess.get_file_as_string(path)) == OK and prior.data is Dictionary:
			DirAccess.copy_absolute(path, path + ".bak")
	return DirAccess.rename_absolute(temporary, path)

func load_from(path: String, now: float) -> bool:
	for candidate in [path, path + ".bak"]:
		if not FileAccess.file_exists(candidate):
			continue
		var json := JSON.new()
		if json.parse(FileAccess.get_file_as_string(candidate)) != OK:
			continue
		var parsed = json.data
		if parsed is Dictionary and int(parsed.get("version", 0)) == 1:
			from_data(parsed, now)
			return true
	initialize(now)
	return false
