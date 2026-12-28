extends CanvasLayer
## Imported image stays in the app's private storage so the separate wallpaper
## process can use it without needing the original picker permission.
const DIR := "user://backgrounds"
const MAX_INPUT := 24 * 1024 * 1024
const MAX_SIDE := 3072
const MAX_SOURCE_PIXELS := 32000000
const MAX_SOURCE_SIDE := 8192
var picture: TextureRect
var backing: ColorRect
var gradient_field: ColorRect
var gradient_material: ShaderMaterial
var loaded_key := ""
var loaded_texture: ImageTexture
func _ready():
	layer = -1
	backing = ColorRect.new()
	backing.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(backing)
	backing.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backing.hide()
	picture = TextureRect.new()
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	add_child(picture)
	# Anchors need a parent; a CanvasLayer uses the viewport.
	picture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	picture.hide()
	gradient_field = ColorRect.new()
	gradient_field.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(gradient_field)
	gradient_field.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	gradient_material = ShaderMaterial.new()
	gradient_material.shader = preload("res://shaders/FlatGradient.gdshader")
	gradient_field.material = gradient_material
	gradient_field.hide()

const GRADIENT_PRESETS := {
	"Moonlit reef": ["163a4e", "594176", "101828"],
	"Sea glass": ["183c49", "457d76", "122c34"],
	"Cherry dusk": ["66385d", "ad6c7b", "221736"],
	"Golden shallows": ["8c6840", "c1a077", "334958"],
	"Midnight ink": ["0b1524", "263c60", "090c19"],
	"Orchid nebula": ["26355f", "69458e", "18142b"],
}
func apply_gradient(top: Color, middle: Color, bottom: Color, shape: String, dim: bool):
	clear_image()
	gradient_material.set_shader_parameter("top_colour", top)
	gradient_material.set_shader_parameter("middle_colour", middle)
	gradient_material.set_shader_parameter("bottom_colour", bottom)
	gradient_material.set_shader_parameter("shape", 1 if shape == "diagonal" else 2 if shape == "halo" else 0)
	gradient_material.set_shader_parameter("dim", 0.4 if dim else 1.0)
	gradient_field.show()

static func key_valid(key: String) -> bool:
	if key.length() != 64: return false
	for c in key:
		if c not in "0123456789abcdef": return false
	return true

static func import_image(path: String) -> Dictionary:
	var input := FileAccess.open(path, FileAccess.READ)
	if input == null: return {"ok":false,"error":"Couldn't open that image."}
	var size := input.get_length()
	if size <= 0 or size > MAX_INPUT: return {"ok":false,"error":"Choose an image under 24 MB."}
	var bytes := input.get_buffer(size)
	var format := _format(bytes)
	var source_size := _source_size(bytes, format)
	if source_size.x <= 0 or source_size.y <= 0:
		return {"ok":false,"error":"Choose a valid PNG, JPEG or WebP image."}
	if maxi(source_size.x,source_size.y)>MAX_SOURCE_SIDE or source_size.x*source_size.y>MAX_SOURCE_PIXELS:
		return {"ok":false,"error":"This image is too large for a mobile wallpaper; resize it first."}
	var image := Image.new()
	var err := ERR_FILE_UNRECOGNIZED
	match format:
		"png": err = image.load_png_from_buffer(bytes)
		"jpg": err = image.load_jpg_from_buffer(bytes)
		"webp": err = image.load_webp_from_buffer(bytes)
	if err != OK or image.is_empty(): return {"ok":false,"error":"Choose a PNG, JPEG or WebP image."}
	var dimensions := image.get_size()
	var longest := maxi(dimensions.x, dimensions.y)
	if longest > MAX_SIDE:
		var factor := float(MAX_SIDE)/longest
		image.resize(maxi(1,roundi(dimensions.x*factor)),maxi(1,roundi(dimensions.y*factor)),Image.INTERPOLATE_LANCZOS)
	image.convert(Image.FORMAT_RGBA8)
	var hash := HashingContext.new()
	hash.start(HashingContext.HASH_SHA256)
	hash.update(bytes)
	var key := hash.finish().hex_encode()
	if DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR)) != OK:
		return {"ok":false,"error":"Couldn't create private backdrop storage."}
	var target := DIR+"/"+key+".png"
	if not FileAccess.file_exists(target):
		# Write a complete PNG before publishing its key in the shared preferences.
		var temporary := target+".tmp"
		if image.save_png(temporary) != OK or DirAccess.rename_absolute(temporary,target) != OK:
			return {"ok":false,"error":"Couldn't save the backdrop."}
	return {"ok":true,"key":key}

