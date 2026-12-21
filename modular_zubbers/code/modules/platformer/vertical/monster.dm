/// Invisible anchor for the monster image. Only the hunted player sees the image.
/atom/movable/vertical_monster_anchor
	name = "something below"
	anchored = TRUE
	mouse_opacity = MOUSE_OPACITY_TRANSPARENT

/**
 * The thing in the shaft. It wakes when a climber enters a biome of VERTICAL_MONSTER_STAGE or above and climbs after them.
 * Each climber has their own, because progress is personal. It lives in height units rather than on a tile.
 *
 * The sprite and sounds are placeholders. Replace the vars below.
 */
/datum/vertical_monster
	var/icon = 'modular_zubbers/icons/platformer/monster.dmi'
	var/icon_state = "monster"
	/// Offsets that put the top of the sprite at the monster's height, centered on the shaft.
	var/sprite_offset_x = -32
	var/sprite_offset_y = -64
	var/wake_sound = 'sound/mobs/non-humanoids/space_dragon/space_dragon_roar.ogg'
	var/list/near_sounds = list(
		'sound/mobs/non-humanoids/hiss/lowHiss1.ogg',
		'sound/mobs/non-humanoids/hiss/lowHiss2.ogg',
		'sound/mobs/non-humanoids/hiss/lowHiss3.ogg',
		'sound/mobs/non-humanoids/hiss/lowHiss4.ogg',
	)
	var/catch_sound = 'sound/effects/goresplat.ogg'

	var/datum/component/vertical_climber/climber
	var/awake = FALSE
	/// Height of the top of the monster, in the same units as the climber's height().
	var/position = 0
	var/atom/movable/vertical_monster_anchor/anchor
	var/image/body
	var/client/shown_to
	var/next_near_sound = 0
	var/next_heartbeat = 0
	var/next_close_line = 0

/datum/vertical_monster/New(datum/component/vertical_climber/climber)
	src.climber = climber

/datum/vertical_monster/Destroy(force)
	sleep_again()
	climber = null
	return ..()

/datum/vertical_monster/proc/wake(start_position)
	awake = TRUE
	position = start_position
	var/mob/living/carbon/player = climber.parent
	player.playsound_local(null, wake_sound, 45, FALSE, pressure_affected = FALSE)

/datum/vertical_monster/proc/sleep_again()
	awake = FALSE
	lose_place()
	var/mob/living/carbon/player = climber?.parent
	var/datum/component/platformer/mode = player?.GetComponent(/datum/component/platformer)
	mode?.set_danger(player, 0)

/// Drops the visible monster. It reappears in the right place on the next tick.
/datum/vertical_monster/proc/lose_place()
	shown_to?.images -= body
	shown_to = null
	body = null
	QDEL_NULL(anchor)

/datum/vertical_monster/proc/current_speed(gap)
	. = min(VERTICAL_MONSTER_BASE_SPEED + max(climber.level, 0) * VERTICAL_MONSTER_SPEED_PER_SECTION, VERTICAL_MONSTER_MAX_SPEED)
	if(gap > VERTICAL_MONSTER_LEASH)
		. *= 2.5

/datum/vertical_monster/proc/advance(mob/living/carbon/player, seconds_per_tick)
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
	if(gap < 18 && world.time >= next_near_sound)
		next_near_sound = world.time + rand(2 SECONDS, 4 SECONDS)
		player.playsound_local(null, pick(near_sounds), clamp(55 - gap * 2, 15, 55), TRUE, pressure_affected = FALSE)
	if(gap < 10 && world.time >= next_heartbeat)
		next_heartbeat = world.time + 0.9 SECONDS
		player.playsound_local(null, 'sound/effects/singlebeat.ogg', 50, FALSE, pressure_affected = FALSE)
	if(gap < 8 && world.time >= next_close_line)
		next_close_line = world.time + 90 SECONDS
		climber.dispatcher.announce(DISPATCH_CLOSE, forced = TRUE)

/datum/vertical_monster/proc/show_body(mob/living/carbon/player, speed)
	var/row = floor(position) - climber.level * VERTICAL_SECTION_HEIGHT
	if(!player.client || row <= -VERTICAL_PAD || row > VERTICAL_SECTION_HEIGHT + VERTICAL_PAD)
		lose_place()
		return
	var/turf/place = climber.ladder.tile_at(climber.section, VERTICAL_CENTER_COLUMN, row)
	if(!anchor)
		anchor = new(place)
		body = image(icon, anchor, icon_state, ABOVE_ALL_MOB_LAYER)
		body.pixel_w = sprite_offset_x
		body.pixel_z = sprite_offset_y
		body.mouse_opacity = MOUSE_OPACITY_TRANSPARENT
		SET_PLANE_EXPLICIT(body, ABOVE_GAME_PLANE, anchor)
	if(shown_to != player.client)
		shown_to?.images -= body
		shown_to = player.client
		shown_to.images += body
	anchor.glide_size = DELAY_TO_GLIDE_SIZE(max(1 SECONDS / speed, world.tick_lag))
	if(anchor.loc != place)
		anchor.forceMove(place)

/datum/vertical_monster/proc/catch_player(mob/living/carbon/player)
	playsound(player, catch_sound, 70, TRUE)
	to_chat(player, span_userdanger("Something drags you down into the dark!"))
	player.death()
