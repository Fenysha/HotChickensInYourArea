/datum/component/platformer/proc/on_move(mob/living/carbon/player, list/move_args)
	SIGNAL_HANDLER
	var/direction = move_args[MOVE_ARG_DIRECTION]
	if(grips[1] || grips[2])
		if(direction == NORTH)
			pull_requested = TRUE
		return COMSIG_MOB_CLIENT_BLOCK_PRE_MOVE
	if(!isnull(charge_start))
		return COMSIG_MOB_CLIENT_BLOCK_PRE_MOVE
	if(direction == SOUTH && HAS_TRAIT(player.loc, TRAIT_PLATFORMER_PLATFORM) && !jumping)
		drop_platform = player.loc
		charge_start = null
		coyote_until = 0
		return COMSIG_MOB_CLIENT_BLOCK_PRE_MOVE
	var/turf/destination = move_args[MOVE_ARG_NEW_LOC]
	if(jumping || (!supported(player) && !HAS_TRAIT(destination, TRAIT_PLATFORMER_LADDER)))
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

/// Gravity and pull-ups use normal collision checks with a glide matched to their step interval.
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
		var/horizontal = EWCOMPONENT(direction)
		player.setDir(horizontal ? horizontal : facing)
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
	if(jumping)
		jump_origin_y += destination.y - origin.y
	if(drop_platform == origin)
		drop_platform = destination
	if(step_x || step_y)
		player.pixel_w -= step_x * ICON_SIZE_X
		player.pixel_z -= step_y * ICON_SIZE_Y
		animate(player, pixel_w = player.pixel_w + step_x * ICON_SIZE_X, pixel_z = player.pixel_z + step_y * ICON_SIZE_Y, time = delay, flags = ANIMATION_PARALLEL)
		snap_camera(player, step_x, step_y, delay)
	update_markers(player)

/datum/component/platformer/proc/pull_up(mob/living/carbon/player)
	if(world.time < next_climb || player.incapacitated || !(player.mobility_flags & MOBILITY_MOVE))
		return
	var/atom/hold = grips[1] ? grips[1] : grips[2]
	var/turf/hold_tile = get_turf(hold)
	var/turf/upper_tile = get_step(hold_tile, NORTH)
	var/turf/destination = hold_tile
	if(provides_support(upper_tile) && get_dist(player, upper_tile) <= 1)
		destination = upper_tile
	if(destination == player.loc || get_dist(player, destination) > 1)
		return
	next_climb = world.time + PLATFORMER_CLIMB_DELAY
	if(!physics_step(player, get_dir(player, destination), PLATFORMER_CLIMB_DELAY) || QDELETED(src))
		return
	if(HAS_TRAIT(player.loc, TRAIT_PLATFORMER_LADDER))
		for(var/hand in 1 to 2)
			if(HAS_TRAIT(grips[hand], TRAIT_PLATFORMER_LADDER))
				grips[hand] = player.loc
		player.setDir(NORTH)
	else if(supported(player))
		release_grips(player)

/// Only successful player movement can grant ledge grace.
/datum/component/platformer/proc/after_move(mob/living/carbon/player, direction, old_dir, atom/old_loc)
	SIGNAL_HANDLER
	if(NSCOMPONENT(direction) && (HAS_TRAIT(old_loc, TRAIT_PLATFORMER_LADDER) || HAS_TRAIT(player.loc, TRAIT_PLATFORMER_LADDER)))
		next_climb = world.time + PLATFORMER_CLIMB_DELAY
	if(HAS_TRAIT(player.loc, TRAIT_PLATFORMER_LADDER))
		player.setDir(NORTH)
	if(supported(player))
		coyote_until = 0
		fall_time = 0
	else if(!ascent && provides_support(old_loc))
		coyote_until = world.time + PLATFORMER_COYOTE_TIME
	refresh_cursor(player)
	if(isturf(old_loc) && old_loc.z == player.z && get_dist(old_loc, player) <= 1)
		stepped(player, player.x - old_loc.x, player.y - old_loc.y, max(player.cached_multiplicative_slowdown, world.tick_lag))

/datum/component/platformer/proc/provides_support(atom/tile)
	return HAS_TRAIT(tile, TRAIT_PLATFORMER_FLOOR) || HAS_TRAIT(tile, TRAIT_PLATFORMER_LADDER) || HAS_TRAIT(tile, TRAIT_PLATFORMER_PLATFORM)

/datum/component/platformer/proc/supported(mob/living/carbon/player)
	return player.loc != drop_platform && provides_support(player.loc)