func apply_image(key: String, fill: String, dim: bool, base_color: Color) -> bool:
	gradient_field.hide()
	if not key_valid(key):
		clear_image()
		return false
	if key != loaded_key or loaded_texture == null:
		var path := DIR+"/"+key+".png"
		if not FileAccess.file_exists(path):
			clear_image()
			return false
		var image := Image.load_from_file(path)
		if image == null or image.is_empty():
			clear_image()
			return false
		loaded_texture = ImageTexture.create_from_image(image)
		loaded_key = key
		picture.texture = loaded_texture
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED if fill=="contain" else TextureRect.STRETCH_KEEP_ASPECT_COVERED
	picture.modulate = Color(0.4,0.4,0.4) if dim else Color.WHITE
	backing.color = base_color
	backing.show()
	picture.show()
	return true

func clear_image():
	picture.hide()
	backing.hide()
	if gradient_field: gradient_field.hide()


static func _format(b: PackedByteArray) -> String:
	if b.size()>=24 and b[0]==0x89 and b.slice(1,4).get_string_from_ascii()=="PNG": return "png"
	if b.size()>=4 and b[0]==0xff and b[1]==0xd8: return "jpg"
	if b.size()>=20 and b.slice(0,4).get_string_from_ascii()=="RIFF" and b.slice(8,12).get_string_from_ascii()=="WEBP": return "webp"
	return ""

# Reject unreasonable decoded allocations before handing data to a codec.
static func _source_size(b: PackedByteArray, format: String) -> Vector2i:
	var n := b.size()
	match format:
		"png":
			if n<24 or b.slice(12,16).get_string_from_ascii()!="IHDR": return Vector2i.ZERO
			var w := (int(b[16])<<24)|(int(b[17])<<16)|(int(b[18])<<8)|int(b[19])
			var h := (int(b[20])<<24)|(int(b[21])<<16)|(int(b[22])<<8)|int(b[23])
			return Vector2i(w,h)
		"jpg":
			var i := 2
			while i+3<n:
				if b[i]!=0xff: return Vector2i.ZERO
				while i<n and b[i]==0xff: i+=1
				if i>=n: break
				var marker := int(b[i])
				i+=1
				if marker==0xda or marker==0xd9: break
				if marker==0x01 or marker in range(0xd0,0xd8): continue
				if i+1>=n: break
				var length := (int(b[i])<<8)|int(b[i+1])
				if length<2 or i+length>n: return Vector2i.ZERO
				if marker in [0xc0,0xc1,0xc2,0xc3,0xc5,0xc6,0xc7,0xc9,0xca,0xcb,0xcd,0xce,0xcf] and length>=7:
					return Vector2i((int(b[i+5])<<8)|int(b[i+6]),(int(b[i+3])<<8)|int(b[i+4]))
				i+=length
		"webp":
			var i := 12
			while i+8<=n:
				var chunk := b.slice(i,i+4).get_string_from_ascii()
				var length := b.decode_u32(i+4)
				var p := i+8
				if p+length>n: return Vector2i.ZERO
				if chunk=="VP8X" and length>=10:
					return Vector2i(1+int(b[p+4])+(int(b[p+5])<<8)+(int(b[p+6])<<16),1+int(b[p+7])+(int(b[p+8])<<8)+(int(b[p+9])<<16))
				if chunk=="VP8L" and length>=5 and b[p]==0x2f:
					var packed := b.decode_u32(p+1)
					return Vector2i((packed&0x3fff)+1,((packed>>14)&0x3fff)+1)
				if chunk=="VP8 " and length>=10 and b[p+3]==0x9d and b[p+4]==1 and b[p+5]==0x2a:
					return Vector2i(b.decode_u16(p+6)&0x3fff,b.decode_u16(p+8)&0x3fff)
				i=p+length+(length%2)
	return Vector2i.ZERO
