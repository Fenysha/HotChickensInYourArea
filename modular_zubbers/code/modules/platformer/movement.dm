/datum/component/platformer/proc/on_move(mob/living/carbon/player, list/move_args)
	SIGNAL_HANDLER
	var/direction = move_args[MOVE_ARG_DIRECTION]
	if(grips[1] || grips[2])
		if(direction & NORTH)
			pull_requested = TRUE
		return COMSIG_MOB_CLIENT_BLOCK_PRE_MOVE
	if(!isnull(charge_start) || airborne)
		return COMSIG_MOB_CLIENT_BLOCK_PRE_MOVE
	if(direction == SOUTH && HAS_TRAIT(player.loc, TRAIT_PLATFORMER_PLATFORM))
		drop_platform = player.loc
		coyote_until = 0
		return COMSIG_MOB_CLIENT_BLOCK_PRE_MOVE
	var/turf/destination = move_args[MOVE_ARG_NEW_LOC]
	if(!supported(player) && !HAS_TRAIT(destination, TRAIT_PLATFORMER_LADDER))
		return COMSIG_MOB_CLIENT_BLOCK_PRE_MOVE

	var/horizontal = EWCOMPONENT(direction)
	if(horizontal)
		move_args[MOVE_ARG_DIRECTION] = horizontal
		move_args[MOVE_ARG_NEW_LOC] = get_step(player, horizontal)
		return
	if(!HAS_TRAIT(destination, TRAIT_PLATFORMER_LADDER) && !(HAS_TRAIT(player.loc, TRAIT_PLATFORMER_LADDER) && provides_support(destination)))
		return COMSIG_MOB_CLIENT_BLOCK_PRE_MOVE
	if(world.time < next_climb)
		return COMSIG_MOB_CLIENT_BLOCK_PRE_MOVE

/// Climbing and flight use normal collision checks with a glide matched to their pace.
/datum/component/platformer/proc/physics_step(mob/living/carbon/player, direction, delay = PLATFORMER_STEP_DELAY, keep_facing = FALSE)
	last_step_x = 0
	last_step_y = 0
	var/turf/destination = get_step(player, direction)
	if(!destination || destination == player.loc)
		return FALSE
	var/facing = player.dir
	var/turf/origin = player.loc
	. = player.Move(destination, direction, DELAY_TO_GLIDE_SIZE(delay))
	if(QDELETED(src) || !isturf(player.loc))
		return
	if(keep_facing)
		player.setDir(facing)
	last_step_x = player.x - origin.x
	last_step_y = player.y - origin.y
	stepped(player, last_step_x, last_step_y, delay)

/// Reports a finished step. Listeners may relocate the player, so callers must use last_step_x/y instead of comparing turfs.
/datum/component/platformer/proc/stepped(mob/living/carbon/player, step_x, step_y, delay)
	if(!step_x && !step_y)
		return
	push_camera(step_x, step_y)
	SEND_SIGNAL(player, COMSIG_PLATFORMER_STEPPED, step_x, step_y, delay)

/// The atom matching the passed one after everything around origin has been swapped for an identical copy around destination.
/datum/component/platformer/proc/counterpart(atom/original, turf/origin, turf/destination)
	var/turf/tile = get_turf(original)
	if(!tile)
		return
	var/turf/copy = locate(tile.x - origin.x + destination.x, tile.y - origin.y + destination.y, destination.z)
	if(!copy || isturf(original))
		return copy
	return locate(original.type) in copy

/**
 * Moves the player into an identical copy of their surroundings without breaking grips, jumps or the camera.
 * The step that led here is replayed as a pixel animation, because BYOND cannot glide between distant tiles.
 */
/datum/component/platformer/proc/relocate(mob/living/carbon/player, turf/destination, step_x = 0, step_y = 0, delay = PLATFORMER_STEP_DELAY)
	var/turf/origin = player.loc
	var/atom/hovered = hover_ref?.resolve()
	player.forceMove(destination)
	if(QDELETED(src) || player.loc != destination)
		return
	for(var/hand in 1 to 2)
		if(grips[hand])
			grips[hand] = counterpart(grips[hand], origin, destination)
			if(!grips[hand])
				clear_grip(hand)
		var/datum/weakref/request = pending_grabs[hand]
		var/atom/requested = request?.resolve()
		if(requested)
			pending_grabs[hand] = WEAKREF(counterpart(requested, origin, destination))
	if(hovered && !istype(hovered, /atom/movable/screen))
		hover_ref = WEAKREF(counterpart(hovered, origin, destination))
	fall_peak_y += destination.y - origin.y
	if(launch_tile)
		launch_tile = counterpart(launch_tile, origin, destination)
	if(drop_platform == origin)
		drop_platform = destination
	if(step_x || step_y)
		player.pixel_w -= step_x * ICON_SIZE_X
		player.pixel_z -= step_y * ICON_SIZE_Y
		animate(player, pixel_w = player.pixel_w + step_x * ICON_SIZE_X, pixel_z = player.pixel_z + step_y * ICON_SIZE_Y, time = delay, flags = ANIMATION_PARALLEL)
		snap_camera(player, step_x, step_y, delay)
	update_markers(player)

