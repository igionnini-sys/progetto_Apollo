extends RefCounted
## Materiali condivisi: shader originali in assets/shaders. Sul computer con Forward+ asfalto, intonaco, prato,
## pavimentazione e coppi usano anche texture fotografiche CC0 (assets/textures/pc, vedi ASSET_CREDITS.md e
## assets/shaders/photo.gdshaderinc). Le texture leggere della vegetazione sono condivise con Android e OpenGL.
const Quality = preload("res://scripts/utilities/quality.gd")
const SHADERS = "res://assets/shaders/"
const PHOTO_ROOT = "res://assets/textures/pc/"
const BROADLEAF = preload("res://assets/textures/vegetation/broadleaf.jpg")
const CYPRESS = preload("res://assets/textures/vegetation/cypress.jpg")
const BRANCH = preload("res://assets/textures/vegetation/branch.png")
const BARK = preload("res://assets/textures/vegetation/bark.jpg")
const BARK_NORMAL = preload("res://assets/textures/vegetation/bark-normal.jpg")
const SNOW_PAVING := 1
const SNOW_ROAD := 2
const SNOW_METAL_ROOF := 3
static var cache: Dictionary = {}

## Foto per shader. `mean` e `mean_roughness` sono il colore medio lineare e la rugosità media dei file (calcolati
## una volta sulle immagini 2K: se si cambia foto vanno ricalcolati). `size` è il lato reale della foto in metri.
## `chroma` basso dove la tinta deve restare quella procedurale (facciate dipinte, prato, lastre colorate).
const PHOTOS := {
	"asphalt.gdshader": {"folder": "asphalt_04", "mean": Vector3(0.2434, 0.2275, 0.2154), "mean_roughness": 0.931,
		"size": 4.04, "strength": 0.8, "chroma": 0.6, "bump": 1.0, "rough_amount": 1.5},
	"building.gdshader": {"folder": "white_stucco_02", "mean": Vector3(0.4255, 0.4203, 0.4019), "mean_roughness": 0.888,
		"size": 1.8, "strength": 0.7, "chroma": 0.2, "bump": 0.8, "rough_amount": 1.0},
	"ground.gdshader": {"folder": "leafy_grass", "mean": Vector3(0.3238, 0.2387, 0.1086), "mean_roughness": 0.685,
		"size": 1.65, "strength": 0.96, "chroma": 0.42, "bump": 1.17, "rough_amount": 0.9},
	"paving.gdshader": {"folder": "concrete_floor_worn_001", "mean": Vector3(0.0931, 0.0948, 0.0891), "mean_roughness": 0.541,
		"size": 3.0, "strength": 0.87, "chroma": 0.22, "bump": 1.0, "rough_amount": 1.32},
	"roof.gdshader": {"folder": "clay_plaster", "mean": Vector3(0.1693, 0.1022, 0.0451), "mean_roughness": 0.923,
		"size": 2.0, "strength": 0.6, "chroma": 0.4, "bump": 0.6, "rough_amount": 1.0},
}

## Le foto servono solo sul computer con Forward+: con OpenGL lo shader leggero non le legge e resterebbero in memoria.
static func photos_available() -> bool:
	return not Quality.mobile() and RenderingServer.get_current_rendering_method() == "forward_plus"

static func apply_photo(material: ShaderMaterial, file: String) -> void:
	if not PHOTOS.has(file) or not photos_available():
		return
	var photo: Dictionary = PHOTOS[file]
	var folder: String = PHOTO_ROOT + photo.folder + "/"
	material.set_shader_parameter("photo_albedo", load(folder + "albedo.jpg"))
	material.set_shader_parameter("photo_normal", load(folder + "normal.jpg"))
	material.set_shader_parameter("photo_roughness", load(folder + "roughness.jpg"))
	material.set_shader_parameter("photo_mean", photo.mean)
	material.set_shader_parameter("photo_mean_roughness", photo.mean_roughness)
	material.set_shader_parameter("photo_size", photo.size)
	material.set_shader_parameter("photo_strength", photo.strength)
	material.set_shader_parameter("photo_chroma", photo.chroma)
	material.set_shader_parameter("photo_bump", photo.bump)
	material.set_shader_parameter("photo_rough_amount", photo.rough_amount)
	material.set_shader_parameter("photo_enabled", true)

