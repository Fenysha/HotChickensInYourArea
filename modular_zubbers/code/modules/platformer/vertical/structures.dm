/area/vertical_shaft
	name = "Vertical Shaft"
	icon_state = "away"
	requires_power = FALSE
	static_lighting = TRUE
	base_lighting_alpha = 70
	base_lighting_color = "#8fa0b8"
	default_gravity = STANDARD_GRAVITY
	area_flags = NOTELEPORT | EVENT_PROTECTED | HIDDEN_AREA

/// The back wall of the shaft, seen from the front.
/turf/open/indestructible/vertical_shaft
	name = "shaft"
	desc = "A long way down."
	icon = PLATFORMER_SHAFT_ICON
	icon_state = "back_riser"
	baseturfs = /turf/open/indestructible/vertical_shaft
	tiled_turf = FALSE
	// Thousands of tiles load in pieces while the server runs, so the shaft takes no part in atmospherics.
	blocks_air = TRUE
	init_air = FALSE

/// Always standard air. Nothing is shared with other tiles or used up.
/turf/open/indestructible/vertical_shaft/return_air()
	return create_gas_mixture()

/turf/open/indestructible/vertical_shaft/remove_air(amount)
	var/datum/gas_mixture/fresh_air = create_gas_mixture()
	return fresh_air.remove(amount)

/turf/open/indestructible/vertical_shaft/assume_air(datum/gas_mixture/giver)
	return !!giver

/// Supplies that are let go fall out of the climb.
/turf/open/indestructible/vertical_shaft/Entered(atom/movable/arrived, atom/old_loc, list/atom/old_locs)
	. = ..()
	if(istype(arrived, /obj/item/vertical))
		animate(arrived, pixel_z = -200, alpha = 0, time = 0.8 SECONDS, easing = QUAD_EASING | EASE_IN)
		addtimer(CALLBACK(src, PROC_REF(lose_item), arrived), 0.8 SECONDS)

/turf/open/indestructible/vertical_shaft/proc/lose_item(obj/item/fallen)
	if(!QDELETED(fallen) && isturf(fallen.loc))
		qdel(fallen)

/turf/open/indestructible/vertical_shaft/riser

/turf/open/indestructible/vertical_shaft/coolant
	icon_state = "back_coolant"

/turf/open/indestructible/vertical_shaft/garden
	icon_state = "back_garden"

/turf/open/indestructible/vertical_shaft/flue
	icon_state = "back_flue"

/turf/open/indestructible/vertical_shaft/ladder
	name = "ladder"
	icon_state = "ladder_riser"

/turf/open/indestructible/vertical_shaft/ladder/Initialize(mapload)
	. = ..()
	AddElement(/datum/element/platformer_ladder)

/turf/open/indestructible/vertical_shaft/ladder/riser

/turf/open/indestructible/vertical_shaft/ladder/coolant
	icon_state = "ladder_coolant"

/turf/open/indestructible/vertical_shaft/ladder/garden
	icon_state = "ladder_garden"

/turf/open/indestructible/vertical_shaft/ladder/flue
	icon_state = "ladder_flue"

/turf/open/indestructible/vertical_shaft/platform
	name = "grate"
	icon_state = "platform_riser"

/turf/open/indestructible/vertical_shaft/platform/Initialize(mapload)
	. = ..()
	AddElement(/datum/element/platformer_platform/grippable)

/turf/open/indestructible/vertical_shaft/platform/riser

/turf/open/indestructible/vertical_shaft/platform/coolant
	icon_state = "platform_coolant"

/turf/open/indestructible/vertical_shaft/platform/garden
	icon_state = "platform_garden"

/turf/open/indestructible/vertical_shaft/platform/flue
	icon_state = "platform_flue"

/turf/closed/indestructible/vertical_shaft
	name = "shaft wall"
	icon = PLATFORMER_SHAFT_ICON
	icon_state = "wall_riser"

/turf/closed/indestructible/vertical_shaft/riser

