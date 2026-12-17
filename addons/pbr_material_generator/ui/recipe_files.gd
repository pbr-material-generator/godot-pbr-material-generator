@tool
extends RefCounted

const Recipe := preload("res://addons/pbr_material_generator/pipeline/recipe.gd")

const RECIPE_FILE_FORMAT := "%s_recipe.tres"
const RECIPE_SUFFIX := "_recipe"
const SOURCE_FILE_FORMAT := "%s_source.%s"
const PASTED_EXTENSION := "png"
const PROJECT_PREFIX := "res://"


static func recipe_path(folder: String, base_name: String) -> String:
	return folder.path_join(RECIPE_FILE_FORMAT % base_name)


static func base_name_of(recipe_file: String) -> String:
	return recipe_file.get_file().get_basename().trim_suffix(RECIPE_SUFFIX)


static func is_in_project(path: String) -> bool:
	return not path.is_empty() and ProjectSettings.localize_path(path).begins_with(PROJECT_PREFIX)


static func source_destination(folder: String, base_name: String, source_path: String) -> String:
	if is_in_project(source_path):
		return ProjectSettings.localize_path(source_path)
	var extension := source_path.get_extension().to_lower()
	if source_path.is_empty() or extension.is_empty():
		extension = PASTED_EXTENSION
	return folder.path_join(SOURCE_FILE_FORMAT % [base_name, extension])


static func files_to_write(folder: String, base_name: String, source_path: String) -> PackedStringArray:
	var paths := PackedStringArray([recipe_path(folder, base_name)])
	if not is_in_project(source_path):
		paths.append(source_destination(folder, base_name, source_path))
	return paths


static func copy_source(source_path: String, image: Image, destination: String) -> Error:
	if is_in_project(source_path):
		return OK
	if not source_path.is_empty() and FileAccess.file_exists(source_path):
		return DirAccess.copy_absolute(ProjectSettings.globalize_path(source_path), ProjectSettings.globalize_path(destination))
	if image == null or image.is_empty():
		return ERR_INVALID_DATA
	return image.save_png(destination)


static func save_recipe(recipe: Recipe, path: String) -> Error:
	return ResourceSaver.save(recipe, path)


static func load_recipe(path: String) -> Recipe:
	var resource := ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE)
	if resource == null or resource.get_script() != Recipe:
		return null
	return resource as Recipe
