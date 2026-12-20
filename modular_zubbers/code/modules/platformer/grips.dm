/obj/item/offhand/platformer_grip
	name = "climbing grip"
	desc = "This hand is holding onto a surface."
	icon = 'icons/ui/inventory/hand_r.png'
	icon_state = ""
	item_flags = ABSTRACT | DROPDEL

/datum/component/platformer/proc/hand_available(mob/living/carbon/player, hand, obj/item/expected_item)
	var/obj/item/bodypart/arm = player.has_hand_for_held_index(hand)
	return isturf(player.loc) && !player.buckled && !player.throwing && !player.incapacitated && !HAS_TRAIT(player, TRAIT_HANDS_BLOCKED) \
		&& arm && player.get_item_for_held_index(hand) == expected_item

/// Forced inventory changes can remove the hand item independently of the hold.
/datum/component/platformer/proc/reconcile_grip(mob/living/carbon/player, hand)
	if(grips[hand] && !can_grip(player, grips[hand], hand))
		clear_grip(hand)
	var/obj/item/offhand/platformer_grip/in_hand = player.get_item_for_held_index(hand)
	if(istype(in_hand) && in_hand != grip_items[hand])
		qdel(in_hand)

/datum/component/platformer/proc/is_handhold(atom/hold)
	return !QDELETED(hold) && (isturf(hold) || isturf(hold.loc)) \
		&& (HAS_TRAIT(hold, TRAIT_PLATFORMER_GRIP) || HAS_TRAIT(hold, TRAIT_PLATFORMER_LADDER))

/datum/component/platformer/proc/reachable(mob/living/carbon/player, atom/hold)
	return is_handhold(hold) && player.Adjacent(hold)

/datum/component/platformer/proc/can_grip(mob/living/carbon/player, atom/hold, hand)
	return hold && !QDELETED(grip_items[hand]) && hand_available(player, hand, grip_items[hand]) && reachable(player, hold)

/datum/component/platformer/proc/hold_on_tile(mob/living/carbon/player, turf/tile, allow_buffer)
	if(!tile || get_dist(player, tile) > (allow_buffer ? 2 : 1))
		return
	if(is_handhold(tile) && (allow_buffer || player.Adjacent(tile)))
		return tile
	for(var/obj/candidate in tile)
		if(candidate.invisibility <= player.see_invisible && is_handhold(candidate) && (allow_buffer || player.Adjacent(candidate)))
			return candidate

/// Aim assistance changes the click tolerance only. Every candidate must still be adjacent.
/datum/component/platformer/proc/find_hold(mob/living/carbon/player, atom/target, allow_buffer = FALSE)
	if(QDELETED(target) || !isturf(player.loc) || (!isturf(target) && !isturf(target.loc)) || istype(target, /atom/movable/screen))
		return
	if(target.z != player.z || get_dist(player, target) > (allow_buffer ? 3 : 2))
		return
	if(reachable(player, target))
		return target
	var/turf/center = get_turf(target)
	var/atom/hold = hold_on_tile(player, center, allow_buffer)
	if(hold)
		return hold
	// Cardinal neighbors precede diagonal ones.
	for(var/direction in GLOB.alldirs)
		hold = hold_on_tile(player, get_step(center, direction), allow_buffer)
		if(hold)
			return hold

/datum/component/platformer/proc/on_click(mob/living/carbon/player, atom/target, list/modifiers)
	SIGNAL_HANDLER
	var/button = modifiers[BUTTON]
	var/is_right = button == RIGHT_CLICK || modifiers[RIGHT_CLICK]
	if(modifiers[SHIFT_CLICK] || modifiers[CTRL_CLICK] || modifiers[ALT_CLICK] || (!is_right && button != LEFT_CLICK && !modifiers[LEFT_CLICK]))
		return
	var/hand = is_right ? 2 : 1
	// The press that led to this click has already been handled.
	if(press_consumed[hand])
		press_consumed[hand] = FALSE
		return COMSIG_MOB_CANCEL_CLICKON
	if(world.time < grab_locked_until)
		if(find_hold(player, target, TRUE))
			return COMSIG_MOB_CANCEL_CLICKON
		return
	var/was_hanging = grips[1] || grips[2]
	reconcile_grip(player, hand)
	if(was_hanging && !grips[1] && !grips[2])
		lose_grip(player)
	var/atom/hold = find_hold(player, target)
	if(hold && grips[hand] == hold)
		clear_grip(hand)
		if(!grips[1] && !grips[2])
			lose_grip(player)
	else if(stamina[hand] >= PLATFORMER_MIN_GRIP && hand_available(player, hand, grip_items[hand]))
		if(hold)
			grab_hold(player, hold, hand)
		else if(!supported(player) && find_hold(player, target, TRUE))
			pending_grabs[hand] = WEAKREF(target)
			grab_deadlines[hand] = world.time + PLATFORMER_GRAB_BUFFER
			return COMSIG_MOB_CANCEL_CLICKON
		else
			return
	else
		if(target != hold)
			return
		if(!player.has_hand_for_held_index(hand))
			to_chat(player, span_warning("That hand is injured or missing."))
		else if(player.get_item_for_held_index(hand) && !grips[hand])
			to_chat(player, span_warning("That hand is holding an item."))
		else if(stamina[hand] < PLATFORMER_MIN_GRIP)
			to_chat(player, span_warning("That hand needs time to recover."))
		else
			to_chat(player, span_warning("You can't grab anything in your current state."))
	if(QDELETED(src))
		return COMSIG_MOB_CANCEL_CLICKON
	refresh_cursor(player)
	update_markers(player)
	return COMSIG_MOB_CANCEL_CLICKON

