extends RefCounted
## Keep the previous verified save until a new file is ready to replace it.

var path: String

func _init(file_path: String = "user://household_life.save") -> void:
	path = file_path

func available() -> bool:
	return FileAccess.file_exists(path) or FileAccess.file_exists(path + ".bak")

func _read(source: String) -> Dictionary:
	if not FileAccess.file_exists(source):
		return {}
	var file := FileAccess.open(source, FileAccess.READ)
	if file == null or file.get_length() <= 64 or file.get_length() > 16000000:
		return {}
	var digest := file.get_buffer(64).get_string_from_ascii()
	var payload := file.get_buffer(file.get_length() - 64)
	if digest != _digest(payload):
		return {}
	var result = bytes_to_var(payload)
	return result if result is Dictionary else {}

func _digest(payload: PackedByteArray) -> String:
	var hash_context := HashingContext.new()
	hash_context.start(HashingContext.HASH_SHA256)
	hash_context.update(payload)
	return hash_context.finish().hex_encode()

func write(data: Dictionary) -> bool:
	if data.is_empty():
		return false
	var temp := "%s.%d.tmp" % [path, OS.get_process_id()]
	var file := FileAccess.open(temp, FileAccess.WRITE)
	if file == null:
		return false
	var payload := var_to_bytes(data)
	file.store_buffer(_digest(payload).to_ascii_buffer())
	file.store_buffer(payload)
	file.close()
	if _read(temp) != data:
		DirAccess.remove_absolute(temp)
		return false
	var backup := path + ".bak"
	var error := OK
	if not _read(path).is_empty():
		if FileAccess.file_exists(backup):
			error = DirAccess.remove_absolute(backup)
		if error == OK:
			error = DirAccess.rename_absolute(path, backup)
	elif FileAccess.file_exists(path):
		error = DirAccess.remove_absolute(path)
	if error == OK:
		error = DirAccess.rename_absolute(temp, path)
	if error != OK:
		DirAccess.remove_absolute(temp)
	return error == OK

func read_into(session) -> String:
	if session.restore(_read(path)):
		return "已读取上次存档"
	if session.restore(_read(path + ".bak")):
		return "已从上一份备份恢复"
	return "没有可读取的有效存档"
