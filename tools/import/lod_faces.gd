@tool
extends RefCounted
## The two importers tag complete material islands by vertex. Replace the
## simplified triangles from those islands with the original faces. No extra
## surfaces, vertices or draw calls, and the same LOD distances.

var _mask: PackedByteArray
var _original: PackedInt32Array


func _init(full: PackedInt32Array, mask: PackedByteArray) -> void:
	_mask = mask
	_original = _select(full, 1)


func restore(indices: PackedInt32Array) -> PackedInt32Array:
	if _original.is_empty():
		return indices
	var out := _select(indices, 0)
	out.append_array(_original)
	return out


func _select(indices: PackedInt32Array, value: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	for i: int in range(0, indices.size(), 3):
		if _mask[indices[i]] == value:
			out.append(indices[i])
			out.append(indices[i + 1])
			out.append(indices[i + 2])
	return out