static func shader(file: String, params: Dictionary = {}) -> ShaderMaterial:
	var key := file + str(params)
	if not cache.has(key):
		var result := ShaderMaterial.new()
		result.shader = load(SHADERS + file)
		for parameter: String in params:
			result.set_shader_parameter(parameter, params[parameter])
		apply_photo(result, file)
		cache[key] = result
	return cache[key]

static func grass(fields: bool = false) -> ShaderMaterial:
	return shader("ground.gdshader", {"fields": fields})

static func hedge(winter: bool = false) -> ShaderMaterial:
	return shader("foliage.gdshader", {"textured_canopy": true, "hedge_wall": true, "winter": winter,
		"canopy_texture": BROADLEAF, "canopy_mean": Color(0.307, 0.382, 0.166), "foliage_tint": Color("6b8250"), "sway": 0.0})

static func asphalt(color: Color = Color("626b70")) -> ShaderMaterial:
	return shader("asphalt.gdshader", {"base_color": color})

static func paving(color: Color = Color("d6d3c5"), tile: float = 0.7, along_road: bool = false) -> ShaderMaterial:
	return shader("paving.gdshader", {"base_color": color, "tile": tile, "along_road": along_road})

static func walls() -> ShaderMaterial:
	return shader("building.gdshader")

static func roofs(winter: bool = false) -> ShaderMaterial:
	return shader("roof.gdshader", {"winter": true} if winter else {})

static func snow_cover(surface: int = 0) -> ShaderMaterial:
	return shader("winter_surface.gdshader", {"surface": surface})

## Segnaletica orizzontale consumata; per le istanze il colore arriva dall'istanza.
static func road_paint(color: Color = Color.WHITE, winter: bool = false) -> ShaderMaterial:
	return shader("road_paint.gdshader", {"paint_tint": color, "winter": winter})

static func foliage(grass_blades: bool = false, winter: bool = false, leaves: String = "") -> ShaderMaterial:
	var parameters := {"grass_blades": grass_blades, "winter": winter}
	if not leaves.is_empty():
		var conifer := leaves == "cypress"
		parameters.merge({"textured_canopy": true, "fine_needles": conifer,
			"canopy_texture": CYPRESS if conifer else BROADLEAF,
			"canopy_mean": Color(0.281, 0.384, 0.221) if conifer else Color(0.307, 0.382, 0.166),
			"branch_texture": BRANCH})
	return shader("foliage.gdshader", parameters)

static func beacon(color: Color = Color("74f2d8")) -> ShaderMaterial:
	return shader("beacon.gdshader", {"tint": color})

## Materiali per MultiMesh con colore per istanza.
static func instanced(kind: String, winter: bool = false) -> Material:
	if kind == "piazza_brick":
		return shader("school_brick.gdshader", {"brick_color": Color("b1876b")})
	if kind == "piazza_awning":
		return shader("piazza_awning.gdshader")
	if kind == "school_brick":
		return shader("school_brick.gdshader")
	if kind == "school_panel":
		return shader("school_panel.gdshader")
	if kind == "trento_paving":
		return snow_cover(SNOW_PAVING) if winter else paving(Color("ba9d8c"), 0.24)
	if kind == "stone":
		return shader("stone.gdshader")
	if kind == "roller":
		return shader("roller.gdshader")
	if kind == "foliage":
		return foliage(false, winter)
	if kind == "terracotta":
		return shader("terracotta.gdshader", {"winter": winter})
	if kind == "bark":
		return shader("bark.gdshader", {"bark_texture": BARK, "bark_normal": BARK_NORMAL})
	if kind == "snowbank":
		return shader("snowbank.gdshader")
	if kind == "spruce" or kind == "wreath":
		return shader("spruce.gdshader", {"snow": 0.0 if kind == "wreath" else 1.0, "needle_texture": CYPRESS})
	if kind == "christmas_bulb":
		return shader("christmas_bulb.gdshader")
	if kind == "gift_paper" or kind == "satin":
		return shader("christmas_wrap.gdshader", {"ribbon": kind == "satin"})
	if kind == "roadpaint":
		return road_paint(Color.WHITE, winter)
	if kind == "shutter":
		return shader("shutter.gdshader")
	if kind == "window":
		return shader("window.gdshader")
	if kind == "paving":
		return snow_cover(SNOW_PAVING) if winter else paving()
	if kind == "snow_roof":
		return snow_cover(SNOW_METAL_ROOF)
	var key := "instanced_" + kind
	if kind == "street_lamp" and winter:
		key += "_night"
	if not cache.has(key):
		var result := StandardMaterial3D.new()
		result.vertex_color_use_as_albedo = true
		result.vertex_color_is_srgb = true
		result.roughness = 0.8
		match kind:
			"street_lamp":
				result.roughness = 0.36
				if winter:
					result.emission_enabled = true
					result.emission = Color("ffd395")
					result.emission_energy_multiplier = 2.55
			"bauble", "brass", "star_topper":
				result.roughness = 0.28
				result.metallic = 0.62
				result.metallic_specular = 0.75
				if kind == "star_topper":
					result.emission_enabled = true
					result.emission = Color("ffc06a")
					result.emission_energy_multiplier = 0.38
			"light_cable":
				result.cull_mode = BaseMaterial3D.CULL_DISABLED
			"glass":
				result.roughness = 0.12
				result.metallic = 0.35
				result.metallic_specular = 0.8
			"metal":
				result.roughness = 0.35
				result.metallic = 0.6
			"paint":
				result.roughness = 0.3
				result.metallic_specular = 0.7
				result.clearcoat_enabled = true
				result.clearcoat = 0.5
				result.clearcoat_roughness = 0.2
			"glow":
				result.emission_enabled = true
				result.emission = Color("ffe7a8")
				result.emission_energy_multiplier = 1.6
			"marker":
				result.emission_enabled = true
				result.emission = Color("ffc94d")
				result.emission_energy_multiplier = 1.2
				result.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		cache[key] = result
	return cache[key]

