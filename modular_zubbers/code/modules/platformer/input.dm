/datum/component/platformer
	/// When each mouse button went down, or null while it is up.
	var/list/pressed_at = list(null, null)
	/// Pressing an occupied hand's button again opens that hand on release.
	var/list/release_on_up = list(FALSE, FALSE)
	/// Set when a press was used for climbing and its click must be swallowed.
	var/list/press_consumed = list(FALSE, FALSE)
	/// Modifiers of the latest mouse event. Holds the cursor position while a button is down.
	var/list/aim_modifiers

/datum/component/platformer/proc/bind_client(mob/living/carbon/player)
	var/client/user = player.client
	if(!user)
		return
	RegisterSignal(user, COMSIG_CLIENT_MOUSEDOWN, PROC_REF(on_mouse_down), override = TRUE)
	RegisterSignal(user, COMSIG_CLIENT_MOUSEUP, PROC_REF(on_mouse_up), override = TRUE)
	RegisterSignal(user, COMSIG_CLIENT_MOUSEDRAG, PROC_REF(on_mouse_drag), override = TRUE)
	// Tab normally moves focus to chat and never reaches the key handler.
	winset(user, "default-[REF("Tab")]", "parent=default;name=Tab;command=\"KeyDown Tab \[\[map.mouse-pos\]\] \[\[map.size\]\]\"")

/datum/component/platformer/proc/unbind_client(mob/living/carbon/player)
	for(var/hand in 1 to 2)
		pressed_at[hand] = null
		release_on_up[hand] = FALSE
		press_consumed[hand] = FALSE
	var/client/user = player.client
	if(!user)
		return
	UnregisterSignal(user, list(COMSIG_CLIENT_MOUSEDOWN, COMSIG_CLIENT_MOUSEUP, COMSIG_CLIENT_MOUSEDRAG))
	winset(user, "default-[REF("Tab")]", "parent=default;name=Tab;command=[SSinput.macro_set["Tab"]]")

/datum/component/platformer/proc/hand_for_press(list/modifiers)
	switch(modifiers[BUTTON])
		if(LEFT_CLICK)
			return 1
		if(RIGHT_CLICK)
			return 2

/// Holding a button keeps reaching for the closest hold towards the cursor, so precise clicks are not needed.
/datum/component/platformer/proc/on_mouse_down(client/source, atom/target, turf/location, control, params)
	SIGNAL_HANDLER
	var/mob/living/carbon/player = parent
	var/list/modifiers = params2list(params)
	var/hand = hand_for_press(modifiers)
	if(!hand || modifiers[SHIFT_CLICK] || modifiers[CTRL_CLICK] || modifiers[ALT_CLICK])
		return
	press_consumed[hand] = FALSE
	if(istype(target, /atom/movable/screen) && !istype(target, /atom/movable/screen/click_catcher))
		return
	if(!isatom(target) || !isturf(player.loc))
		return
	if(!grips[hand])
		// Each button uses its own hand for items and ordinary interactions.
		if(player.get_item_for_held_index(hand) || (HAS_TRAIT(target, TRAIT_PLATFORMER_INTERACT) && player.Adjacent(target)))
			if(player.active_hand_index != hand)
				player.swap_hand(hand, TRUE)
			return
	aim_modifiers = modifiers
	pressed_at[hand] = world.time
	press_consumed[hand] = TRUE
	release_on_up[hand] = FALSE
	if(!grips[hand])
		seek_hold(player, hand)
		return
	var/atom/hold = find_hold(player, target)
	if(hold && hold != grips[hand] && hold != grips[3 - hand] && stamina[hand] >= PLATFORMER_MIN_GRIP)
		grab_hold(player, hold, hand)
	else
		release_on_up[hand] = TRUE

/datum/component/platformer/proc/on_mouse_up(client/source, atom/target, turf/location, control, params)
	SIGNAL_HANDLER
	var/mob/living/carbon/player = parent
	var/hand = hand_for_press(params2list(params))
	if(!hand || isnull(pressed_at[hand]))
		return
	var/held_for = world.time - pressed_at[hand]
	pressed_at[hand] = null
	if(grips[hand])
		if(release_on_up[hand] || held_for >= PLATFORMER_HOLD_PRESS)
			clear_grip(hand)
			if(!grips[1] && !grips[2])
				lose_grip(player)
	else if(held_for < PLATFORMER_HOLD_PRESS && !supported(player))
		var/turf/aim = cursor_turf(player)
		if(aim)
			pending_grabs[hand] = WEAKREF(aim)
			grab_deadlines[hand] = world.time + PLATFORMER_GRAB_BUFFER
	release_on_up[hand] = FALSE

/datum/component/platformer/proc/on_mouse_drag(client/source, atom/dragged, atom/over, turf/from, turf/over_location, src_control, over_control, params)
	SIGNAL_HANDLER
	if(isnull(pressed_at[1]) && isnull(pressed_at[2]))
		return
	aim_modifiers = params2list(params)

/// The tile under a held cursor. Uses the screen position, because the world scrolls below a motionless mouse.
/datum/component/platformer/proc/cursor_turf(mob/living/carbon/player)
	if(!player.client || !findtext(aim_modifiers?[SCREEN_LOC], ":"))
		return
	var/turf/aim = parse_caught_click_modifiers(aim_modifiers.Copy(), get_turf(player), player.client)
	if(!aim)
		return
	return locate(clamp(aim.x + round(camera_sent_x / ICON_SIZE_X, 1), 1, world.maxx), clamp(aim.y + round(camera_sent_y / ICON_SIZE_Y, 1), 1, world.maxy), aim.z)

/datum/component/platformer/proc/seek_holds(mob/living/carbon/player)
	for(var/hand in 1 to 2)
		if(QDELETED(src))
			return
		if(!isnull(pressed_at[hand]) && !grips[hand])
			seek_hold(player, hand)

/datum/component/platformer/proc/seek_hold(mob/living/carbon/player, hand)
	if(world.time < grab_locked_until || stamina[hand] < PLATFORMER_MIN_GRIP || !hand_available(player, hand, grip_items[hand]))
		return
	var/atom/hold = nearest_hold(player, cursor_turf(player), grips[3 - hand])
	if(hold)
		grab_hold(player, hold, hand)

/// The reachable hold closest to the cursor. Holds lying away from the cursor are ignored.
/datum/component/platformer/proc/nearest_hold(mob/living/carbon/player, turf/aim, atom/other_grip)
	var/atom/best
	var/best_score = INFINITY
	for(var/turf/tile as anything in RANGE_TURFS(1, player))
		var/atom/hold = hold_on_tile(player, tile, FALSE)
		if(!hold)
			continue
		var/score = 0
		if(aim)
			score = get_dist_euclidean(tile, aim)
			if(tile != player.loc && score > get_dist_euclidean(player, aim))
				continue
		if(hold == other_grip)
			score += 1.5
		if(score < best_score)
			best_score = score
			best = hold
	return best
