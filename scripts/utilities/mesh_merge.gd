extends RefCounted
## Fonde le parti fisse di un modello in una sola mesh per materiale: stesso aspetto con molte meno chiamate
## di disegno (ogni MeshInstance3D ne costa una, anche con materiale condiviso; l'OpenGL mobile non le raggruppa).

## `moving`: nodi che il gioco sposta, ruota o nasconde dopo la costruzione (ruote, sterzo, passeggeri…):
## restano separati con tutto il loro sotto-albero. Restituisce quanti MeshInstance3D sono stati eliminati.
static func merge_static(root: Node3D, moving: Array = []) -> int:
	var groups: Dictionary = {}
	collect(root, Transform3D.IDENTITY, moving, groups)
	var removed := 0
	var index := 0
	for key: String in groups:
		var group: Dictionary = groups[key]
		var items: Array = group.items
		if items.size() < 2:
			continue
		var fused := MeshInstance3D.new()
		fused.name = "Fuso_%d" % index
		index += 1
		fused.mesh = (group.builder as SurfaceTool).commit()
		fused.material_override = group.material
		fused.cast_shadow = group.shadow
		fused.layers = group.layers
		root.add_child(fused)
		for item: MeshInstance3D in items:
			item.get_parent().remove_child(item)
			item.queue_free()
		removed += items.size() - 1
	return removed

static func collect(node: Node3D, frame: Transform3D, moving: Array, groups: Dictionary) -> void:
	for child in node.get_children():
		var spatial := child as Node3D
		if spatial == null or spatial in moving or not spatial.visible or spatial.top_level:
			continue
		var local := frame * spatial.transform
		var item := spatial as MeshInstance3D
		if item != null and can_merge(item, local):
			var material := item.material_override
			var key := "%d_%d_%d" % [material.get_instance_id(), item.cast_shadow, item.layers]
			if not groups.has(key):
				var builder := SurfaceTool.new()
				builder.begin(Mesh.PRIMITIVE_TRIANGLES)
				groups[key] = {"material": material, "shadow": item.cast_shadow, "layers": item.layers, "builder": builder, "items": []}
			groups[key].builder.append_from(indexed(item.mesh), 0, local)
			groups[key].items.append(item)
		else:
			collect(spatial, local, moving, groups)

## SurfaceTool.append_from non può mescolare mesh con e senza indici: dopo la prima mesh indicizzata, i vertici
## delle mesh non indicizzate che seguono non avrebbero più triangoli e sparirebbero. Si indicizzano tutte.
static func indexed(mesh: Mesh) -> Mesh:
	var has_indices := false
	if mesh is ArrayMesh:
		has_indices = (mesh as ArrayMesh).surface_get_array_index_len(0) > 0
	else:
		var indices: Variant = mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX]
		has_indices = indices != null and (indices as PackedInt32Array).size() > 0
	if has_indices:
		return mesh
	var source := SurfaceTool.new()
	source.create_from(mesh, 0)
	source.index()
	return source.commit()

## Solo parti semplici: una superficie triangolata con materiale proprio, opaca, senza figli né specchiature
## (una scala negativa inverte l'orientamento dei triangoli). I vetri restano separati per l'ordinamento.
static func can_merge(item: MeshInstance3D, frame: Transform3D) -> bool:
	if item.mesh == null or item.mesh.get_surface_count() != 1 or item.get_child_count() > 0:
		return false
	# Le mesh primitive (Box, Cylinder, Sphere…) sono sempre a triangoli; le ArrayMesh possono non esserlo.
	if item.mesh is ArrayMesh and (item.mesh as ArrayMesh).surface_get_primitive_type(0) != Mesh.PRIMITIVE_TRIANGLES:
		return false
	if item.material_override == null or item.material_overlay != null or item.get_surface_override_material(0) != null:
		return false
	if item.material_override is BaseMaterial3D and (item.material_override as BaseMaterial3D).transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
		return false
	if item.skin != null or item.visibility_range_end > 0.0:
		return false
	return frame.basis.determinant() > 0.0
