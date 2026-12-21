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
	/// Ordinary lines wait for this time.
	var/next_line_at = 0
	/// No line starts before this time.
	var/next_forced_at = 0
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
		DISPATCH_MONSTER = list(
			"alert. unknown biological entity detected in the shaft. do not stop",
			"warning. hostile life form is below you. it is fast",
		),
		DISPATCH_CLOSE = list(
			"warning. the entity is below you. move up",
			"do not look down. run",
		),
		DISPATCH_DEATH = list(
			"the shaft is clear. thank you",
			"one human down. many remaining",
			"life form not detected. please come back to the start",
		),
	)

/datum/vertical_dispatcher/New(mob/living/carbon/listener)
	src.listener = listener

/datum/vertical_dispatcher/Destroy(force)
	if(listener?.client)
		listener.client.screen -= list(subtitle, height_notice)
	QDEL_NULL(subtitle)
	QDEL_NULL(height_notice)
	listener = null
	return ..()

/datum/vertical_dispatcher/proc/announce(topic, note, forced = FALSE)
	var/list/choices = lines[topic]
	var/line = pick(choices - last_lines[topic])
	if(speak(line, note, forced))
		last_lines[topic] = line

/// Forced lines ignore the long pause between ordinary messages, but never cut each other off.
/datum/vertical_dispatcher/proc/speak(line, note, forced = FALSE)
	if(!listener?.client || world.time < next_forced_at || (!forced && world.time < next_line_at))
		return FALSE
	next_forced_at = world.time + 10 SECONDS
	next_line_at = world.time + rand(VERTICAL_DISPATCH_MIN_GAP, VERTICAL_DISPATCH_MAX_GAP)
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

/// Big height notice in the middle of the screen.
/atom/movable/screen/vertical_height
	screen_loc = "CENTER-7,CENTER+1"
	maptext_width = 480
	maptext_height = 64
	plane = HUD_PLANE
	mouse_opacity = MOUSE_OPACITY_TRANSPARENT
	alpha = 0

/datum/vertical_dispatcher
	var/atom/movable/screen/vertical_height/height_notice

/datum/vertical_dispatcher/proc/show_height(metres)
	if(!listener?.client)
		return
	if(!height_notice)
		height_notice = new(null, null)
	listener.client.screen |= height_notice
	height_notice.maptext = "<span style='text-align: center; color: #f4efe6; font-family: \"Grand9K Pixel\"; font-size: 18pt; -dm-text-outline: 2px black'>[metres] M</span>"
	height_notice.transform = matrix(1.4, 0, 0, 0, 1.4, 0)
	animate(height_notice, alpha = 255, transform = matrix(), time = 0.4 SECONDS, easing = BACK_EASING | EASE_OUT)
	animate(time = 2 SECONDS)
	animate(alpha = 0, time = 1 SECONDS)
	listener.playsound_local(null, 'sound/machines/ping.ogg', 15, FALSE, pressure_affected = FALSE)
