/obj/effect/temp_visual/platformer_dust
	icon = PLATFORMER_EFFECTS_ICON
	icon_state = "dust"
	duration = 0.5 SECONDS
	layer = ABOVE_MOB_LAYER
	mouse_opacity = MOUSE_OPACITY_TRANSPARENT

/obj/effect/temp_visual/platformer_dust/Initialize(mapload, offset_x = 0, offset_y = 0, scale = 1)
	. = ..()
	pixel_w = offset_x
	pixel_z = offset_y
	if(scale != 1)
		transform = matrix(scale, 0, 0, 0, scale, 0)

/datum/component/platformer
	/// Dots of the predicted jump, shown to the jumping player only.
	var/list/image/preview_dots = list()
	var/image/preview_landing
	/// Set by predict_arc() when the arc ends on something to stand on.
	var/preview_landed = FALSE

/// Follows the same physics as flight_step() without air control.
/datum/component/platformer/proc/predict_arc(mob/living/carbon/player, start_x, start_y)
	. = list()
	preview_landed = FALSE
	var/pos_x = 0
	var/pos_y = 0
	var/speed_x = start_x
	var/speed_y = start_y
	var/tile_x = 0
	var/tile_y = 0
	var/delta = 0.03
	for(var/tick in 1 to 40)
		speed_y = max(speed_y - flight_gravity(speed_y) * delta, -PLATFORMER_TERMINAL_SPEED)
		var/next_x = pos_x + speed_x * delta
		var/next_y = pos_y + speed_y * delta
		var/next_tile_x = round(next_x, 1)
		var/next_tile_y = round(next_y, 1)
		if(next_tile_x != tile_x || next_tile_y != tile_y)
			var/turf/tile = locate(player.x + next_tile_x, player.y + next_tile_y, player.z)
			if(!tile || tile.density)
				if(next_tile_y < tile_y)
					preview_landed = TRUE
					. += list(list(tile_x, tile_y))
				return
			tile_x = next_tile_x
			tile_y = next_tile_y
			if(speed_y <= 0 && provides_support(tile))
				preview_landed = TRUE
				. += list(list(tile_x, tile_y))
				return
		pos_x = next_x
		pos_y = next_y
		if(!(tick % 2))
			. += list(list(pos_x, pos_y))

/// A dotted arc from the player along the charged jump. Brighter and warmer as the charge grows.
/datum/component/platformer/proc/update_jump_preview(mob/living/carbon/player)
	var/client/user = player.client
	if(!user || isnull(charge_start) || !can_jump(player))
		clear_jump_preview(user)
		return
	var/fraction = charge_fraction()
	var/list/direction = jump_direction(player)
	var/speed = jump_speed(fraction)
	var/list/points = predict_arc(player, direction[1] * speed, direction[2] * speed)
	var/dot_color = rgb(255, 255 - round(70 * fraction), 255 - round(190 * fraction))
	var/dot_count = length(points) - (preview_landed ? 1 : 0)
	for(var/index in 1 to dot_count)
		var/image/dot
		if(index <= length(preview_dots))
			dot = preview_dots[index]
		else
			dot = make_preview_image(player, "aim_dot")
			preview_dots += dot
			user.images += dot
		var/list/point = points[index]
		dot.pixel_w = round(point[1] * ICON_SIZE_X)
		dot.pixel_z = round(point[2] * ICON_SIZE_Y)
		dot.color = dot_color
		dot.alpha = clamp(250 - index * 11, 60, 250)
	while(length(preview_dots) > dot_count)
		var/image/extra = preview_dots[length(preview_dots)]
		user.images -= extra
		preview_dots.len--
	if(!preview_landed)
		if(preview_landing)
			user.images -= preview_landing
			preview_landing = null
		return
	if(!preview_landing)
		preview_landing = make_preview_image(player, "aim_land")
		user.images += preview_landing
	var/list/landing = points[length(points)]
	preview_landing.pixel_w = landing[1] * ICON_SIZE_X
	preview_landing.pixel_z = landing[2] * ICON_SIZE_Y
	preview_landing.color = dot_color