/datum/component/platformer/proc/can_jump(mob/living/carbon/player)
	if(jumping || player.throwing || player.incapacitated || player.buckled || !isturf(player.loc) || !(player.mobility_flags & MOBILITY_MOVE))
		return FALSE
	return world.time < coyote_until || supported(player) || can_grip(player, grips[1], 1) || can_grip(player, grips[2], 2)

/datum/component/platformer/proc/on_key_down(mob/living/carbon/player, key)
	if(key == "Space" && isnull(charge_start) && can_jump(player))
		charge_start = world.time
		update_jump_preview(player)

/datum/component/platformer/proc/aim_jump(client/user)
	var/input = user?.intended_direction
	var/horizontal = EWCOMPONENT(input)
	if(horizontal != EAST && horizontal != WEST)
		return NORTH
	if(input & SOUTH)
		return horizontal
	return NORTH | horizontal

/datum/component/platformer/proc/on_release(mob/living/carbon/player, client/user)
	if(isnull(charge_start))
		return
	var/duration = world.time - charge_start
	charge_start = null
	clear_jump_preview(player.client)
	if(!can_jump(player))
		return
	coyote_until = 0
	if(duration >= PLATFORMER_MAX_CHARGE)
		ascent = 3
	else if(duration >= PLATFORMER_MID_CHARGE)
		ascent = 2
	else
		ascent = 1
	fall_time = 0
	ascent_cooldown = 0
	next_trail = 0
	jump_direction = aim_jump(user)
	jumping = TRUE
	jump_origin_y = player.y
	grab_locked_until = world.time + PLATFORMER_JUMP_GRAB_DELAY
	reset_grab_buffer()
	release_grips(player)
	set_swing(player, jump_direction & WEST ? -14 : 14)
	set_jump_scale(player, 1.3, PLATFORMER_JUMP_DELAY)
	playsound(player, 'sound/effects/arcade_jump.ogg', 35, FALSE)

/datum/component/platformer/proc/finish_jump(mob/living/carbon/player)
	jumping = FALSE
	jump_origin_y = 0
	ascent = 0
	ascent_cooldown = 0
	grab_locked_until = 0
	set_jump_scale(player, 1, PLATFORMER_JUMP_DESCENT_DELAY)

/datum/component/platformer/proc/air_trail(mob/living/carbon/player, turf/origin, opacity)
	if(world.time < next_trail)
		return
	next_trail = world.time + (0.2 SECONDS)
	new /obj/effect/temp_visual/decoy/fading/halfsecond(origin, player, opacity)

/datum/component/platformer/proc/apply_gravity(mob/living/carbon/player, seconds_per_tick)
	if(ascent_cooldown > 0)
		ascent_cooldown = max(0, ascent_cooldown - seconds_per_tick)
		if(ascent_cooldown > 0)
			return
	var/horizontal = EWCOMPONENT(player.client?.intended_direction)
	if(horizontal != EAST && horizontal != WEST)
		horizontal = NONE
	if(ascent)
		ascent--
		var/turf/origin = player.loc
		physics_step(player, jump_direction, PLATFORMER_JUMP_DELAY, keep_facing = TRUE)
		if(QDELETED(src))
			return
		if((jump_direction & NORTH && last_step_y <= 0) || (!(jump_direction & NORTH) && !last_step_x))
			ascent = 0
		else
			ascent_cooldown = PLATFORMER_JUMP_DELAY / (1 SECONDS)
			air_trail(player, origin, 85)
		return
	if(supported(player))
		finish_jump(player)
		fall_time = 0
		swing_phase = 0
		set_swing(player, 0)
		if(HAS_TRAIT(player.loc, TRAIT_PLATFORMER_LADDER))
			player.setDir(NORTH)
		return

	if(world.time >= coyote_until)
		charge_start = null
	var/turf/origin = player.loc
	var/descent_delay = jumping ? PLATFORMER_JUMP_DESCENT_DELAY : PLATFORMER_STEP_DELAY
	physics_step(player, SOUTH | horizontal, descent_delay, keep_facing = TRUE)
	if(QDELETED(src))
		return
	if(last_step_y >= 0)
		finish_jump(player)
		fall_time = 0
		set_swing(player, 0)
		return
	if(jumping)
		set_jump_scale(player, 1, descent_delay)
		ascent_cooldown = descent_delay / (1 SECONDS)
	if(!jumping || player.y < jump_origin_y)
		fall_time += descent_delay / (1 SECONDS)
	var/roll_time = descent_delay / (1 SECONDS)
	var/roll_direction = player.dir & WEST ? -1 : 1
	set_swing(player, swing_angle + roll_direction * 540 * roll_time)
	air_trail(player, origin, 105)
	if(fall_time >= 3)
		player.death()
	else if(fall_time > 0.6)
		player.adjust_brute_loss((fall_time - 0.6) * 40 * roll_time)
