@tool
extends RefCounted

const MAPS := {
	"normal": ["NRM", "NORMAL", "NORMALGL"],
	"ao": ["AO", "OCCLUSION"],
	"gloss": ["GLOSS", "GLOSSINESS"],
	"rough": ["ROUGH", "ROUGHNESS"],
	"spec": ["REFL", "SPECULAR"],
	"height": ["DISP", "HEIGHT", "DISPLACEMENT"]
}

static func maps(texture: Texture2D) -> Dictionary:
	var result := {}
	if not texture or not texture.resource_path.begins_with("res://"):
		return result
	var path := texture.resource_path
	var parts := path.get_file().get_basename().to_upper().split("_")
	for i in parts.size():
		if parts[i] not in ["COL", "COLOR", "ALBEDO", "BASECOLOR", "DIFF", "DIFFUSE"]:
			continue
		var files := DirAccess.get_files_at(path.get_base_dir())
		for key in MAPS:
			for tag in MAPS[key]:
				parts[i] = tag
				for file in files:
					if file.get_basename().to_upper() == "_".join(parts) and ResourceLoader.exists(path.get_base_dir().path_join(file), "Texture2D"):
						result[key] = load(path.get_base_dir().path_join(file))
						break
				if result.has(key):
					break
		break
	return result


static func collect(folder: String, paths: Array) -> void:
	if not DirAccess.dir_exists_absolute(folder):
		return
	for file in DirAccess.get_files_at(folder):
		if file.get_extension().to_lower() not in ["png","jpg","jpeg","webp"]:
			continue
		var skip := false
		for token in file.get_basename().to_upper().split("_"):
			if token.begins_with("PREVIEW"):
				skip = true
			for tags in MAPS.values():
				if token in tags:
					skip = true
		var path := folder.path_join(file)
		if not skip and ResourceLoader.exists(path, "Texture2D"):
			paths.append(path)
	for sub in DirAccess.get_directories_at(folder):
		collect(folder.path_join(sub), paths)
