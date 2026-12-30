class_name SelectionHighlighter
extends RefCounted

const MAT_OUTLINE: Material = preload("res://data/materials/mat_selection_outline.tres")
const MAT_OUTLINE_THIN: Material = preload("res://data/materials/mat_selection_outline_thin.tres")

var _highlighted_meshes: Array[MeshInstance3D] = []


func set_targets(targets: Array[Node], thin: bool = false) -> void:
	clear()
	if targets.is_empty():
		return
	var mat: Material = MAT_OUTLINE_THIN if thin else MAT_OUTLINE
	for root in targets:
		if root != null and is_instance_valid(root):
			_collect_and_apply(root, mat)


func clear() -> void:
	for mi in _highlighted_meshes:
		if is_instance_valid(mi):
			mi.material_overlay = null
	_highlighted_meshes.clear()


func get_highlighted_count() -> int:
	return _highlighted_meshes.size()


func _collect_and_apply(node: Node, mat: Material) -> void:
	if node is Node3D and not (node as Node3D).visible:
		return
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node as MeshInstance3D
		if mi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
			mi.material_overlay = mat
			_highlighted_meshes.append(mi)
	for child in node.get_children():
		_collect_and_apply(child, mat)
