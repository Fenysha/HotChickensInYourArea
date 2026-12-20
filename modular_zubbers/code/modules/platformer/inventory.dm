/// Never worn or shown. It only lends its storage datum to the climbing pouch.
/obj/item/storage/platformer_pouch
	name = "climbing pouch"
	desc = "A pouch strapped across the chest."
	icon = PLATFORMER_SHAFT_ICON
	icon_state = "slot"
	item_flags = ABSTRACT | DROPDEL

/obj/item/storage/platformer_pouch/Initialize(mapload)
	. = ..()
	atom_storage.max_slots = PLATFORMER_POUCH_SLOTS
	atom_storage.max_specific_storage = WEIGHT_CLASS_NORMAL
	atom_storage.max_total_storage = PLATFORMER_POUCH_SLOTS * WEIGHT_CLASS_NORMAL
	atom_storage.animated = FALSE

/datum/component/platformer
	var/obj/item/storage/platformer_pouch/pouch
	/// Slot elements on the screen. Empty while the pouch is closed.
	var/list/atom/movable/screen/platformer_slot/pouch_slots = list()

/// One slot floating around the character. The mouse button picks the hand.
/atom/movable/screen/platformer_slot
	name = "pouch slot"
	icon = PLATFORMER_SHAFT_ICON
	icon_state = "slot"
	plane = HUD_PLANE
	var/index
	var/datum/component/platformer/mode

/atom/movable/screen/platformer_slot/Destroy()
	mode = null
	return ..()

/atom/movable/screen/platformer_slot/Click(location, control, params)
	. = ..()
	if(!mode || usr != mode.parent)
		return
	var/hand = mode.hand_for_press(params2list(params))
	if(hand)
		mode.use_pouch_slot(usr, index, hand)

/atom/movable/screen/platformer_slot/proc/show_item(obj/item/stored)
	cut_overlays()
	name = stored ? stored.name : "empty slot"
	if(!stored)
		return
	var/mutable_appearance/look = new(stored)
	look.plane = FLOAT_PLANE
	look.layer = FLOAT_LAYER
	look.pixel_x = 0
	look.pixel_y = 0
	look.pixel_w = 0
	look.pixel_z = 0
	look.transform = matrix()
	add_overlay(look)

/datum/component/platformer/proc/get_pouch()
	if(!pouch)
		pouch = new(parent)
	return pouch

/datum/component/platformer/proc/toggle_pouch(mob/living/carbon/player)
	if(length(pouch_slots))
		close_pouch(player)
		return
	if(!player.client || player.stat != STABLE)
		return
	get_pouch()
	for(var/index in 1 to PLATFORMER_POUCH_SLOTS)
		var/atom/movable/screen/platformer_slot/slot = new(null, null)
		slot.mode = src
		slot.index = index
		// An arc from the left hip over the head to the right hip.
		var/angle = 210 - (index - 1) * (240 / (PLATFORMER_POUCH_SLOTS - 1))
		slot.screen_loc = "CENTER:[round(cos(angle) * 92, 1)],CENTER:[round(sin(angle) * 80, 1)]"
		slot.alpha = 0
		slot.transform = matrix().Scale(0.4)
		animate(slot, alpha = 255, transform = matrix(), time = 0.2 SECONDS, easing = BACK_EASING | EASE_OUT)
		pouch_slots += slot
	player.client.screen |= pouch_slots
	refresh_pouch()
	player.playsound_local(get_turf(player), 'sound/effects/rustle/rustle1.ogg', 35, TRUE)

/datum/component/platformer/proc/close_pouch(mob/living/carbon/player)
	if(!length(pouch_slots))
		return
	if(player.client)
		player.client.screen -= pouch_slots
	QDEL_LIST(pouch_slots)

/datum/component/platformer/proc/refresh_pouch()
	for(var/atom/movable/screen/platformer_slot/slot as anything in pouch_slots)
		slot.show_item(slot.index <= length(pouch.contents) ? pouch.contents[slot.index] : null)

/datum/component/platformer/proc/use_pouch_slot(mob/living/carbon/player, index, hand)
	if(!pouch || player.incapacitated)
		return
	if(grips[hand])
		player.balloon_alert(player, "that hand is holding on!")
		return
	if(!player.has_hand_for_held_index(hand))
		return
	var/obj/item/held = player.get_item_for_held_index(hand)
	var/obj/item/stored = index <= length(pouch.contents) ? pouch.contents[index] : null
	if(held)
		pouch.atom_storage.attempt_insert(held, player, override = TRUE)
	else if(stored)
		// Not through the player's turf, where loose items fall away.
		pouch.atom_storage.attempt_remove(stored, null, silent = TRUE)
		if(!player.put_in_hand(stored, hand))
			stored.forceMove(pouch)
	refresh_pouch()

/// Puts an item straight into the pouch. Returns FALSE when there is no room.
/datum/component/platformer/proc/stow(mob/living/carbon/player, obj/item/thing)
	get_pouch()
	. = pouch.atom_storage.attempt_insert(thing, player, override = TRUE, messages = FALSE)
	refresh_pouch()

/datum/component/platformer/proc/empty_pouch(mob/living/carbon/player)
	if(!pouch)
		return
	var/turf/drop = get_turf(player)
	if(drop)
		for(var/obj/item/stored in pouch)
			stored.forceMove(drop)
	QDEL_NULL(pouch)
