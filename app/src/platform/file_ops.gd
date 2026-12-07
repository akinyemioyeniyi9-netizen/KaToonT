class_name FileOps
extends RefCounted
## The only place the storage layer touches the file system. Tests subclass it
## to inject a failure at any step (fault injection, AC-F12.3).

func write_flushed(path: String, text: String) -> Error:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	f.store_string(text)
	f.flush()
	var err := f.get_error()
	f.close()
	return err


func read_text(path: String) -> String:
	if not FileAccess.file_exists(path):
		return ""
	return FileAccess.get_file_as_string(path)


func exists(path: String) -> bool:
	return FileAccess.file_exists(path)


func rename(from: String, to: String) -> Error:
	return DirAccess.rename_absolute(from, to)


func remove(path: String) -> Error:
	return DirAccess.remove_absolute(path)


func make_dir(path: String) -> Error:
	return DirAccess.make_dir_recursive_absolute(path)


func list_files(dir: String) -> PackedStringArray:
	return DirAccess.get_files_at(dir)
