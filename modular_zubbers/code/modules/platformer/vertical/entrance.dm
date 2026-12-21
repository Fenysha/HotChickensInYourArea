/// Rungs climbed on the entrance ladder, two per tile.
#define ENTRANCE_RUNGS 6
#define ENTRANCE_RUNG_HEIGHT 16
#define ENTRANCE_RUNG_TIME (0.4 SECONDS)

/**
 * The way into the shaft from the station. Climbing it plays a short climb three tiles up,
 * then the climber comes out in the start section of the shaft.
 * The sprite is three tiles tall and stands on the tile it is placed on.
 */
/obj/structure/vertical_entrance
	name = "ladder"
	desc = "It goes up. Further than the ceiling should allow."
	icon = 'modular_zubbers/icons/platformer/entrance.dmi'
	icon_state = "ladder"
	anchored = TRUE
	density = FALSE
	resistance_flags = INDESTRUCTIBLE
	/// Mobs on their way up.
	var/list/mob/living/carbon/climbing = list()

/obj/structure/vertical_entrance/examine(mob/user)
	. = ..()
	. += span_notice("Click it to start climbing.")

/obj/structure/vertical_entrance/attack_hand(mob/living/user, list/modifiers)
	. = ..()
	if(.)
		return
	try_climb(user)
	return TRUE

/obj/structure/vertical_entrance/attack_hand_secondary(mob/living/user, list/modifiers)
	try_climb(user)
	return SECONDARY_ATTACK_CANCEL_ATTACK_CHAIN

/obj/structure/vertical_entrance/proc/try_climb(mob/living/carbon/user)
	if(!iscarbon(user) || user.stat != STABLE || user.incapacitated || climbing[user] || user.GetComponent(/datum/component/vertical_climber))
		return
	if(!user.Adjacent(src) || user.buckled || user.pulledby)
		return
	if(GLOB.vertical_ladder?.failed)
		balloon_alert(user, "it's blocked!")
		return
	climbing[user] = TRUE
	// Building takes a while, so it starts while the climber is still on the ladder.
	if(!GLOB.vertical_ladder)
		INVOKE_ASYNC(GLOBAL_PROC, GLOBAL_PROC_REF(get_vertical_ladder))
	INVOKE_ASYNC(src, PROC_REF(climb), user)

/obj/structure/vertical_entrance/proc/climb(mob/living/carbon/user)
	user.stop_pulling()
	user.forceMove(loc)
	user.setDir(NORTH)
	user.add_traits(list(TRAIT_IMMOBILIZED, TRAIT_HANDS_BLOCKED), REF(src))
	var/start_z = user.pixel_z
	var/start_w = user.pixel_w
	for(var/rung in 1 to ENTRANCE_RUNGS)
		if(!still_climbing(user))
			stop_climb(user, start_w, start_z, TRUE)
			return
		// Hand over hand: the body leans to the side of the reaching arm.
		var/side = rung % 2 ? 1 : -1
		animate(user, pixel_z = start_z + rung * ENTRANCE_RUNG_HEIGHT, pixel_w = start_w + side, time = ENTRANCE_RUNG_TIME * 0.7, easing = SINE_EASING | EASE_OUT, flags = ANIMATION_PARALLEL)
		animate(pixel_w = start_w, time = ENTRANCE_RUNG_TIME * 0.3)
		playsound(src, pick('sound/effects/footstep/catwalk1.ogg', 'sound/effects/footstep/catwalk2.ogg', 'sound/effects/footstep/catwalk3.ogg', 'sound/effects/footstep/catwalk4.ogg'), 35, TRUE, -3)
		sleep(ENTRANCE_RUNG_TIME)
	if(!still_climbing(user))
		stop_climb(user, start_w, start_z, TRUE)
		return
	var/start_alpha = user.alpha
	var/datum/vertical_ladder/ladder = GLOB.vertical_ladder
	if(!ladder?.ready)
		balloon_alert(user, "the shaft opens up...")
	// Waits at the top of the ladder for the shaft to be ready.
	ladder = get_vertical_ladder()
	if(!still_climbing(user))
		stop_climb(user, start_w, start_z, TRUE)
		return
	animate(user, alpha = 0, time = 0.3 SECONDS, flags = ANIMATION_PARALLEL)
	sleep(0.3 SECONDS)
	stop_climb(user, start_w, start_z, FALSE)
	user.alpha = start_alpha
	if(QDELETED(user) || !ladder?.join(user))
		if(!QDELETED(user))
			balloon_alert(user, "it's blocked!")

/obj/structure/vertical_entrance/proc/still_climbing(mob/living/carbon/user)
	return !QDELETED(src) && !QDELETED(user) && user.loc == loc && user.stat == STABLE

/obj/structure/vertical_entrance/proc/stop_climb(mob/living/carbon/user, start_w, start_z, fell)
	climbing -= user
	if(QDELETED(user))
		return
	user.remove_traits(list(TRAIT_IMMOBILIZED, TRAIT_HANDS_BLOCKED), REF(src))
	if(fell)
		animate(user, pixel_z = start_z, pixel_w = start_w, alpha = 255, time = 0.2 SECONDS, easing = QUAD_EASING | EASE_IN, flags = ANIMATION_PARALLEL)
		return
	animate(user, pixel_z = start_z, pixel_w = start_w, time = 0, flags = ANIMATION_PARALLEL)
	user.pixel_z = start_z
	user.pixel_w = start_w

#undef ENTRANCE_RUNGS
#undef ENTRANCE_RUNG_HEIGHT
#undef ENTRANCE_RUNG_TIME
