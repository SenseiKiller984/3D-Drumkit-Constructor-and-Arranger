class_name FilePaths
## Paths and Android picker URIs. Android's file picker hands back
## content:// URIs. FileAccess can read and write them, but a URI is not a
## file path: adding an extension, taking get_file() or get_base_dir(),
## renaming over it or Image.save_png() all go wrong.

static func is_uri(p: String) -> bool:
	return p.begins_with("content://")


## What to call the file in messages: a path's file name, or a URI's last
## segment decoded (".../primary%3ADocuments%2Fmy%20kit.json" reads
## "my kit.json").
static func display_name(p: String) -> String:
	if not is_uri(p):
		return p.get_file()
	var seg := p.get_slice("?", 0).rstrip("/")
	seg = seg.substr(seg.rfind("/") + 1).uri_decode()
	var cut := maxi(seg.rfind("/"), seg.rfind(":"))
	var name_ := seg.substr(cut + 1) if cut >= 0 else seg
	return name_ if name_ != "" else seg


## Adds `ext` (such as ".png" or ".drumkit.json") to a path that lacks it; a
## path ending in the last part of a two-part extension (".json") gets the
## whole one instead. URIs come back unchanged: the picker named the file.
static func with_extension(p: String, ext: String) -> String:
	if is_uri(p) or p.to_lower().ends_with(ext.to_lower()):
		return p
	var last := "." + ext.get_extension()
	if last != ext and p.to_lower().ends_with(last.to_lower()):
		return p.substr(0, p.length() - last.length()) + ext
	return p + ext


## Writes straight to the path or URI (no temporary file).
static func write_text(p: String, text: String) -> Error:
	return write_bytes(p, text.to_utf8_buffer())


static func write_bytes(p: String, data: PackedByteArray) -> Error:
	var f := FileAccess.open(p, FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	f.store_buffer(data)
	var err := f.get_error()
	f.close()
	return err
