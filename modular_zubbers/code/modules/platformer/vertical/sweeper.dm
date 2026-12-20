/// Invisible anchor for the sweeper image. Only the hunted player sees the image.
/atom/movable/vertical_sweeper_anchor
	name = "shaft sweeper"
	anchored = TRUE
	mouse_opacity = MOUSE_OPACITY_TRANSPARENT

/**
 * The Sweeper: an automated rig that scrubs the shaft from wall to wall and never stops.
 * Each climber has their own, because progress is personal. It lives in height units rather than on a tile.
 */
/datum/vertical_sweeper
	var/datum/component/vertical_climber/climber
	var/awake = FALSE
	/// Height of the brush tips, in the same units as the climber's height().
	var/position = 0
	var/atom/movable/vertical_sweeper_anchor/anchor
	var/image/body
	var/client/shown_to
	var/next_rumble = 0
	var/next_heartbeat = 0
	var/next_close_line = 0

/datum/vertical_sweeper/New(datum/component/vertical_climber/climber)
	src.climber = climber

/datum/vertical_sweeper/Destroy(force)
	sleep_again()
	climber = null
	return ..()

/datum/vertical_sweeper/proc/wake(start_position)
	awake = TRUE
	position = start_position
	var/mob/living/carbon/player = climber.parent
	player.playsound_local(null, 'sound/machines/warning-buzzer.ogg', 60, FALSE, pressure_affected = FALSE)

/datum/vertical_sweeper/proc/sleep_again()
	awake = FALSE
	lose_place()
	var/mob/living/carbon/player = climber?.parent
	var/datum/component/platformer/mode = player?.GetComponent(/datum/component/platformer)
	mode?.set_danger(player, 0)

/// Drops the visible rig. It reappears in the right place on the next tick.
/datum/vertical_sweeper/proc/lose_place()
	shown_to?.images -= body
	shown_to = null
	body = null
	QDEL_NULL(anchor)

/datum/vertical_sweeper/proc/current_speed(gap)
	. = min(VERTICAL_SWEEPER_BASE_SPEED + max(climber.level, 0) * VERTICAL_SWEEPER_SPEED_PER_SECTION, VERTICAL_SWEEPER_MAX_SPEED)
	if(gap > VERTICAL_SWEEPER_LEASH)
		. *= 2.5

/datum/vertical_sweeper/proc/advance(mob/living/carbon/player, seconds_per_tick)
	if(!awake)
		return
	var/gap = climber.height() - position
	var/speed = current_speed(gap)
	position += speed * seconds_per_tick
	gap -= speed * seconds_per_tick
	show_body(player, speed)
	var/datum/component/platformer/mode = player.GetComponent(/datum/component/platformer)
	mode?.set_danger(player, (12 - gap) / 12)
	if(gap <= 0)
		catch_player(player)
		return
	if(gap < 18 && world.time >= next_rumble)
		next_rumble = world.time + 1.2 SECONDS
		player.playsound_local(null, 'sound/effects/tank_treads.ogg', clamp(75 - gap * 3, 15, 75), TRUE, pressure_affected = FALSE)
	if(gap < 10 && world.time >= next_heartbeat)
		next_heartbeat = world.time + 0.9 SECONDS
		player.playsound_local(null, 'sound/effects/singlebeat.ogg', 60, FALSE, pressure_affected = FALSE)
	if(gap < 8 && world.time >= next_close_line)
		next_close_line = world.time + 40 SECONDS
		climber.dispatcher.announce(DISPATCH_CLOSE)

/datum/vertical_sweeper/proc/show_body(mob/living/carbon/player, speed)
	var/row = floor(position) - climber.level * VERTICAL_SECTION_HEIGHT
	if(!player.client || row <= -VERTICAL_PAD || row > VERTICAL_SECTION_HEIGHT + VERTICAL_PAD)
		lose_place()
		return
	var/turf/place = climber.ladder.tile_at(climber.section, VERTICAL_CENTER_COLUMN, row)
	if(!anchor)
		anchor = new(place)
		body = image('modular_zubbers/icons/platformer/sweeper.dmi', anchor, "sweeper", ABOVE_ALL_MOB_LAYER)
		// The brushes fill the anchor's tile and the hull hangs below it.
		body.pixel_w = -192
		body.pixel_z = -96
		body.mouse_opacity = MOUSE_OPACITY_TRANSPARENT
		SET_PLANE_EXPLICIT(body, ABOVE_GAME_PLANE, anchor)
	if(shown_to != player.client)
		shown_to?.images -= body
		shown_to = player.client
		shown_to.images += body
	anchor.glide_size = DELAY_TO_GLIDE_SIZE(max(1 SECONDS / speed, world.tick_lag))
	if(anchor.loc != place)
		anchor.forceMove(place)

/datum/vertical_sweeper/proc/catch_player(mob/living/carbon/player)
	playsound(player, 'sound/machines/blender.ogg', 70, TRUE)
	to_chat(player, span_userdanger("The brushes drag you under!"))
	player.death()
