/// Follows a climber inside the copied rows of the neighboring section. Invisible by itself.
/atom/movable/vertical_echo
	name = "climber"
	anchored = TRUE
	mouse_opacity = MOUSE_OPACITY_TRANSPARENT

/// Keeps one player's private progress through the shared shaft.
/datum/component/vertical_climber
	dupe_mode = COMPONENT_DUPE_UNIQUE
	var/datum/vertical_ladder/ladder
	/// Sections passed since the start. Decides who can see whom.
	var/level = 0
	var/datum/vertical_section/section
	var/best_height = 0
	/// Height of the start of the current attempt. Height notices count from here.
	var/start_height = 0
	var/last_milestone = 0
	var/last_gain_at = 0
	/// Where the player came from and what they were holding.
	var/turf/return_turf
	var/list/obj/item/stashed = list()
	var/obj/effect/abstract/stash
	var/had_passmob = FALSE
	/// Other climber = image that hides them from this player.
	var/list/hidden = list()
	var/atom/movable/vertical_echo/echo
	var/image/echo_image
	var/echo_level
	/// Clients currently shown the echo.
	var/list/echo_viewers = list()
	var/datum/vertical_monster/monster
	/// Closes the start behind the climber. Shown to this climber only.
	var/list/image/shutter
	var/datum/vertical_dispatcher/dispatcher
	/// Levels whose supply box this player has emptied.
	var/list/claimed_supplies = list()
	var/ambience_channel

/datum/component/vertical_climber/Initialize(datum/vertical_ladder/ladder)
	if(!iscarbon(parent) || !ladder?.ready)
		return COMPONENT_INCOMPATIBLE
	src.ladder = ladder

/datum/component/vertical_climber/RegisterWithParent()
	var/mob/living/carbon/player = parent
	return_turf = get_turf(player)
	had_passmob = player.pass_flags & PASSMOB
	player.pass_flags |= PASSMOB
	player.stop_pulling()
	player.buckled?.unbuckle_mob(player, force = TRUE)
	stash = new
	for(var/obj/item/held in player.held_items)
		if(player.temporarilyRemoveItemFromInventory(held, newloc = stash))
			held.forceMove(stash)
			stashed += held
	ambience_channel = SSsounds.reserve_sound_channel_for_datum(src)
	dispatcher = new(player)
	monster = new(src)
	ladder.climbers += src
	RegisterSignal(player, COMSIG_PLATFORMER_STEPPED, PROC_REF(on_stepped))
	RegisterSignal(player, COMSIG_MOVABLE_PRE_MOVE, PROC_REF(on_pre_move))
	RegisterSignal(player, COMSIG_PLATFORMER_CHECK_FLOOR, PROC_REF(on_check_floor))
	RegisterSignal(player, COMSIG_LIVING_DEATH, PROC_REF(on_death))
	RegisterSignal(player, COMSIG_MOVABLE_PRE_HEAR, PROC_REF(on_hear))
	RegisterSignal(player, COMSIG_MOB_LOGIN, PROC_REF(on_login))
	RegisterSignal(player, COMSIG_MOB_LOGOUT, PROC_REF(on_logout))
	START_PROCESSING(SSplatformer, src)
	begin_run(player)

