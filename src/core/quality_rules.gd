class_name QualityRules
## Which Quality switches the running graphics can do, and why one is greyed out.

const NO_GPU_REASON := "Needs Vulkan or Direct3D 12 graphics, which this computer isn't using."
const NEEDS_HIGH_REASON := "Turn on High detail first."
## Screen-space and global-illumination effects only exist in Forward+.
const FORWARD_PLUS_ONLY := ["ambient_occlusion", "screen_reflections", "bounced_light"]


static func renderer_supports(key: String, renderer: String) -> bool:
	if renderer == "gl_compatibility" or renderer == "mobile":
		return not FORWARD_PLUS_ONLY.has(key)
	return true


## "" when the switch can be used; otherwise the reason it can't.
static func unavailable_reason(key: String, renderer: String, detail: String) -> String:
	if not renderer_supports(key, renderer):
		return NO_GPU_REASON
	if key == "live_reflections" and detail != "high":
		return NEEDS_HIGH_REASON
	return ""
