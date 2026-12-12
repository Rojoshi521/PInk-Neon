extends Resource
## A workshop file holds a work in progress and optionally the last version
## checked for use in runs. Editing the draft never changes the live version.
const FOLDER := "res://cells/"
const SUFFIX := ".cell.tres"

@export var draft: Dictionary = {}
@export var live: Dictionary = {}


static func files() -> PackedStringArray:
	var paths := PackedStringArray()
	if DirAccess.dir_exists_absolute(FOLDER):
		for file in ResourceLoader.list_directory(FOLDER):
			if file.ends_with(SUFFIX):
				paths.append(FOLDER + file)
	paths.sort()
	return paths


static func read(path: String) -> Resource:
	var resource := ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE)
	if resource and resource.get_script() == load("res://scripts/map/cell_design.gd"):
		return resource
	return null


static func new_path(title: String) -> String:
	var stem := FOLDER + "my_" + title.to_snake_case().validate_filename().left(54)
	var path := stem + SUFFIX
	var n := 2
	while FileAccess.file_exists(path):
		path = stem + "_" + str(n) + SUFFIX
		n += 1
	return path


func save_to(path: String) -> Error:
	var err := DirAccess.make_dir_recursive_absolute(FOLDER)
	if err != OK:
		return err
	return ResourceSaver.save(self, path)