/datum/component/vertical_climber/UnregisterFromParent()
	var/mob/living/carbon/player = parent
	STOP_PROCESSING(SSplatformer, src)
	UnregisterSignal(player, list(COMSIG_PLATFORMER_STEPPED, COMSIG_MOVABLE_PRE_MOVE, COMSIG_PLATFORMER_CHECK_FLOOR, COMSIG_LIVING_DEATH, COMSIG_MOVABLE_PRE_HEAR, COMSIG_MOB_LOGIN, COMSIG_MOB_LOGOUT))
	ladder.climbers -= src
	for(var/datum/component/vertical_climber/other as anything in ladder.climbers)
		other.set_hidden(src, FALSE)
	for(var/datum/component/vertical_climber/other as anything in hidden.Copy())
		set_hidden(other, FALSE)
	clear_echo()
	set_shutter(FALSE)
	QDEL_NULL(monster)
	QDEL_NULL(dispatcher)
	if(player.client)
		SEND_SOUND(player, sound(null, channel = ambience_channel))
	if(!had_passmob)
		player.pass_flags &= ~PASSMOB
	if(!QDELETED(player))
		player.set_platformer_mode(FALSE)
		if(player.z in ladder.z_levels)
			player.forceMove(return_turf)
	for(var/obj/item/held as anything in stashed)
		if(QDELETED(held))
			continue
		held.forceMove(return_turf)
		if(!QDELETED(player) && player.loc == return_turf)
			player.put_in_hands(held)
	QDEL_NULL(stash)
	ladder.refresh_visibility()

/datum/component/vertical_climber/Destroy(force)
	. = ..()
	ladder = null
	section = null
	return_turf = null
	stashed = null
	shutter = null

/datum/component/vertical_climber/proc/row()
	var/mob/living/carbon/player = parent
	return player.y - section.base_y + 1

/// Rows between the start of the climb and the player. Not bounded by the ring.
/datum/component/vertical_climber/proc/height()
	return level * VERTICAL_SECTION_HEIGHT + row()

/datum/component/vertical_climber/proc/begin_run(mob/living/carbon/player)
	last_gain_at = world.time
	claimed_supplies.Cut()
	monster.sleep_again()
	set_shutter(FALSE)
	level = 0
	section = ladder.section_at(0)
	player.forceMove(ladder.start_tile())
	player.set_platformer_mode(TRUE)
	start_height = height()
	best_height = start_height
	last_milestone = 0
	enter_level(player, 0, TRUE)
	dispatcher.announce(DISPATCH_INTRO, forced = TRUE)

/datum/component/vertical_climber/proc/enter_level(mob/living/carbon/player, new_level, fresh = FALSE)
	var/datum/vertical_biome/old_biome = section.biome
	var/old_level = level
	level = new_level
	section = ladder.section_at(level)
	if(fresh || section.biome != old_biome)
		var/datum/component/platformer/mode = player.GetComponent(/datum/component/platformer)
		mode?.set_grade(player, section.biome.grade)
		play_ambience(player)
		if(!fresh && level > old_level)
			dispatcher.speak(section.biome.arrival_line, forced = TRUE)
	if(level >= 1 && !shutter)
		set_shutter(TRUE)
	if(!monster.awake && section.biome.stage >= VERTICAL_MONSTER_STAGE && level > old_level)
		monster.wake(height() - VERTICAL_MONSTER_HEAD_START)
		dispatcher.announce(DISPATCH_MONSTER, forced = TRUE)
	ladder.refresh_visibility()

/datum/component/vertical_climber/proc/play_ambience(mob/living/carbon/player)
	if(player.client)
		SEND_SOUND(player, sound(section.biome.ambience, repeat = TRUE, wait = FALSE, volume = VERTICAL_AMBIENCE_VOLUME, channel = ambience_channel))

/datum/component/vertical_climber/proc/on_stepped(mob/living/carbon/player, step_x, step_y, delay)
	SIGNAL_HANDLER
	keep_in_section(player, step_x, step_y, delay)
	update_echo(player)
	if(height() > best_height)
		best_height = height()
		last_gain_at = world.time

/// The start cannot be entered again from above.
/datum/component/vertical_climber/proc/on_pre_move(mob/living/carbon/player, atom/new_loc)
	SIGNAL_HANDLER
	if(level != 1 || !isturf(new_loc) || new_loc.z != section.z)
		return
	if(new_loc.y < section.base_y && new_loc.y <= player.y)
		return COMPONENT_MOVABLE_BLOCK_PRE_MOVE

/datum/component/vertical_climber/proc/on_check_floor(mob/living/carbon/player, turf/location)
	SIGNAL_HANDLER
	if(level == 1 && location?.y == section.base_y)
		return PLATFORMER_FLOOR_FOUND

