/datum/component/platformer
	/// When each mouse button went down, or null while it is up.
	var/list/pressed_at = list(null, null)
	/// Pressing an occupied hand's button again opens that hand on release.
	var/list/release_on_up = list(FALSE, FALSE)
	/// Set while a press used for climbing is down. Its click must be swallowed.
	var/list/press_consumed = list(FALSE, FALSE)
	/// The click of a released climbing press may still arrive until this time.
	var/list/consumed_until = list(0, 0)
	/// Cursor position relative to the middle of the view, in pixels. Unaffected by the camera, which is added on use.
	var/list/cursor_offset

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
		consumed_until[hand] = 0
	cursor_offset = null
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

/// Remembers where the cursor is on the screen. Takes the parameters of any mouse event.
/datum/component/platformer/proc/note_cursor(params)
	var/list/modifiers = islist(params) ? params : params2list(params)
	var/mob/living/carbon/player = parent
	var/screen_loc = modifiers?[SCREEN_LOC]
	if(!player.client || !istext(screen_loc))
		return
	var/list/axes = splittext(screen_loc, ",")
	if(length(axes) != 2)
		return
	var/list/x_parts = splittext(axes[1], ":")
	var/list/y_parts = splittext(axes[2], ":")
	if(length(x_parts) < 2 || length(y_parts) < 2)
		return
	var/tile_x = text2num(x_parts[length(x_parts) - 1])
	var/pixel_x = text2num(x_parts[length(x_parts)])
	var/tile_y = text2num(y_parts[length(y_parts) - 1])
	var/pixel_y = text2num(y_parts[length(y_parts)])
	if(!isnum(tile_x) || !isnum(pixel_x) || !isnum(tile_y) || !isnum(pixel_y))
		return
	var/list/view_size = getviewsize(player.client.view)
	cursor_offset = list(
		(tile_x - (view_size[1] + 1) / 2) * ICON_SIZE_X + pixel_x - ICON_SIZE_X / 2,
		(tile_y - (view_size[2] + 1) / 2) * ICON_SIZE_Y + pixel_y - ICON_SIZE_Y / 2,
	)

/// Takes the mouse position that key macros send. Letterboxing is handled as in get_loc_from_mousepos().
/datum/component/platformer/proc/note_mouse_position(client/user, mousepos_x, mousepos_y, sizex, sizey)
	if(!user || !isnum(mousepos_x) || !isnum(mousepos_y) || !isnum(sizex) || !isnum(sizey) || sizex <= 0 || sizey <= 0)
		return
	var/list/view_size = getviewsize(user.view)
	var/screen_width = view_size[1] * ICON_SIZE_X
	var/screen_height = view_size[2] * ICON_SIZE_Y
	var/size_ratio = sizex / sizey
	var/screen_ratio = screen_width / screen_height
	if(size_ratio < screen_ratio)
		var/banner_height = (sizey - sizex / screen_ratio) / 2
		mousepos_y -= banner_height
		sizey -= banner_height * 2
	else if(size_ratio > screen_ratio)
		var/banner_width = (sizex - sizey * screen_ratio) / 2
		mousepos_x -= banner_width
		sizex -= banner_width * 2
	cursor_offset = list(
		mousepos_x * screen_width / sizex - screen_width / 2,
		screen_height / 2 - mousepos_y * screen_height / sizey,
	)

/// From the middle of the player's tile to the cursor, in world pixels.
/datum/component/platformer/proc/cursor_vector(mob/living/carbon/player)
	if(!cursor_offset || !player.client)
		return
	return list(cursor_offset[1] + camera_sent_x, cursor_offset[2] + camera_sent_y)

/// The tile under the cursor. Uses the screen position, because the world scrolls below a motionless mouse.
/datum/component/platformer/proc/cursor_turf(mob/living/carbon/player)
	var/list/aim = cursor_vector(player)
	if(!aim || !isturf(player.loc))
		return
	return locate(clamp(player.x + round(aim[1] / ICON_SIZE_X, 1), 1, world.maxx), clamp(player.y + round(aim[2] / ICON_SIZE_Y, 1), 1, world.maxy), player.z)

/// Holding a button keeps reaching for the closest hold towards the cursor, so precise clicks are not needed.
/datum/component/platformer/proc/on_mouse_down(client/source, atom/target, turf/location, control, params)
	SIGNAL_HANDLER
	var/mob/living/carbon/player = parent
	var/list/modifiers = params2list(params)
	note_cursor(modifiers)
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
	pressed_at[hand] = world.time
	press_consumed[hand] = TRUE
	release_on_up[hand] = FALSE
	if(!grips[hand])
		seek_hold(player, hand)
		return
	// A holding hand moves to the hold under or towards the cursor. Its own hold lets go instead.
	var/atom/hold = find_hold(player, target)
	if(!hold)
		hold = nearest_hold(player, cursor_turf(player), grips[hand])
	if(hold && hold != grips[hand] && stamina[hand] >= PLATFORMER_MIN_GRIP)
		grab_hold(player, hold, hand)
	else
		release_on_up[hand] = TRUE

/datum/component/platformer/proc/on_mouse_up(client/source, atom/target, turf/location, control, params)
	SIGNAL_HANDLER
	var/mob/living/carbon/player = parent
	var/list/modifiers = params2list(params)
	note_cursor(modifiers)
	var/hand = hand_for_press(modifiers)
	if(!hand || isnull(pressed_at[hand]))
		return
	var/held_for = world.time - pressed_at[hand]
	pressed_at[hand] = null
	if(press_consumed[hand])
		press_consumed[hand] = FALSE
		consumed_until[hand] = world.time + world.tick_lag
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
	note_cursor(params)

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
/datum/component/platformer/proc/nearest_hold(mob/living/carbon/player, turf/aim, atom/avoid)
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
		if(hold == avoid)
			score += 1.5
		if(score < best_score)
			best_score = score
			best = hold
	return best
