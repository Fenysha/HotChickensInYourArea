/datum/component/platformer
	/// Arm and fist overlays per hand, drawn on the player's sprite so that everybody sees what is held.
	var/list/hand_overlays = list(null, null)
	var/list/hand_overlay_keys = list(null, null)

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
			var/image/marker = make_grip_marker(hold)
			ready_markers[hold] = marker
			user.images += marker
		var/image/shown = ready_markers[hold]
		var/in_reach = get_dist(player, hold) <= 1
		shown.alpha = in_reach ? 210 : 55
		shown.icon_state = in_reach ? "hold_ready" : "hold_far"

/// White when rested, red when spent. Coarse steps keep the number of unique appearances low.
/datum/component/platformer/proc/stamina_color(hand)
	var/remaining = round(stamina[hand] / 100, 0.1)
	var/fade = round(60 + 195 * remaining)
	return rgb(255, fade, fade)

/datum/component/platformer/proc/update_hand_overlays(mob/living/carbon/player)
	update_hand_slots(player)
	for(var/hand in 1 to 2)
		var/obj/item/hand_item = grip_items[hand]
		var/key
		var/tint
		var/list/point
		if(grips[hand] && hand_item)
			tint = stamina_color(hand)
			hand_item.color = tint
			point = hand_point(player, hand)
			// Overlays share the body's lean, so they are drawn without it.
			point[1] -= lean_x
			point[2] -= lean_y
			key = "[point[1]],[point[2]],[tint]"
		if(hand_overlay_keys[hand] == key)
			continue
		if(hand_overlays[hand])
			player.cut_overlay(hand_overlays[hand])
		hand_overlay_keys[hand] = key
		hand_overlays[hand] = null
		if(!key)
			continue
		var/side = hand == 1 ? -1 : 1
		var/mutable_appearance/arm = make_arm(side * 6, 3, point[1], point[2], tint)
		var/mutable_appearance/fist = mutable_appearance(PLATFORMER_EFFECTS_ICON, hand == 1 ? "grip_l" : "grip_r", ABOVE_MOB_LAYER)
		fist.appearance_flags = RESET_COLOR | RESET_ALPHA | KEEP_APART
		fist.color = tint
		fist.pixel_w = point[1]
		fist.pixel_z = point[2]
		hand_overlays[hand] = list(arm, fist)
		player.add_overlay(hand_overlays[hand])

/// A stretched segment from the shoulder to the hand.
/datum/component/platformer/proc/make_arm(from_x, from_y, to_x, to_y, tint)
	var/mutable_appearance/arm = mutable_appearance(PLATFORMER_EFFECTS_ICON, "arm", ABOVE_MOB_LAYER)
	arm.appearance_flags = RESET_COLOR | RESET_ALPHA | KEEP_APART
	arm.color = tint
	var/delta_x = to_x - from_x
	var/delta_y = to_y - from_y
	var/length = max(sqrt(delta_x ** 2 + delta_y ** 2), 1)
	var/matrix/shape = matrix()
	shape.Scale(1, length / ICON_SIZE_Y)
	shape.Turn(90 - arctan(delta_x, delta_y))
	shape.Translate((from_x + to_x) / 2, (from_y + to_y) / 2)
	arm.transform = shape
	return arm

/datum/component/platformer/proc/clear_hand_overlays(mob/living/carbon/player)
	for(var/hand in 1 to 2)
		if(hand_overlays[hand])
			player.cut_overlay(hand_overlays[hand])
		hand_overlays[hand] = null
		hand_overlay_keys[hand] = null

/datum/component/platformer/proc/make_grip_marker(atom/hold)
	var/image/marker = image(icon = PLATFORMER_EFFECTS_ICON, loc = hold, icon_state = "hold_far", layer = ABOVE_MOB_LAYER)
	SET_PLANE_EXPLICIT(marker, POINT_PLANE, hold)
	marker.pixel_y = 12
	marker.mouse_opacity = MOUSE_OPACITY_TRANSPARENT
	marker.appearance_flags = RESET_COLOR | RESET_ALPHA | RESET_TRANSFORM
	return marker

/datum/component/platformer/proc/clear_markers(client/user)
	if(user)
		for(var/atom/hold as anything in ready_markers)
			user.images -= ready_markers[hold]
	ready_markers.Cut()
