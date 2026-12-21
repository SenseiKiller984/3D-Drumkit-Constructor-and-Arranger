class_name TouchMode
## Whether the app runs with touch layouts (Android, or --touch on desktop),
## and its interface scale. Set once by main at start.

static var on := false
## Physical pixels per logical pixel in touch mode (1 on desktop).
static var scale := 1.0


static func detect(args: Dictionary) -> bool:
	return args.has("touch") or OS.has_feature("mobile")