/datum/component/platformer/proc/make_preview_image(mob/living/carbon/player, state)
	var/image/marker = image(PLATFORMER_EFFECTS_ICON, player, state, ABOVE_MOB_LAYER)
	SET_PLANE_EXPLICIT(marker, POINT_PLANE, player)
	marker.appearance_flags = RESET_COLOR | RESET_ALPHA | RESET_TRANSFORM | KEEP_APART
	marker.mouse_opacity = MOUSE_OPACITY_TRANSPARENT
	return marker

/datum/component/platformer/proc/clear_jump_preview(client/user)
	if(user)
		user.images -= preview_dots
		if(preview_landing)
			user.images -= preview_landing
	preview_dots.Cut()
	preview_landing = null

/datum/component/platformer/proc/dust(turf/where, offset_x = 0, offset_y = 0, scale = 1)
	if(where)
		new /obj/effect/temp_visual/platformer_dust(where, offset_x, offset_y, scale)

/datum/component/platformer/proc/takeoff_effects(mob/living/carbon/player, fraction, from_ground)
	squash(0.84, 1.2)
	playsound(player, 'sound/items/weapons/punchmiss.ogg', 20 + round(15 * fraction), TRUE, -4)
	if(from_ground)
		dust(player.loc, 0, -12, 0.8 + 0.4 * fraction)
	camera_y = clamp(camera_y - 6, -PLATFORMER_CAMERA_MAX, PLATFORMER_CAMERA_MAX)

/datum/component/platformer/proc/landing_effects(mob/living/carbon/player, impact)
	var/force = clamp(impact / PLATFORMER_TERMINAL_SPEED, 0, 1)
	squash(1 + 0.3 * force + 0.06, 1 - 0.35 * force - 0.08)
	dust(player.loc, 0, -12, 0.7 + 0.8 * force)
	if(impact >= 12)
		playsound(player, SFX_BODYFALL, 45, TRUE, -3)
	else
		playsound(player, pick('sound/effects/footstep/catwalk1.ogg', 'sound/effects/footstep/catwalk2.ogg', 'sound/effects/footstep/catwalk3.ogg'), 30, TRUE, -4)
	// The camera keeps going for a moment.
	camera_y = clamp(camera_y - round(4 + 14 * force), -PLATFORMER_CAMERA_MAX, PLATFORMER_CAMERA_MAX)

/datum/component/platformer/proc/grip_effects(mob/living/carbon/player, atom/hold, hand)
	playsound(player, 'sound/items/intents/Grab.ogg', 25, TRUE, -4)
	var/list/point = hand_point(player, hand)
	dust(player.loc, point[1], point[2], 0.35)
	squash(1.06, 0.94)

/datum/component/platformer/proc/climb_effects(mob/living/carbon/player)
	kick_swing(rand(-12, 12))
	squash(0.94, 1.08)
	if(prob(40))
		playsound(player, pick('sound/effects/rustle/rustle1.ogg', 'sound/effects/rustle/rustle3.ogg', 'sound/effects/rustle/rustle4.ogg'), 12, TRUE, -5)

/datum/component/platformer/proc/bump_head(mob/living/carbon/player)
	playsound(player, 'sound/effects/bang.ogg', 20, TRUE, -4)
	squash(1.12, 0.88)
	camera_y = clamp(camera_y + 8, -PLATFORMER_CAMERA_MAX, PLATFORMER_CAMERA_MAX)

/// Afterimages and wind for fast movement.
/datum/component/platformer/proc/flight_effects(mob/living/carbon/player)
	if(!whistled && vel_y < -PLATFORMER_TERMINAL_SPEED * 0.8)
		whistled = TRUE
		player.playsound_local(null, 'sound/effects/space_wind.ogg', 25, TRUE, pressure_affected = FALSE)

/datum/component/platformer/proc/air_trail(mob/living/carbon/player, turf/origin)
	if(world.time < next_trail || max(abs(vel_x), abs(vel_y)) < 8)
		return
	next_trail = world.time + 0.08 SECONDS
	new /obj/effect/temp_visual/decoy/fading/halfsecond(origin, player, 70)