/datum/component/platformer/proc/grab_hold(mob/living/carbon/player, atom/hold, hand)
	pending_grabs[hand] = null
	if(!grip_items[hand])
		var/obj/item/offhand/platformer_grip/hand_item = new(player)
		hand_item.icon = hand == 1 ? 'icons/ui/inventory/hand_l.png' : 'icons/ui/inventory/hand_r.png'
		hand_item.wielded = TRUE
		if(!player.put_in_hand(hand_item, hand))
			qdel(hand_item)
			return
		grip_items[hand] = hand_item
	grips[hand] = hold
	finish_jump(player)
	fall_time = 0
	coyote_until = 0
	swing_phase = 0
	set_swing(player, 0)
	var/turf/hold_tile = get_turf(hold)
	grip_direction = get_dir(player, hold_tile)
	if(!grip_direction)
		grip_direction = NORTH
	else
		physics_step(player, grip_direction, PLATFORMER_CLIMB_DELAY)
	if(QDELETED(src))
		return
	// The step may have moved the player and their grips into a copy of this area.
	hold = grips[hand]
	if(!reachable(player, hold))
		clear_grip(hand)
		if(!grips[1] && !grips[2])
			lose_grip(player)
		return
	face_hold(player, hold)
	playsound(player, 'sound/items/intents/Grab.ogg', 40, TRUE)
	SEND_SIGNAL(hold, COMSIG_PLATFORMER_HOLD_GRABBED, player)

/datum/component/platformer/proc/try_buffered_grabs(mob/living/carbon/player)
	if(world.time < grab_locked_until)
		return
	for(var/hand in 1 to 2)
		var/datum/weakref/request = pending_grabs[hand]
		if(!request)
			continue
		if(world.time >= grab_deadlines[hand] || stamina[hand] < PLATFORMER_MIN_GRIP || !hand_available(player, hand))
			pending_grabs[hand] = null
			continue
		var/atom/hold = find_hold(player, request.resolve())
		if(hold)
			grab_hold(player, hold, hand)
			if(QDELETED(src))
				return

/datum/component/platformer/proc/reset_grab_buffer()
	pending_grabs[1] = null
	pending_grabs[2] = null

/// Ladders occupy the character's own tile, with their rungs against the background.
/datum/component/platformer/proc/face_hold(mob/living/carbon/player, atom/hold)
	var/direction = get_dir(player, hold)
	if(HAS_TRAIT(hold, TRAIT_PLATFORMER_LADDER) && !direction)
		direction = NORTH
	if(direction)
		grip_direction = direction
	player.setDir(grip_direction)
	set_grip_offset(player, (grip_direction & EAST ? 5 : 0) - (grip_direction & WEST ? 5 : 0), (grip_direction & NORTH ? 5 : 0) - (grip_direction & SOUTH ? 5 : 0))

/datum/component/platformer/proc/set_grip_offset(mob/living/carbon/player, x_offset, y_offset)
	if(x_offset != grip_offset_x)
		player.pixel_x += x_offset - grip_offset_x
		grip_offset_x = x_offset
	if(y_offset != grip_offset_y)
		player.pixel_y += y_offset - grip_offset_y
		grip_offset_y = y_offset

/datum/component/platformer/proc/lose_grip(mob/living/carbon/player)
	release_grips(player)
	if(!supported(player))
		coyote_until = world.time + PLATFORMER_COYOTE_TIME

/datum/component/platformer/proc/set_swing(mob/living/carbon/player, angle)
	if(angle == swing_angle)
		return
	// Apply only the change in angle to preserve existing scaling and rotation.
	var/matrix/pose = matrix(player.transform)
	pose.Turn(angle - swing_angle)
	animate(player, transform = pose, time = PLATFORMER_STEP_DELAY, flags = ANIMATION_PARALLEL)
	swing_angle = angle

/datum/component/platformer/proc/release_grips(mob/living/carbon/player)
	clear_grip(1)
	clear_grip(2)
	set_grip_offset(player, 0, 0)
	swing_phase = 0
	set_swing(player, 0)

/datum/component/platformer/proc/clear_grip(hand)
	grips[hand] = null
	var/obj/item/hand_item = grip_items[hand]
	grip_items[hand] = null
	qdel(hand_item)

/datum/component/platformer/proc/update_hands(mob/living/carbon/player, seconds_per_tick)
	var/was_hanging = grips[1] || grips[2]
	var/shared_load = grips[1] && grips[2]
	for(var/hand in 1 to 2)
		reconcile_grip(player, hand)
		if(grips[hand])
			stamina[hand] = max(0, stamina[hand] - (shared_load ? 8 : 16) * stamina_drain * seconds_per_tick)
			if(!stamina[hand])
				clear_grip(hand)
		else
			stamina[hand] = min(100, stamina[hand] + 10 * seconds_per_tick)
	if(!grips[1] && !grips[2])
		if(was_hanging)
			lose_grip(player)
		return
	face_hold(player, grips[1] ? grips[1] : grips[2])
	var/input = player.client?.intended_direction
	swing_phase = (swing_phase + 225 * seconds_per_tick) % 360
	set_swing(player, sin(swing_phase) * 7 + ((input & EAST) ? 12 : 0) - ((input & WEST) ? 12 : 0))
