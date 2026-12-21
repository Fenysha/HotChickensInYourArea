#define VERTICAL_PLACE_LADDER "Place an entry ladder here"
#define VERTICAL_SEND "Send a player into the shaft"
#define VERTICAL_RETURN "Return a player"
#define VERTICAL_RETURN_ALL "Return everybody"

ADMIN_VERB(vertical_shaft, R_FUN, "Vertical Shaft", "Build the endless climbing shaft and manage its players.", ADMIN_CATEGORY_FUN)
	if(!GLOB.vertical_ladder)
		if(tgui_alert(user, "Build the shaft? This adds a z-level per biome for the rest of the round and takes a while.", "Vertical Shaft", list("Build", "Cancel")) != "Build")
			return
		message_admins("[key_name_admin(user)] is building the vertical shaft.")
		log_admin("[key_name(user)] built the vertical shaft.")
	var/datum/vertical_ladder/ladder = get_vertical_ladder()
	if(!ladder)
		to_chat(user, span_warning("The shaft could not be built. See the runtime log."))
		return

	var/choice = tgui_input_list(user, "The shaft is on z-levels [ladder.z_levels.Join(", ")]. Climbers: [length(ladder.climbers)].", "Vertical Shaft", list(VERTICAL_PLACE_LADDER, VERTICAL_SEND, VERTICAL_RETURN, VERTICAL_RETURN_ALL))
	switch(choice)
		if(VERTICAL_PLACE_LADDER)
			var/turf/spot = get_turf(user.mob)
			if(!spot)
				return
			new /obj/structure/vertical_entrance(spot)
			log_admin("[key_name(user)] placed a vertical shaft ladder at [AREACOORD(spot)].")
		if(VERTICAL_SEND)
			var/list/candidates = list()
			for(var/mob/living/carbon/candidate in GLOB.player_list)
				if(candidate.stat != DEAD && !candidate.GetComponent(/datum/component/vertical_climber))
					candidates += candidate
			var/mob/living/carbon/target = tgui_input_list(user, "Who goes in?", "Vertical Shaft", candidates)
			if(!QDELETED(target) && ladder.join(target))
				log_admin("[key_name(user)] sent [key_name(target)] into the vertical shaft.")
		if(VERTICAL_RETURN)
			var/list/players = list()
			for(var/datum/component/vertical_climber/climber as anything in ladder.climbers)
				players += climber.parent
			var/mob/living/carbon/target = tgui_input_list(user, "Who comes back?", "Vertical Shaft", players)
			if(target)
				qdel(target.GetComponent(/datum/component/vertical_climber))
				log_admin("[key_name(user)] returned [key_name(target)] from the vertical shaft.")
		if(VERTICAL_RETURN_ALL)
			for(var/datum/component/vertical_climber/climber as anything in ladder.climbers.Copy())
				qdel(climber)
			log_admin("[key_name(user)] returned every climber from the vertical shaft.")

#undef VERTICAL_PLACE_LADDER
#undef VERTICAL_SEND
#undef VERTICAL_RETURN
#undef VERTICAL_RETURN_ALL