static func glow(color: Color, energy: float = 1.5) -> StandardMaterial3D:
	var key := "glow_" + color.to_html() + str(energy)
	if not cache.has(key):
		var result := StandardMaterial3D.new()
		result.albedo_color = color
		result.emission_enabled = true
		result.emission = color
		result.emission_energy_multiplier = energy
		result.roughness = 0.4
		cache[key] = result
	return cache[key]

static func paint(color: Color, gloss: float = 0.28) -> StandardMaterial3D:
	var key := "paint_" + color.to_html() + str(gloss)
	if not cache.has(key):
		var result := StandardMaterial3D.new()
		result.albedo_color = color
		result.roughness = gloss
		result.metallic_specular = 0.7
		result.clearcoat_enabled = true
		result.clearcoat = 0.6
		result.clearcoat_roughness = 0.15
		result.rim_enabled = true
		result.rim = 0.25
		result.rim_tint = 0.6
		cache[key] = result
	return cache[key]

static func plastic(color: Color, roughness: float = 0.55) -> StandardMaterial3D:
	var key := "plastic_" + color.to_html() + str(roughness)
	if not cache.has(key):
		var result := StandardMaterial3D.new()
		result.albedo_color = color
		result.roughness = roughness
		cache[key] = result
	return cache[key]

static func metal(color: Color, roughness: float = 0.25) -> StandardMaterial3D:
	var key := "metal_" + color.to_html() + str(roughness)
	if not cache.has(key):
		var result := StandardMaterial3D.new()
		result.albedo_color = color
		result.metallic = 0.9
		result.roughness = roughness
		cache[key] = result
	return cache[key]

static func glass(color: Color) -> StandardMaterial3D:
	var key := "glass_" + color.to_html()
	if not cache.has(key):
		var result := StandardMaterial3D.new()
		result.albedo_color = color
		result.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		result.roughness = 0.04
		result.metallic = 0.3
		result.metallic_specular = 1.0
		result.cull_mode = BaseMaterial3D.CULL_DISABLED
		cache[key] = result
	return cache[key]

## Movimenti ridotti: ferma vento e pulsazioni senza ricreare i materiali.
static func set_reduced_motion(reduced: bool) -> void:
	var sway := 0.0 if reduced else 0.035
	for winter: bool in [false, true]:
		foliage(true, winter).set_shader_parameter("sway", sway)
		for leaves: String in ["", "broadleaf", "cypress"]:
			foliage(false, winter, leaves).set_shader_parameter("sway", sway)
	beacon().set_shader_parameter("pulse", 0.0 if reduced else 1.0)