/datum/component/platformer/proc/provides_support(atom/tile)
	return HAS_TRAIT(tile, TRAIT_PLATFORMER_FLOOR) || HAS_TRAIT(tile, TRAIT_PLATFORMER_LADDER) || HAS_TRAIT(tile, TRAIT_PLATFORMER_PLATFORM)

/// Standing on a marked tile, or on top of something solid.
/datum/component/platformer/proc/supported(mob/living/carbon/player)
	if(player.loc == drop_platform)
		return FALSE
	if(provides_support(player.loc))
		return TRUE
	return solid_below(player)

/datum/component/platformer/proc/solid_below(mob/living/carbon/player)
	var/turf/below = get_step(player, SOUTH)
	return !below || below.density || SEND_SIGNAL(player, COMSIG_PLATFORMER_CHECK_FLOOR, player.loc) & PLATFORMER_FLOOR_FOUND

/datum/component/platformer/proc/can_jump(mob/living/carbon/player)
	if(airborne && world.time >= coyote_until)
		return FALSE
	if(player.throwing || player.incapacitated || player.buckled || !isturf(player.loc) || !(player.mobility_flags & MOBILITY_MOVE))
		return FALSE
	return world.time < coyote_until || supported(player) || can_grip(player, grips[1], 1) || can_grip(player, grips[2], 2)

/// Only successful player movement can grant ledge grace.
/datum/component/platformer/proc/after_move(mob/living/carbon/player, direction, old_dir, atom/old_loc)
	SIGNAL_HANDLER
	if(NSCOMPONENT(direction) && (HAS_TRAIT(old_loc, TRAIT_PLATFORMER_LADDER) || HAS_TRAIT(player.loc, TRAIT_PLATFORMER_LADDER)))
		next_climb = world.time + PLATFORMER_CLIMB_DELAY
	if(HAS_TRAIT(player.loc, TRAIT_PLATFORMER_LADDER))
		player.setDir(NORTH)
	refresh_cursor(player)
	if(isturf(old_loc) && old_loc.z == player.z && get_dist(old_loc, player) <= 1)
		stepped(player, player.x - old_loc.x, player.y - old_loc.y, max(player.cached_multiplicative_slowdown, world.tick_lag))
	if(QDELETED(src) || supported(player))
		return
	// Walked off an edge. The step carries on as a little momentum.
	coyote_until = world.time + PLATFORMER_COYOTE_TIME
	var/horizontal = EWCOMPONENT(direction)
	start_flight(player, horizontal == EAST ? 2.5 : (horizontal == WEST ? -2.5 : 0), 0)

/datum/component/platformer/proc/start_flight(mob/living/carbon/player, new_vel_x, new_vel_y)
	airborne = TRUE
	vel_x = new_vel_x
	vel_y = new_vel_y
	sub_x = 0
	sub_y = 0
	fall_peak_y = player.y
	fall_time = 0
	whistled = FALSE

/datum/component/platformer/proc/stop_flight()
	airborne = FALSE
	jumping = FALSE
	launch_tile = null
	vel_x = 0
	vel_y = 0
	sub_x = 0
	sub_y = 0
	fall_time = 0
	grab_locked_until = 0

/// Gravity, air control and collisions.
/datum/component/platformer/proc/simulate(mob/living/carbon/player, seconds_per_tick)
	if(!airborne)
		if(supported(player))
			return
		start_flight(player, 0, 0)
	var/remaining = seconds_per_tick
	while(remaining > 0 && airborne && !QDELETED(src))
		var/delta = min(remaining, PLATFORMER_MAX_SUBSTEP)
		remaining -= delta
		flight_step(player, delta)