/turf/closed/indestructible/vertical_shaft/coolant
	icon_state = "wall_coolant"

/turf/closed/indestructible/vertical_shaft/garden
	icon_state = "wall_garden"

/turf/closed/indestructible/vertical_shaft/flue
	icon_state = "wall_flue"

/// Juts out into the shaft without blocking the view past it.
/turf/closed/indestructible/vertical_shaft/beam
	name = "shaft beam"
	opacity = FALSE

/turf/closed/indestructible/vertical_shaft/beam/riser

/turf/closed/indestructible/vertical_shaft/beam/coolant
	icon_state = "wall_coolant"

/turf/closed/indestructible/vertical_shaft/beam/garden
	icon_state = "wall_garden"

/turf/closed/indestructible/vertical_shaft/beam/flue
	icon_state = "wall_flue"

/obj/structure/vertical_hold
	name = "bracket"
	desc = "It should hold. It usually does."
	icon = PLATFORMER_SHAFT_ICON
	icon_state = "hold_riser"
	anchored = TRUE
	density = FALSE
	resistance_flags = INDESTRUCTIBLE

/obj/structure/vertical_hold/Initialize(mapload)
	. = ..()
	AddElement(/datum/element/platformer_grip)

/obj/structure/vertical_hold/riser

/obj/structure/vertical_hold/coolant
	name = "frosted pipe"
	icon_state = "hold_coolant"

/obj/structure/vertical_hold/garden
	name = "thick vine"
	icon_state = "hold_garden"

/obj/structure/vertical_hold/flue
	name = "hot hook"
	icon_state = "hold_flue"

/// Breaks shortly after somebody hangs from it and grows back later.
/obj/structure/vertical_hold/crumbling
	name = "cracked ledge"
	desc = "Do not plan on staying."
	icon_state = "crumble"
	var/breaking = FALSE

/obj/structure/vertical_hold/crumbling/Initialize(mapload)
	. = ..()
	RegisterSignal(src, COMSIG_PLATFORMER_HOLD_GRABBED, PROC_REF(on_grabbed))

/// The hold and its copies in the neighboring sections.
/obj/structure/vertical_hold/crumbling/proc/all_copies()
	. = list(src)
	for(var/turf/tile as anything in GLOB.vertical_ladder?.copies_of(get_turf(src)))
		var/obj/structure/vertical_hold/crumbling/copy = locate() in tile
		if(copy)
			. |= copy

/obj/structure/vertical_hold/crumbling/proc/on_grabbed(datum/source, mob/living/carbon/player)
	SIGNAL_HANDLER
	if(breaking)
		return
	for(var/obj/structure/vertical_hold/crumbling/copy as anything in all_copies())
		copy.start_breaking()

/obj/structure/vertical_hold/crumbling/proc/start_breaking()
	breaking = TRUE
	playsound(src, 'sound/effects/break_stone.ogg', 40, TRUE)
	Shake(1, 1, 1.2 SECONDS)
	addtimer(CALLBACK(src, PROC_REF(break_off)), 1.2 SECONDS)

/obj/structure/vertical_hold/crumbling/proc/break_off()
	RemoveElement(/datum/element/platformer_grip)
	icon_state = "crumble_gone"
	addtimer(CALLBACK(src, PROC_REF(restore)), 5 SECONDS)

/obj/structure/vertical_hold/crumbling/proc/restore()
	AddElement(/datum/element/platformer_grip)
	icon_state = "crumble"
	breaking = FALSE

/// Placed by players. Wears out on its own.
/obj/structure/vertical_hold/piton
	name = "piton"
	desc = "Hammered in by somebody in a hurry."
	icon_state = "piton"

/obj/structure/vertical_hold/piton/Initialize(mapload)
	. = ..()
	QDEL_IN(src, 60 SECONDS)

/obj/structure/vertical_lamp
	name = "shaft lamp"
	icon = PLATFORMER_SHAFT_ICON
	icon_state = "lamp"
	anchored = TRUE
	density = FALSE
	resistance_flags = INDESTRUCTIBLE
	light_range = 4
	light_power = 1.1
	light_color = "#ffd9a0"

