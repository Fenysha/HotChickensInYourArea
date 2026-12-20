/datum/element/platformer_floor/Attach(datum/target)
	. = ..()
	if(!isturf(target))
		return ELEMENT_INCOMPATIBLE
	ADD_TRAIT(target, TRAIT_PLATFORMER_FLOOR, ELEMENT_TRAIT(type))

/datum/element/platformer_floor/Detach(datum/source)
	REMOVE_TRAIT(source, TRAIT_PLATFORMER_FLOOR, ELEMENT_TRAIT(type))
	return ..()

/datum/element/platformer_grip/Attach(datum/target)
	. = ..()
	if(!isobj(target) && !isturf(target))
		return ELEMENT_INCOMPATIBLE
	ADD_TRAIT(target, TRAIT_PLATFORMER_GRIP, ELEMENT_TRAIT(type))

/datum/element/platformer_grip/Detach(datum/source)
	REMOVE_TRAIT(source, TRAIT_PLATFORMER_GRIP, ELEMENT_TRAIT(type))
	return ..()

/datum/element/platformer_ladder/Attach(datum/target)
	. = ..()
	if(!isturf(target))
		return ELEMENT_INCOMPATIBLE
	ADD_TRAIT(target, TRAIT_PLATFORMER_LADDER, ELEMENT_TRAIT(type))

/datum/element/platformer_ladder/Detach(datum/source)
	REMOVE_TRAIT(source, TRAIT_PLATFORMER_LADDER, ELEMENT_TRAIT(type))
	return ..()

/datum/element/platformer_platform
	var/is_handhold = FALSE

/datum/element/platformer_platform/grippable
	is_handhold = TRUE

/datum/element/platformer_platform/Attach(datum/target)
	. = ..()
	if(!isturf(target))
		return ELEMENT_INCOMPATIBLE
	ADD_TRAIT(target, TRAIT_PLATFORMER_PLATFORM, ELEMENT_TRAIT(type))
	if(is_handhold)
		ADD_TRAIT(target, TRAIT_PLATFORMER_GRIP, ELEMENT_TRAIT(type))

/datum/element/platformer_platform/Detach(datum/source)
	REMOVE_TRAIT(source, TRAIT_PLATFORMER_PLATFORM, ELEMENT_TRAIT(type))
	if(is_handhold)
		REMOVE_TRAIT(source, TRAIT_PLATFORMER_GRIP, ELEMENT_TRAIT(type))
	return ..()

/datum/element/platformer_gate
	var/enable = TRUE
	var/platform = TRUE

/datum/element/platformer_gate/no_platform
	platform = FALSE

/datum/element/platformer_gate/exit
	enable = FALSE
	platform = FALSE

/datum/element/platformer_gate/Attach(datum/target)
	. = ..()
	if(!isturf(target))
		return ELEMENT_INCOMPATIBLE
	if(platform)
		ADD_TRAIT(target, TRAIT_PLATFORMER_PLATFORM, ELEMENT_TRAIT(type))
	RegisterSignal(target, COMSIG_ATOM_ENTERED, PROC_REF(on_entered))

/datum/element/platformer_gate/Detach(datum/source)
	UnregisterSignal(source, COMSIG_ATOM_ENTERED)
	if(platform)
		REMOVE_TRAIT(source, TRAIT_PLATFORMER_PLATFORM, ELEMENT_TRAIT(type))
	return ..()

/datum/element/platformer_gate/proc/on_entered(turf/source, atom/movable/entrant)
	SIGNAL_HANDLER
	if(iscarbon(entrant))
		var/mob/living/carbon/player = entrant
		player.set_platformer_mode(enable)
