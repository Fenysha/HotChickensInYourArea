/// Show nearby visible handholds to the player. Those within reach stand out.
/datum/component/platformer/proc/update_markers(mob/living/carbon/player)
	var/client/user = player.client
	if(!user)
		return

	var/list/visible_holds = list()
	for(var/atom/candidate in view(5, player))
		if(candidate == grips[1] || candidate == grips[2])
			continue
		if(!HAS_TRAIT(candidate, TRAIT_PLATFORMER_GRIP) && !HAS_TRAIT(candidate, TRAIT_PLATFORMER_LADDER))
			continue
		if((isturf(candidate) || isturf(candidate.loc)) && candidate.invisibility <= player.see_invisible)
			visible_holds[candidate] = TRUE

	for(var/atom/hold as anything in ready_markers)
		if(!visible_holds[hold])
			user.images -= ready_markers[hold]
			ready_markers -= hold
	for(var/atom/hold as anything in visible_holds)
		if(!ready_markers[hold])
			var/image/marker = make_grip_marker(hold, 'icons/ui/inventory/hand_r.png', 0)
			marker.color = "#d5e8ff"
			ready_markers[hold] = marker
			user.images += marker
		var/image/shown = ready_markers[hold]
		shown.alpha = get_dist(player, hold) <= 1 ? 220 : 70

/datum/component/platformer/proc/stamina_color(hand)
	// Coarse steps keep the number of unique appearances low.
	var/remaining = round(stamina[hand] / 100, 0.1)
	return rgb(255 - round(140 * remaining), 75 + round(165 * remaining), 78 + round(55 * remaining))

/// Draws each gripping hand on its hold as part of the player's sprite, so that other players see what is being held.
/datum/component/platformer/proc/update_hand_overlays(mob/living/carbon/player)
	for(var/hand in 1 to 2)
		var/atom/hold = grips[hand]
		var/obj/item/hand_item = grip_items[hand]
		var/key
		var/tint
		var/offset_x
		var/offset_y
		if(hold && hand_item)
			var/turf/hold_tile = get_turf(hold)
			tint = stamina_color(hand)
			hand_item.color = tint
			offset_x = (hold_tile.x - player.x) * ICON_SIZE_X - grip_offset_x + (hand == 1 ? -7 : 7)
			offset_y = (hold_tile.y - player.y) * ICON_SIZE_Y - grip_offset_y + 10
			key = "[offset_x],[offset_y],[tint]"
		if(hand_overlay_keys[hand] == key)
			continue
		if(hand_overlays[hand])
			player.cut_overlay(hand_overlays[hand])
		hand_overlay_keys[hand] = key
		hand_overlays[hand] = null
		if(!key)
			continue
		var/mutable_appearance/fist = mutable_appearance(hand == 1 ? 'icons/ui/inventory/hand_l.png' : 'icons/ui/inventory/hand_r.png', "", ABOVE_MOB_LAYER)
		fist.appearance_flags = RESET_COLOR | RESET_ALPHA | RESET_TRANSFORM
		fist.color = tint
		fist.pixel_w = offset_x
		fist.pixel_z = offset_y
		hand_overlays[hand] = fist
		player.add_overlay(fist)

/datum/component/platformer/proc/clear_hand_overlays(mob/living/carbon/player)
	for(var/hand in 1 to 2)
		if(hand_overlays[hand])
			player.cut_overlay(hand_overlays[hand])
		hand_overlays[hand] = null
		hand_overlay_keys[hand] = null

/datum/component/platformer/proc/make_grip_marker(atom/hold, marker_icon, offset)
	var/image/marker = image(icon = marker_icon, loc = hold, layer = ABOVE_MOB_LAYER)
	SET_PLANE_EXPLICIT(marker, POINT_PLANE, hold)
	marker.pixel_x = offset
	marker.pixel_y = 13
	marker.mouse_opacity = MOUSE_OPACITY_TRANSPARENT
	marker.appearance_flags = RESET_COLOR | RESET_ALPHA | RESET_TRANSFORM
	return marker

/datum/component/platformer/proc/clear_markers(client/user)
	if(user)
		for(var/atom/hold as anything in ready_markers)
			user.images -= ready_markers[hold]
	ready_markers.Cut()