/obj/structure/vertical_lamp/riser

/obj/structure/vertical_lamp/coolant
	light_color = "#9fd4ff"

/obj/structure/vertical_lamp/garden
	light_color = "#b6ff9a"

/obj/structure/vertical_lamp/flue
	light_color = "#ff8a5c"

/// Blows steam in a fixed rhythm. The rhythm depends on the column, so that copies stay in step.
/obj/structure/vertical_vent
	name = "steam vent"
	icon = PLATFORMER_SHAFT_ICON
	icon_state = "vent"
	anchored = TRUE
	density = FALSE
	resistance_flags = INDESTRUCTIBLE
	var/phase = 0

/obj/structure/vertical_vent/Initialize(mapload)
	. = ..()
	for(var/datum/vertical_section/section as anything in GLOB.vertical_ladder?.sections)
		if(ISINRANGE(x - section.base_x, 0, VERTICAL_SECTION_WIDTH - 1))
			phase = (x - section.base_x) * 7
			break
	START_PROCESSING(SSfastprocess, src)

/obj/structure/vertical_vent/Destroy(force)
	STOP_PROCESSING(SSfastprocess, src)
	return ..()

/obj/structure/vertical_vent/proc/is_active()
	return (world.time + phase) % (5 SECONDS) < 1.5 SECONDS

/obj/structure/vertical_vent/process(seconds_per_tick)
	var/new_state = is_active() ? "vent_on" : "vent"
	if(icon_state == new_state)
		return
	icon_state = new_state
	if(new_state == "vent_on")
		playsound(src, 'sound/machines/steam_hiss.ogg', 25, TRUE, -3)

/obj/structure/vertical_vent/proc/scald(mob/living/carbon/player, seconds_per_tick)
	player.adjust_fire_loss(10 * seconds_per_tick)
	var/datum/component/platformer/mode = player.GetComponent(/datum/component/platformer)
	if(!mode)
		return
	for(var/hand in 1 to 2)
		mode.stamina[hand] = max(0, mode.stamina[hand] - 25 * seconds_per_tick)

/// Gives each climber one item per visit.
/obj/structure/vertical_supply
	name = "supply box"
	desc = "Somebody keeps refilling it. Nobody knows who."
	icon = PLATFORMER_SHAFT_ICON
	icon_state = "supply"
	anchored = TRUE
	density = FALSE
	resistance_flags = INDESTRUCTIBLE

/obj/structure/vertical_supply/Initialize(mapload)
	. = ..()
	ADD_TRAIT(src, TRAIT_PLATFORMER_INTERACT, INNATE_TRAIT)

/obj/structure/vertical_supply/attack_hand(mob/living/user, list/modifiers)
	. = ..()
	if(.)
		return
	dispense(user)
	return TRUE

/obj/structure/vertical_supply/attack_hand_secondary(mob/living/user, list/modifiers)
	dispense(user)
	return SECONDARY_ATTACK_CANCEL_ATTACK_CHAIN

/obj/structure/vertical_supply/proc/dispense(mob/living/user)
	var/datum/component/vertical_climber/climber = user.GetComponent(/datum/component/vertical_climber)
	var/datum/component/platformer/mode = user.GetComponent(/datum/component/platformer)
	if(!climber || !mode)
		return
	// The box may be a copy that belongs to a neighboring level.
	var/key = "[climber.level + floor((y - climber.section.base_y) / VERTICAL_SECTION_HEIGHT)]"
	if(climber.claimed_supplies[key])
		balloon_alert(user, "empty!")
		return
	var/item_type = pick(/obj/item/vertical/chalk, /obj/item/vertical/piton)
	var/obj/item/supply = new item_type(null)
	if(!mode.stow(user, supply))
		balloon_alert(user, "pouch is full!")
		qdel(supply)
		return
	climber.claimed_supplies[key] = TRUE
	balloon_alert(user, "[supply.name] stowed")
	playsound(src, 'sound/machines/machine_vend.ogg', 30, TRUE)

