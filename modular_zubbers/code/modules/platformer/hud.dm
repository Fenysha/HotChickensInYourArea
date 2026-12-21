/atom/movable/screen/fullscreen/platformer
	icon = PLATFORMER_SCREEN_ICON
	icon_state = "vignette"
	layer = UI_DAMAGE_LAYER

/// Glow from below. Hazards set its alpha.
/atom/movable/screen/fullscreen/platformer/danger
	icon_state = "danger"
	alpha = 0

/atom/movable/screen/fullscreen/flash/static/platformer
	alpha = 14

/datum/client_colour/platformer
	color = "#e6e0d4"
	fade_in = 1 SECONDS
	fade_out = 1 SECONDS

/datum/component/platformer
	/// HUD style to restore when the mode ends.
	var/previous_hud_version
	/// Hand slots drawn as the climber's own hands. Slot = list(original icon, original icon_state)
	var/list/restyled_slots = list()
	/// Clothing cannot be changed while climbing, including through hotkeys.
	var/static/list/blocked_keybinds = list(
		COMSIG_KB_HUMAN_QUICKEQUIP_DOWN,
		COMSIG_KB_HUMAN_QUICKEQUIPBELT_DOWN,
		COMSIG_KB_HUMAN_BAGEQUIP_DOWN,
		COMSIG_KB_HUMAN_SUITEQUIP_DOWN,
		COMSIG_KB_HUMAN_LPOCKETEQUIP_DOWN,
		COMSIG_KB_HUMAN_RPOCKETEQUIP_DOWN,
	)

/datum/component/platformer/proc/block_keybind(datum/source)
	SIGNAL_HANDLER
	return COMSIG_KB_ACTIVATED

/datum/component/platformer/proc/start_presentation(mob/living/carbon/player)
	bind_client(player)
	player.overlay_fullscreen("platformer_vignette", /atom/movable/screen/fullscreen/platformer)
	player.overlay_fullscreen("platformer_danger", /atom/movable/screen/fullscreen/platformer/danger)
	player.overlay_fullscreen("platformer_grain", /atom/movable/screen/fullscreen/flash/static/platformer)
	player.add_client_colour(/datum/client_colour/platformer, REF(src))
	previous_hud_version = player.hud_used?.hud_version || HUD_STYLE_STANDARD
	player.hud_used?.show_hud(HUD_STYLE_NOHUD)

/// Runs after the HUD signal has been unregistered, so the normal HUD stays.
/datum/component/platformer/proc/stop_presentation(mob/living/carbon/player)
	restore_hand_slots()
	close_pouch(player)
	clear_hand_overlays(player)
	reset_camera(player)
	player.clear_fullscreen("platformer_vignette")
	player.clear_fullscreen("platformer_danger")
	player.clear_fullscreen("platformer_grain")
	player.remove_client_colour(REF(src))
	if(!QDELETED(player))
		player.hud_used?.show_hud(previous_hud_version)

/// Any HUD rebuild is reduced to the two hands and the climbing pouch.
/datum/component/platformer/proc/on_hud_refreshed(mob/living/carbon/player, datum/hud/hud)
	SIGNAL_HANDLER
	if(hud.mymob != player)
		return
	if(hud.hud_version != HUD_STYLE_NOHUD)
		hud.show_hud(HUD_STYLE_NOHUD)
		return
	for(var/hand in 1 to length(player.held_items))
		var/atom/movable/screen/hand_slot = hud.screen_objects[HUD_KEY_HAND_SLOT(hand)]
		if(hand_slot)
			player.client.screen |= hand_slot
		if(player.held_items[hand])
			player.client.screen |= player.held_items[hand]
	player.client.screen |= pouch_slots

/datum/component/platformer/proc/set_grade(mob/living/carbon/player, new_color)
	var/datum/client_colour/grade = player.get_client_colour(REF(src))
	grade?.update_color(new_color, 2 SECONDS)

/// 0 hides the danger effects, 1 shows them in full.
/datum/component/platformer/proc/set_danger(mob/living/carbon/player, amount)
	amount = clamp(amount, 0, 1)
	camera_tremor = round(amount * 5)
	var/atom/movable/screen/fullscreen/glow = player.screens["platformer_danger"]
	var/new_alpha = round(amount * 230, 10)
	if(glow && glow.alpha != new_alpha)
		animate(glow, alpha = new_alpha, time = 0.3 SECONDS)

/// The hand slots show white hands that redden as they tire.
/datum/component/platformer/proc/update_hand_slots(mob/living/carbon/player)
	var/datum/hud/hud = player.hud_used
	if(!hud)
		return
	for(var/hand in 1 to 2)
		var/atom/movable/screen/inventory/hand/slot = hud.screen_objects[HUD_KEY_HAND_SLOT(hand)]
		if(QDELETED(slot))
			continue
		if(!restyled_slots[slot])
			restyled_slots[slot] = list(slot.icon, slot.icon_state)
			slot.icon = PLATFORMER_EFFECTS_ICON
			slot.icon_state = hand == 1 ? "hand_l" : "hand_r"
			slot.update_appearance()
		var/tint = stamina_color(hand)
		if(slot.color != tint)
			slot.color = tint

/datum/component/platformer/proc/restore_hand_slots()
	for(var/atom/movable/screen/inventory/hand/slot as anything in restyled_slots)
		if(QDELETED(slot))
			continue
		var/list/original = restyled_slots[slot]
		slot.icon = original[1]
		slot.icon_state = original[2]
		slot.color = null
		slot.update_appearance()
	restyled_slots.Cut()
