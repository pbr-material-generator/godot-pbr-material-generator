@tool
extends RefCounted

const NAME_STYLE_SETTING := "interface/inspector/default_property_name_style"
const NAME_STYLE_RAW := 0
const NAME_STYLE_CAPITALIZED := 1
const ACRONYMS: Dictionary[String, String] = {
	"ao": "AO",
	"fft": "FFT",
	"ggx": "GGX",
	"hdr": "HDR",
	"id": "ID",
	"lod": "LOD",
	"rgb": "RGB",
	"srgb": "sRGB",
	"uv": "UV",
}
const SMALL_WORDS: Array[String] = ["a", "an", "and", "as", "at", "by", "for", "in", "not", "of", "on", "or",
		"over", "per", "the", "then", "to", "with"]
const NAME_SEPARATOR := "_"
const LABEL_SEPARATOR := " "
const DOC_PREFIX := "##"
const ANNOTATION_PREFIX := "@"
const STANDALONE_ANNOTATIONS: Array[String] = ["@export_group", "@export_subgroup", "@export_category"]
const DOC_TAG_PREFIX := "@"
const DOC_LINE_SEPARATOR := " "
const WORD_SEPARATOR := " "
const MEMBER_PATTERN := "^(?:@.*?\\s)?(?:static\\s+)?var\\s+([A-Za-z_]\\w*)"
const REFERENCE_TAG_PATTERN := "\\[(?:param|member|method|constant|enum|signal|annotation|theme_item) ([^\\]]+)\\]"
const CLASS_TAG_PATTERN := "\\[([A-Z]\\w*)\\]"
const STYLE_TAG_PATTERN := "\\[/?(?:b|i|u|s|code|kbd|codeblock|center|url)(?:=[^\\]]*)?\\]"
const LINE_BREAK_TAG := "[br]"
const LEFT_BRACKET_TAG := "[lb]"
const RIGHT_BRACKET_TAG := "[rb]"

static var _member_regex: RegEx
static var _reference_regex: RegEx
static var _class_regex: RegEx
static var _style_regex: RegEx


static func label(property_name: String, style: int = NAME_STYLE_CAPITALIZED) -> String:
	if style == NAME_STYLE_RAW:
		return property_name
	var words := property_name.split(NAME_SEPARATOR, false)
	for index: int in words.size():
		var word := words[index]
		if index > 0 and index + 1 < words.size() and SMALL_WORDS.has(word):
			continue
		words[index] = ACRONYMS.get(word, word.capitalize())
	return LABEL_SEPARATOR.join(words)


static func name_style() -> int:
	if not Engine.is_editor_hint():
		return NAME_STYLE_CAPITALIZED
	return int(EditorInterface.get_editor_settings().get_setting(NAME_STYLE_SETTING))


static func read_docs(script: Script) -> Dictionary[String, String]:
	var docs: Dictionary[String, String] = {}
	var current := script
	while current != null:
		if current.has_source_code():
			var own := docs_from_source(current.source_code)
			for member_name: String in own:
				if not docs.has(member_name):
					docs[member_name] = own[member_name]
		current = current.get_base_script()
	return docs


static func docs_from_source(source: String) -> Dictionary[String, String]:
	if _member_regex == null:
		_member_regex = RegEx.create_from_string(MEMBER_PATTERN)
	var docs: Dictionary[String, String] = {}
	var pending := PackedStringArray()
	for raw_line: String in source.split("\n"):
		var line := raw_line.strip_edges()
		if raw_line != raw_line.lstrip(" \t"):
			pending.clear()
			continue
		if line.begins_with(DOC_PREFIX):
			pending.append(line.trim_prefix(DOC_PREFIX).strip_edges())
			continue
		var member := _member_regex.search(line)
		if member != null:
			var inline := line.find(DOC_PREFIX)
			if pending.is_empty() and inline > 0:
				pending.append(line.substr(inline + DOC_PREFIX.length()).strip_edges())
			var text := _doc_text(pending)
			if not text.is_empty():
				docs[member.get_string(1)] = text
			pending.clear()
		elif not line.begins_with(ANNOTATION_PREFIX) or STANDALONE_ANNOTATIONS.any(func(prefix: String) -> bool: return line.begins_with(prefix)):
			pending.clear()
	return docs


static func wrap(text: String, line_length: int) -> String:
	var lines := PackedStringArray()
	for paragraph: String in text.split("\n"):
		var line := ""
		for word: String in paragraph.split(WORD_SEPARATOR, false):
			if line.is_empty():
				line = word
			elif line.length() + WORD_SEPARATOR.length() + word.length() > line_length:
				lines.append(line)
				line = word
			else:
				line += WORD_SEPARATOR + word
		lines.append(line)
	return "\n".join(lines)


static func _doc_text(lines: PackedStringArray) -> String:
	var kept := PackedStringArray()
	for line: String in lines:
		if not line.is_empty() and not line.begins_with(DOC_TAG_PREFIX):
			kept.append(line)
	return plain_text(DOC_LINE_SEPARATOR.join(kept))


static func plain_text(bbcode: String) -> String:
	if _reference_regex == null:
		_reference_regex = RegEx.create_from_string(REFERENCE_TAG_PATTERN)
		_class_regex = RegEx.create_from_string(CLASS_TAG_PATTERN)
		_style_regex = RegEx.create_from_string(STYLE_TAG_PATTERN)
	var text := _reference_regex.sub(bbcode, "$1", true)
	text = _class_regex.sub(text, "$1", true)
	text = _style_regex.sub(text, "", true)
	text = text.replace(LINE_BREAK_TAG, "\n").replace(LEFT_BRACKET_TAG, "[").replace(RIGHT_BRACKET_TAG, "]")
	return text.strip_edges()