/// A hatch across the top of the start, only for the climber who has left it.
/datum/component/vertical_climber/proc/set_shutter(closed)
	var/mob/living/carbon/player = parent
	if(!closed)
		if(shutter)
			player.client?.images -= shutter
		shutter = null
		return
	if(shutter)
		return
	shutter = list()
	var/datum/vertical_section/first = ladder.section_at(1)
	for(var/column in 2 to VERTICAL_SECTION_WIDTH - 1)
		var/image/plate = image(PLATFORMER_EFFECTS_ICON, ladder.tile_at(first, column, 0), "shutter", ABOVE_OBJ_LAYER)
		plate.mouse_opacity = MOUSE_OPACITY_TRANSPARENT
		plate.pixel_w = column < VERTICAL_CENTER_COLUMN ? -ICON_SIZE_X : ICON_SIZE_X
		plate.alpha = 0
		animate(plate, pixel_w = 0, alpha = 255, time = 0.4 SECONDS, easing = CUBIC_EASING | EASE_OUT)
		shutter += plate
	player.client?.images += shutter
	player.playsound_local(ladder.tile_at(first, VERTICAL_CENTER_COLUMN, 0), 'sound/machines/blastdoor.ogg', 40, FALSE)

/// Moves a player who walked into a copied row to the original of that row.
/datum/component/vertical_climber/proc/keep_in_section(mob/living/carbon/player, step_x = 0, step_y = 0, delay = 0)
	var/row = row()
	if(row >= 1 && row <= VERTICAL_SECTION_HEIGHT)
		return
	var/shift = floor((row - 1) / VERTICAL_SECTION_HEIGHT)
	if(level + shift < 0 || (level >= 1 && level + shift < 1))
		return
	var/turf/target = ladder.tile_at(ladder.section_at(level + shift), player.x - section.base_x + 1, row - shift * VERTICAL_SECTION_HEIGHT)
	var/datum/component/platformer/mode = player.GetComponent(/datum/component/platformer)
	if(mode)
		mode.relocate(player, target, step_x, step_y, delay)
	else
		player.forceMove(target)
	monster.lose_place()
	enter_level(player, level + shift)

/datum/component/vertical_climber/process(seconds_per_tick)
	var/mob/living/carbon/player = parent
	if(player.stat == DEAD)
		return
	var/column = player.x - section.base_x + 1
	var/row = row()
	// Admins and other outside forces may take the player away.
	if(!isturf(player.loc) || player.z != section.z || column < 1 || column > VERTICAL_SECTION_WIDTH || row <= -VERTICAL_PAD || row > VERTICAL_SECTION_HEIGHT + VERTICAL_PAD)
		qdel(src)
		return
	keep_in_section(player)
	update_echo(player)
	var/obj/structure/vertical_vent/vent = locate() in player.loc
	if(vent?.is_active())
		vent.scald(player, seconds_per_tick)
	monster.advance(player, seconds_per_tick)
	if(QDELETED(src) || player.stat == DEAD)
		return
	var/climbed = best_height - start_height
	if(climbed >= last_milestone + VERTICAL_MILESTONE)
		last_milestone = floor(climbed / VERTICAL_MILESTONE) * VERTICAL_MILESTONE
		dispatcher.show_height(last_milestone)
	if(world.time >= dispatcher.next_line_at)
		dispatcher.announce(world.time > last_gain_at + 20 SECONDS ? DISPATCH_IDLE : DISPATCH_CLIMB)

/datum/component/vertical_climber/proc/on_death(mob/living/carbon/player)
	SIGNAL_HANDLER
	clear_echo()
	monster.sleep_again()
	var/climbed = max(best_height - start_height, 0)
	dispatcher.announce(DISPATCH_DEATH, "[climbed] m", forced = TRUE)
	to_chat(player, span_boldnotice("You climbed [climbed] metres. The next attempt starts shortly."))
	addtimer(CALLBACK(src, PROC_REF(retry)), VERTICAL_RESPAWN_DELAY, TIMER_UNIQUE | TIMER_OVERRIDE)

