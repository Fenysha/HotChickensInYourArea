/datum/component/platformer/proc/on_hover(mob/living/carbon/player, atom/target)
	SIGNAL_HANDLER
	hover_ref = target ? WEAKREF(target) : null
	refresh_cursor(player)

/// Recheck stationary pointers as the player falls or a hand recovers.
/datum/component/platformer/proc/refresh_cursor(mob/living/carbon/player)
	if(!player.client)
		return
	if(world.time < grab_locked_until)
		set_hand_cursor(player, FALSE)
		return
	var/atom/target = hover_ref?.resolve()
	if(target && !player.client.keys_held["Shift"] && !player.client.keys_held["Ctrl"] && !player.client.keys_held["Alt"])
		var/atom/hold = find_hold(player, target)
		if(hold)
			for(var/hand in 1 to 2)
				if(grips[hand] != hold && stamina[hand] >= PLATFORMER_MIN_GRIP && hand_available(player, hand, grip_items[hand]))
					set_hand_cursor(player, TRUE)
					return
	set_hand_cursor(player, FALSE)

/datum/component/platformer/proc/set_hand_cursor(mob/living/carbon/player, enabled)
	var/client/user = player.client
	var/cursor_icon = enabled ? PLATFORMER_HAND_CURSOR : null
	if(!user || user.platformer_hand_cursor == cursor_icon)
		return
	user.platformer_hand_cursor = cursor_icon
	player.update_mouse_pointer()
