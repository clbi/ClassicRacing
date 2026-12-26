class_name Graphics
## How much the graphics card has to do. Stages are built for HIGH, and the lower levels
## switch off what costs the most.

const LOW := 0
const MEDIUM := 1
const HIGH := 2
const NAMES: Array[String] = ["Låg", "Medel", "Hög"]


static func apply(level: int, viewport: Viewport, stage: Stage) -> void:
	viewport.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X][level]
	viewport.use_taa = level == HIGH
	viewport.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED if level == HIGH else Viewport.SCREEN_SPACE_AA_FXAA
	viewport.scaling_3d_scale = 0.75 if level == LOW else 1.0
	RenderingServer.directional_shadow_atlas_set_size([2048, 4096, 8192][level], true)
	RenderingServer.directional_soft_shadow_filter_set_quality([
		RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW,
		RenderingServer.SHADOW_QUALITY_SOFT_LOW,
		RenderingServer.SHADOW_QUALITY_SOFT_HIGH,
	][level])
	for node: WorldEnvironment in stage.find_children("*", "WorldEnvironment", true, false):
		_limit(node, level)


static func _limit(world: WorldEnvironment, level: int) -> void:
	if not world.has_meta("full"):
		world.set_meta("full", world.environment)
	var full: Environment = world.get_meta("full")
	var limited: Environment = full.duplicate()
	limited.ssao_enabled = full.ssao_enabled and level > LOW
	limited.volumetric_fog_enabled = full.volumetric_fog_enabled and level > LOW
	limited.glow_enabled = full.glow_enabled and level > LOW
	limited.ssil_enabled = full.ssil_enabled and level == HIGH
	limited.ssr_enabled = full.ssr_enabled and level == HIGH
	limited.sdfgi_enabled = full.sdfgi_enabled and level == HIGH
	world.environment = limited
