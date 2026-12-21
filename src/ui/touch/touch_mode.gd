class_name TouchMode
## Whether the app runs with touch layouts (Android, or --touch on desktop),
## and its interface scale. Set once by main at start.

static var on := false
## Physical pixels per logical pixel in touch mode (1 on desktop).
static var scale := 1.0


static func detect(args: Dictionary) -> bool:
	return args.has("touch") or OS.has_feature("mobile")


## The view's SubViewport follows the container's logical size; this keeps
## its 3D rendered at the screen's real pixel count (up to twice the logical
## size). It is worked out again once the SubViewport has its new size: the
## container's own resize comes first, while the SubViewport is still at its
## old size (2 x 2 at start), which gave the 2x cap on a 1x screen.
static func keep_render_scale(container: SubViewportContainer, viewport: SubViewport) -> void:
	var fit := func() -> void:
		viewport.scaling_3d_scale = LayoutRules.render_scale(viewport.size, container.size * scale)
	container.resized.connect(fit)
	viewport.size_changed.connect(fit)