/// Brings people in from the station.
/obj/structure/vertical_hatch
	name = "shaft access hatch"
	desc = "A draught comes from below. And from above."
	icon = PLATFORMER_SHAFT_ICON
	icon_state = "hatch"
	anchored = TRUE
	density = FALSE
	resistance_flags = INDESTRUCTIBLE

/obj/structure/vertical_hatch/Initialize(mapload)
	. = ..()
	ADD_TRAIT(src, TRAIT_PLATFORMER_INTERACT, INNATE_TRAIT)

/obj/structure/vertical_hatch/attack_hand(mob/living/user, list/modifiers)
	. = ..()
	if(.)
		return
	use_hatch(user)
	return TRUE

/obj/structure/vertical_hatch/attack_hand_secondary(mob/living/user, list/modifiers)
	use_hatch(user)
	return SECONDARY_ATTACK_CANCEL_ATTACK_CHAIN

/obj/structure/vertical_hatch/proc/use_hatch(mob/living/user)
	if(!GLOB.vertical_ladder?.join(user))
		balloon_alert(user, "it won't open!")

/obj/structure/vertical_hatch/exit
	name = "exit hatch"
	desc = "Leads back to where you came from."
	icon_state = "exit"

/obj/structure/vertical_hatch/exit/use_hatch(mob/living/user)
	qdel(user.GetComponent(/datum/component/vertical_climber))

/obj/item/vertical
	abstract_type = /obj/item/vertical
	icon = PLATFORMER_SHAFT_ICON
	w_class = WEIGHT_CLASS_SMALL

/obj/item/vertical/chalk
	name = "grip chalk"
	desc = "Rests both hands at once and makes hanging easier for a while. Click anywhere with the hand that holds it."
	icon_state = "chalk"

/obj/item/vertical/chalk/attack_self(mob/user)
	. = ..()
	if(!.)
		use_chalk(user)

/obj/item/vertical/chalk/interact_with_atom(atom/interacting_with, mob/living/user, list/modifiers)
	return use_chalk(user) ? ITEM_INTERACT_SUCCESS : NONE

/obj/item/vertical/chalk/ranged_interact_with_atom(atom/interacting_with, mob/living/user, list/modifiers)
	return interact_with_atom(interacting_with, user, modifiers)

/obj/item/vertical/chalk/proc/use_chalk(mob/living/user)
	var/datum/component/platformer/mode = user.GetComponent(/datum/component/platformer)a
	if(!mode)
		return FALSE
	mode.stamina = list(100, 100)
	mode.stamina_drain = 0.5
	mode.drain_reset_at = world.time + 12 SECONDS
	user.balloon_alert(user, "hands chalked")
	playsound(user, 'sound/effects/smoke.ogg', 20, TRUE)
	qdel(src)
	return TRUE

/obj/item/vertical/piton
	name = "piton"
	desc = "Click a bare stretch of the shaft within reach to make a handhold for everybody. Lasts one minute."
	icon_state = "piton"

/obj/item/vertical/piton/interact_with_atom(atom/interacting_with, mob/living/user, list/modifiers)
	var/turf/spot = get_turf(interacting_with)
	if(!istype(spot, /turf/open/indestructible/vertical_shaft) || HAS_TRAIT(spot, TRAIT_PLATFORMER_GRIP) || HAS_TRAIT(spot, TRAIT_PLATFORMER_LADDER) || (locate(/obj/structure/vertical_hold) in spot))
		user.balloon_alert(user, "no room here!")
		return ITEM_INTERACT_BLOCKING
	var/list/copies = GLOB.vertical_ladder?.copies_of(spot)
	if(!length(copies))
		copies = list(spot)
	for(var/turf/copy as anything in copies)
		new /obj/structure/vertical_hold/piton(copy)
	playsound(spot, 'sound/items/weapons/smash.ogg', 35, TRUE)
	qdel(src)
	return ITEM_INTERACT_SUCCESS