/datum/component/vertical_climber/proc/retry()
	var/mob/living/carbon/player = parent
	if(player.stat != DEAD)
		return
	player.revive(ADMIN_HEAL_ALL, force_grab_ghost = TRUE)
	if(player.stat == DEAD)
		qdel(src)
		return
	begin_run(player)

/datum/component/vertical_climber/proc/on_hear(mob/living/carbon/player, list/hearing_args)
	SIGNAL_HANDLER
	var/atom/movable/speaker = hearing_args[HEARING_SPEAKER]
	if(speaker == player || !isliving(speaker))
		return
	var/datum/component/vertical_climber/other = speaker.GetComponent(/datum/component/vertical_climber)
	if(other && other.level != level)
		return COMSIG_MOVABLE_CANCEL_HEARING

/datum/component/vertical_climber/proc/on_login(mob/living/carbon/player)
	SIGNAL_HANDLER
	hidden.Cut()
	play_ambience(player)
	if(shutter)
		player.client.images += shutter
	ladder.refresh_visibility()

/datum/component/vertical_climber/proc/on_logout(mob/living/carbon/player)
	SIGNAL_HANDLER
	hidden.Cut()

/// Covers another climber with an empty image for this client only.
/datum/component/vertical_climber/proc/set_hidden(datum/component/vertical_climber/other, hide)
	var/mob/living/carbon/player = parent
	var/image/cover = hidden[other]
	if(!hide)
		if(cover)
			hidden -= other
			player.client?.images -= cover
		return
	if(cover || !player.client)
		return
	cover = image(icon = 'icons/effects/effects.dmi', loc = other.parent, icon_state = "nothing")
	cover.override = TRUE
	cover.mouse_opacity = MOUSE_OPACITY_TRANSPARENT
	hidden[other] = cover
	player.client.images += cover

/// Shows a player near the edge of a section to climbers across that edge, who are physically elsewhere.
/datum/component/vertical_climber/proc/update_echo(mob/living/carbon/player)
	var/row = row()
	var/new_level
	if(row > VERTICAL_SECTION_HEIGHT - VERTICAL_PAD)
		new_level = level + 1
	else if(row <= VERTICAL_PAD)
		new_level = level - 1
	if(isnull(new_level) || length(ladder.climbers) < 2)
		clear_echo()
		return
	var/turf/place = ladder.tile_at(ladder.section_at(new_level), player.x - section.base_x + 1, row + (level - new_level) * VERTICAL_SECTION_HEIGHT)
	if(!echo)
		echo = new(place)
		echo_image = image(loc = echo)
	echo.glide_size = player.glide_size
	if(echo.loc != place)
		echo.forceMove(place)
	echo_image.appearance = player.appearance
	echo_image.dir = player.dir
	echo_image.mouse_opacity = MOUSE_OPACITY_TRANSPARENT
	if(echo_level != new_level)
		echo_level = new_level
		refresh_echo_viewers()

/datum/component/vertical_climber/proc/refresh_echo_viewers()
	if(!echo)
		return
	var/list/new_viewers = list()
	for(var/datum/component/vertical_climber/other as anything in ladder.climbers)
		var/mob/living/carbon/viewer = other.parent
		if(other != src && other.level == echo_level && viewer.client)
			new_viewers += viewer.client
	for(var/client/viewer as anything in echo_viewers - new_viewers)
		viewer?.images -= echo_image
	for(var/client/viewer as anything in new_viewers - echo_viewers)
		viewer.images += echo_image
	echo_viewers = new_viewers

/datum/component/vertical_climber/proc/clear_echo()
	if(!echo)
		return
	for(var/client/viewer as anything in echo_viewers)
		viewer?.images -= echo_image
	echo_viewers.Cut()
	echo_level = null
	echo_image = null
	QDEL_NULL(echo)
