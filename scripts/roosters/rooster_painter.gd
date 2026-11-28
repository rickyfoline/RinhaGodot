class_name RoosterPainter
extends RefCounted
## Pinta o modelo voxel de um galo com a pelagem e a cor do tier.
##
## Como funciona: os modelos voxel usam uma textura de paleta pequena, com uma cor
## por "casa" de 16×16 pixels (casa 0, casa 1, ...). A espécie diz quais casas são
## corpo, asas, peito e destaque (RoosterSpecies.coat_*_slots / accent_slots).
## Aqui copiamos essa textura, repintamos as casas e trocamos o material do modelo.
## A malha não muda, então o mesmo .glb serve para todas as pelagens.

const SLOT_SIZE := 16

# Materiais já montados, para não refazer a textura a cada galo igual.
static var _cache: Dictionary = {}


## Pinta todos os MeshInstance3D dentro de `model`.
static func paint(model: Node, species: RoosterSpecies, coat: RoosterCoat, rules: CoatRules) -> void:
	if model == null or species == null or rules == null:
		return
	var meshes := model.find_children("*", "MeshInstance3D", true, false)
	if model is MeshInstance3D:
		meshes.append(model)
	for node in meshes:
		var mesh_instance := node as MeshInstance3D
		var original := _original_material(mesh_instance)
		if original == null or original.albedo_texture == null:
			continue
		var key := "%s|%s|%s" % [original.get_instance_id(), coat.id if coat else &"", species.tier]
		if not _cache.has(key):
			_cache[key] = _build_material(original, species, coat, rules)
		mesh_instance.material_override = _cache[key]


static func _original_material(mesh_instance: MeshInstance3D) -> StandardMaterial3D:
	if mesh_instance.mesh == null or mesh_instance.mesh.get_surface_count() == 0:
		return null
	var material := mesh_instance.get_active_material(0)
	if material == null:
		material = mesh_instance.mesh.surface_get_material(0)
	return material as StandardMaterial3D


static func _build_material(original: StandardMaterial3D, species: RoosterSpecies, coat: RoosterCoat, rules: CoatRules) -> StandardMaterial3D:
	var image := original.albedo_texture.get_image()
	if image.is_compressed():
		image.decompress()
	image = image.duplicate()
	image.convert(Image.FORMAT_RGBA8)
	image.clear_mipmaps()
	var glow_image := Image.create(image.get_width(), image.get_height(), false, Image.FORMAT_RGBA8)
	glow_image.fill(Color.BLACK)

	if coat and not coat.keep_species_colors:
		_fill_slots(image, species.coat_primary_slots, coat.primary)
		_fill_slots(image, species.coat_secondary_slots, coat.secondary)
		_fill_slots(image, species.coat_tertiary_slots, coat.tertiary)
	var accent := rules.accent_for_tier(species.tier)
	_fill_slots(image, species.accent_slots, accent)
	var glow := rules.glow_for_tier(species.tier)
	if glow > 0.0:
		_fill_slots(glow_image, species.accent_slots, accent)

	var material := original.duplicate() as StandardMaterial3D
	material.vertex_color_use_as_albedo = false
	material.albedo_texture = ImageTexture.create_from_image(image)
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	if glow > 0.0:
		material.emission_enabled = true
		material.emission = Color.WHITE
		material.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
		material.emission_energy_multiplier = glow
		material.emission_texture = ImageTexture.create_from_image(glow_image)
	return material


static func _fill_slots(image: Image, slots: PackedInt32Array, color: Color) -> void:
	for slot in slots:
		var rect := Rect2i(slot * SLOT_SIZE, 0, SLOT_SIZE, image.get_height())
		if rect.position.x >= 0 and rect.end.x <= image.get_width():
			image.fill_rect(rect, color)