/datum/component/platformer/proc/flight_step(mob/living/carbon/player, delta)
	if(vel_y <= 0 && player.loc != launch_tile && supported(player))
		land(player)
		return
	var/input = player.client?.intended_direction
	if(input & EAST && vel_x < PLATFORMER_AIR_SPEED)
		vel_x = min(vel_x + PLATFORMER_AIR_ACCELERATION * delta, PLATFORMER_AIR_SPEED)
	else if(input & WEST && vel_x > -PLATFORMER_AIR_SPEED)
		vel_x = max(vel_x - PLATFORMER_AIR_ACCELERATION * delta, -PLATFORMER_AIR_SPEED)
	var/was_rising = vel_y > 0
	vel_y = max(vel_y - flight_gravity(vel_y) * delta, -PLATFORMER_TERMINAL_SPEED)
	// Past the top of the jump, the tile it started from can be landed on again.
	if(was_rising && vel_y <= 0)
		launch_tile = null
	sub_x += vel_x * delta
	sub_y += vel_y * delta
	if(vel_y < 0 && player.y < fall_peak_y)
		fall_time += delta
	else if(player.y > fall_peak_y)
		fall_peak_y = player.y
	var/step_x = sub_x >= 0.5 ? 1 : (sub_x <= -0.5 ? -1 : 0)
	var/step_y = sub_y >= 0.5 ? 1 : (sub_y <= -0.5 ? -1 : 0)
	if(step_x || step_y)
		move_in_flight(player, step_x, step_y)
		if(QDELETED(src) || !airborne)
			return
	flight_effects(player)
	if(fall_peak_y - player.y >= PLATFORMER_LETHAL_FALL * 2)
		to_chat(player, span_userdanger("You fall for far too long."))
		player.death()

/// The same rule draws the jump preview.
/datum/component/platformer/proc/flight_gravity(speed_y)
	. = speed_y > 0 ? PLATFORMER_GRAVITY_RISE : PLATFORMER_GRAVITY_FALL
	if(abs(speed_y) < PLATFORMER_APEX_SPEED)
		. *= PLATFORMER_APEX_GRAVITY

/datum/component/platformer/proc/move_in_flight(mob/living/carbon/player, step_x, step_y)
	var/speed = max(abs(vel_x), abs(vel_y), 1)
	var/delay = clamp(1 SECONDS / speed, world.tick_lag, PLATFORMER_STEP_DELAY * 2)
	var/turf/origin = player.loc
	var/direction = (step_x > 0 ? EAST : (step_x < 0 ? WEST : NONE)) | (step_y > 0 ? NORTH : (step_y < 0 ? SOUTH : NONE))
	var/moved_x = 0
	var/moved_y = 0
	if(physics_step(player, direction, delay, keep_facing = TRUE))
		moved_x = last_step_x
		moved_y = last_step_y
	else if(step_x && step_y)
		// A corner. Keep whichever axis is free.
		if(physics_step(player, NSCOMPONENT(direction), delay, keep_facing = TRUE))
			moved_y = last_step_y
		if(QDELETED(src))
			return
		if(physics_step(player, EWCOMPONENT(direction), delay, keep_facing = TRUE))
			moved_x = last_step_x
	if(QDELETED(src))
		return
	if(moved_x)
		sub_x -= moved_x
	else if(step_x)
		vel_x = 0
		sub_x = 0
	if(moved_y)
		sub_y -= moved_y
	else if(step_y)
		sub_y = 0
		if(step_y < 0)
			land(player)
			return
		vel_y = 0
		bump_head(player)
	if(moved_x || moved_y)
		launch_tile = null
		air_trail(player, origin)
	if(vel_y <= 0 && player.loc != launch_tile && supported(player))
		land(player)

/datum/component/platformer/proc/land(mob/living/carbon/player)
	var/impact = max(-vel_y, 0)
	var/fallen = fall_peak_y - player.y
	stop_flight()
	coyote_until = 0
	if(HAS_TRAIT(player.loc, TRAIT_PLATFORMER_LADDER))
		player.setDir(NORTH)
	landing_effects(player, impact)
	if(fallen >= PLATFORMER_LETHAL_FALL)
		to_chat(player, span_userdanger("You hit the ground far too hard."))
		player.death()
	else if(fallen > PLATFORMER_SAFE_FALL)
		player.adjust_brute_loss((fallen - PLATFORMER_SAFE_FALL) * 9)
		player.Shake(2, 2, 0.3 SECONDS)

/datum/component/platformer/proc/on_key_down(mob/living/carbon/player, key)
	if(key == "Space" && isnull(charge_start) && can_jump(player))
		charge_start = world.time
		update_jump_preview(player)

