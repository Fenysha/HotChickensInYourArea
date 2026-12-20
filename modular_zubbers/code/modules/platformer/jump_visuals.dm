/// The charge preview uses the same direction calculation as jump release.
/datum/component/platformer/proc/update_jump_preview(mob/living/carbon/player)
	var/client/user = player.client
	if(!user || isnull(charge_start) || !can_jump(player))
		clear_jump_preview(user)
		return
	var/fraction = clamp((world.time - charge_start) / PLATFORMER_MAX_CHARGE, 0, 1)
	var/direction = aim_jump(user)
	if(!jump_preview)
		jump_preview = image('icons/hud/screen_gen.dmi', player, "arrow_large_white")
		jump_preview.appearance_flags = RESET_COLOR | RESET_ALPHA | RESET_TRANSFORM
		jump_preview.pixel_y = 32
		jump_preview.mouse_opacity = MOUSE_OPACITY_TRANSPARENT
		user.images += jump_preview
	SET_PLANE_EXPLICIT(jump_preview, POINT_PLANE, player)
	var/matrix/indicator = matrix()
	indicator.Scale(0.8 + 0.45 * fraction)
	// The stock pointing arrow faces south.
	indicator.Turn(dir2angle(direction) + 180)
	jump_preview.transform = indicator
	jump_preview.color = rgb(85 + round(170 * fraction), 230 - round(70 * fraction), 255 - round(215 * fraction))

/datum/component/platformer/proc/clear_jump_preview(client/user)
	if(!jump_preview)
		return
	if(user)
		user.images -= jump_preview
	jump_preview = null

/// Scale the sprite around its center to suggest depth without moving the player's camera.
/datum/component/platformer/proc/set_jump_scale(mob/living/carbon/player, scale, duration)
	if(scale == jump_scale)
		return
	var/matrix/pose = matrix(player.transform)
	pose.Scale(scale / jump_scale)
	jump_scale = scale
	animate(player, transform = pose, time = duration, flags = ANIMATION_PARALLEL)
