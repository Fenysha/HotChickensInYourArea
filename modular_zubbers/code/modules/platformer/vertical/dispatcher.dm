/atom/movable/screen/vertical_subtitle
	screen_loc = "CENTER-7,CENTER+4"
	maptext_width = 480
	maptext_height = 64
	plane = HUD_PLANE
	mouse_opacity = MOUSE_OPACITY_TRANSPARENT
	alpha = 0

/// The shaft's automated voice. It speaks to one climber, with VOX words and a subtitle.
/datum/vertical_dispatcher
	var/mob/living/carbon/listener
	var/atom/movable/screen/vertical_subtitle/subtitle
	var/next_line_at = 0
	/// Last line spoken per topic, so that it is not repeated right away.
	var/list/last_lines = list()
	/// Every word has to exist in GLOB.vox_sounds. A unit test checks this.
	var/static/list/lines = list(
		DISPATCH_INTRO = list(
			"welcome to the maintenance shaft. the elevator is out of service. you are the elevator",
			"attention. this shaft is not a stairway. please proceed up",
			"good day. the exit is up. there is a lot of up",
		),
		DISPATCH_CLIMB = list(
			"do not look down. there is no down",
			"thank you for working without a harness",
			"your progress is accepted. your safety is not",
			"no human has reached this level. please do not ask why",
			"medical is a long way below you now",
			"the top is near. correct. the top is not near",
			"something is moving in the shaft. it is not me",
			"you are working outside your shift. thank you",
		),
		DISPATCH_IDLE = list(
			"do not stop. the shaft is not a hotel",
			"you must move. the wall is not your room",
			"are you okay. do not answer. move",
		),
		DISPATCH_SWEEPER = list(
			"alert. automatic cleanup will begin now. please vacate the shaft",
			"cleanup system activated. you are not permitted to be here",
		),
		DISPATCH_CLOSE = list(
			"warning. cleanup is below you. move up",
			"cleanup can not detect humans. cleanup will not stop",
		),
		DISPATCH_DEATH = list(
			"the shaft is clear. thank you",
			"one human down. many remaining",
			"cleanup complete. please come back to the start",
		),
	)

/datum/vertical_dispatcher/New(mob/living/carbon/listener)
	src.listener = listener

/datum/vertical_dispatcher/Destroy(force)
	if(listener?.client && subtitle)
		listener.client.screen -= subtitle
	QDEL_NULL(subtitle)
	listener = null
	return ..()

/datum/vertical_dispatcher/proc/announce(topic, note, forced = FALSE)
	var/list/choices = lines[topic]
	var/line = pick(choices - last_lines[topic])
	if(speak(line, note, forced))
		last_lines[topic] = line

/// Forced lines ignore the pause between messages.
/datum/vertical_dispatcher/proc/speak(line, note, forced = FALSE)
	if(!listener?.client || (!forced && world.time < next_line_at))
		return FALSE
	next_line_at = world.time + 14 SECONDS
	// A null sound clears whatever is still queued on the channel.
	SEND_SOUND(listener, sound(null, channel = CHANNEL_VOX))
	for(var/word in words_of(line))
		play_vox_word(word, null, listener)
	show_subtitle(line, note)
	return TRUE

/// Splits a line into VOX words. A full stop becomes a pause.
/datum/vertical_dispatcher/proc/words_of(line)
	return splittext(replacetext(line, ".", " ,"), " ")

/datum/vertical_dispatcher/proc/show_subtitle(line, note)
	if(!subtitle)
		subtitle = new(null, null)
	listener.client.screen |= subtitle
	var/text = uppertext(line) + "."
	if(note)
		text = "[note]<br>[text]"
	subtitle.maptext = "<span style='text-align: center; color: #ffcf7a'>[MAPTEXT_GRAND9K(text)]</span>"
	animate(subtitle, alpha = 255, time = 0.3 SECONDS)
	animate(time = 5 SECONDS)
	animate(alpha = 0, time = 1 SECONDS)