/datum/component/platformer/proc/charge_fraction()
	return isnull(charge_start) ? 0 : clamp((world.time - charge_start) / PLATFORMER_MAX_CHARGE, 0, 1)

/// Speed of a jump charged for the given fraction, in tiles per second.
/datum/component/platformer/proc/jump_speed(fraction)
	return PLATFORMER_JUMP_MIN_SPEED + (PLATFORMER_JUMP_MAX_SPEED - PLATFORMER_JUMP_MIN_SPEED) * fraction

/// A unit vector towards the cursor. Jumps from the ground always rise a little.
/datum/component/platformer/proc/jump_direction(mob/living/carbon/player)
	var/list/aim = cursor_vector(player)
	var/aim_x = aim ? aim[1] : 0
	var/aim_y = aim ? aim[2] : 0
	var/length = sqrt(aim_x ** 2 + aim_y ** 2)
	if(length < 6)
		return list(0, 1)
	aim_x /= length
	aim_y /= length
	var/min_rise = (grips[1] || grips[2] || !supported(player)) ? PLATFORMER_JUMP_MIN_RISE : 0.25
	if(aim_y < min_rise)
		aim_y = min_rise
		aim_x = (aim_x < 0 ? -1 : 1) * sqrt(1 - aim_y ** 2)
	return list(aim_x, aim_y)

/datum/component/platformer/proc/on_release(mob/living/carbon/player)
	if(isnull(charge_start))
		return
	var/fraction = charge_fraction()
	charge_start = null
	clear_jump_preview(player.client)
	if(!can_jump(player))
		return
	launch(player, fraction)

/datum/component/platformer/proc/launch(mob/living/carbon/player, fraction)
	var/list/direction = jump_direction(player)
	var/speed = jump_speed(fraction)
	var/from_ground = supported(player) && !grips[1] && !grips[2]
	reset_grab_buffer()
	release_grips(player)
	coyote_until = 0
	drop_platform = null
	start_flight(player, direction[1] * speed, direction[2] * speed)
	jumping = TRUE
	launch_tile = player.loc
	grab_locked_until = world.time + PLATFORMER_JUMP_GRAB_DELAY
	if(direction[1] > 0.2)
		player.setDir(EAST)
	else if(direction[1] < -0.2)
		player.setDir(WEST)
	takeoff_effects(player, fraction, from_ground)

/// The body follows the hand that closed last, one tile at a time.
/datum/component/platformer/proc/follow_hands(mob/living/carbon/player)
	if(world.time < next_climb || player.incapacitated || !(player.mobility_flags & MOBILITY_MOVE))
		return
	var/hand = (lead_hand && grips[lead_hand]) ? lead_hand : (grips[1] ? 1 : 2)
	var/turf/target = climb_target(player, grips[hand], pull_requested)
	if(!target || target == player.loc)
		return
	if(get_dist(player, target) > 1)
		target = get_step_towards(player, target)
	next_climb = world.time + PLATFORMER_CLIMB_DELAY
	var/direction = get_dir(player, target)
	if(!physics_step(player, direction, PLATFORMER_CLIMB_DELAY) && !QDELETED(src) && (direction & (direction - 1)))
		if(!physics_step(player, NSCOMPONENT(direction), PLATFORMER_CLIMB_DELAY) && !QDELETED(src))
			physics_step(player, EWCOMPONENT(direction), PLATFORMER_CLIMB_DELAY)
	if(QDELETED(src) || (!last_step_x && !last_step_y))
		return
	climb_effects(player)
	if(HAS_TRAIT(player.loc, TRAIT_PLATFORMER_LADDER))
		for(var/other in 1 to 2)
			// Ladder hands slide along with the body.
			if(HAS_TRAIT(grips[other], TRAIT_PLATFORMER_LADDER))
				grips[other] = player.loc
		player.setDir(NORTH)
	else if(pull_requested && supported(player) && !HAS_TRAIT(player.loc, TRAIT_PLATFORMER_LADDER))
		// Pulled up onto a ledge.
		release_grips(player)
		landing_effects(player, 0)

/// The body hangs from the tile of its hold. Pulling up from there climbs onto a ledge above.
/datum/component/platformer/proc/climb_target(mob/living/carbon/player, atom/hold, pull)
	var/turf/hold_tile = get_turf(hold)
	if(!hold_tile)
		return
	if(pull && hold_tile == player.loc)
		var/turf/above = get_step(hold_tile, NORTH)
		if(above && !above.density && provides_support(above))
			return above
	return hold_tile
