/**
 * A themed stretch of the shaft with a z-level of its own, filled with as many sections as fit.
 * Each biome owns numbered section maps in _maps/templates/vertical: <id>_<number>.dmm.
 * To add a section, save the next number there and raise section_count.
 * An optional <id>_transition.dmm closes the biome and leads into the next one.
 */
/datum/vertical_biome
	abstract_type = /datum/vertical_biome
	var/name
	var/id
	/// Biomes follow each other in ascending order of stage.
	var/stage = 0
	var/section_count = 4
	/// Map number that must open the biome, if any.
	var/opening_section
	/// Most sections to place, or 0 for as many as the z-level holds.
	var/section_limit = 0
	/// Screen tint while inside.
	var/grade = "#ffffff"
	var/ambience
	/// Spoken on arrival. Uses VOX words only.
	var/arrival_line

/datum/vertical_biome/proc/map_path(number)
	return "_maps/templates/vertical/[id]_[number].dmm"

/datum/vertical_biome/proc/transition_path()
	return "_maps/templates/vertical/[id]_transition.dmm"

/**
 * Map paths of this biome in climbing order.
 * The maps are dealt from a shuffled deck, so that the same map never comes twice in a row.
 * The endless biome ends on a copy of its first map, where the climb loops back.
 */
/datum/vertical_biome/proc/section_sequence(count, endless)
	var/list/numbers = list()
	for(var/number in 1 to section_count)
		if(fexists(map_path(number)))
			numbers += number
	if(!length(numbers))
		CRASH("The [name] biome has no section maps")
	. = list()
	if(opening_section && (opening_section in numbers))
		. += map_path(opening_section)
	var/closing
	if(endless)
		closing = TRUE
	else if(fexists(transition_path()))
		closing = transition_path()
	var/list/deck = list()
	var/last_number = opening_section
	while(length(.) < count - (closing ? 1 : 0))
		if(!length(deck))
			deck = numbers.Copy()
			if(length(deck) > 1)
				deck -= opening_section
			shuffle_inplace(deck)
			if(length(deck) > 1 && deck[1] == last_number)
				deck.Swap(1, length(deck))
		last_number = deck[1]
		deck.Cut(1, 2)
		. += map_path(last_number)
	if(endless)
		. += .[1]
	else if(closing)
		. += closing

/datum/vertical_biome/riser
	name = "ladder1 Riser"
	id = "ladder1"
	stage = 1
	opening_section = 1
	grade = "#eadfca"
	ambience = 'sound/ambience/maintenance/source_corridor2.ogg'
	arrival_line = "you have reached maintenance level one. yes. one"

/datum/vertical_biome/coolant
	name = "Coolant Main"
	id = "coolant"
	stage = 2
	grade = "#c4dcf0"
	ambience = 'sound/ambience/engineering/ambiatmos.ogg'
	arrival_line = "you have reached the coolant section. surface is cold"

/datum/vertical_biome/garden
	name = "Overgrown Trunk"
	id = "garden"
	stage = 3
	grade = "#cfe6bc"
	ambience = 'sound/ambience/ruin/ambiruin2.ogg'
	arrival_line = "you have reached hydroponics. the plant life is not hostile"

/datum/vertical_biome/flue
	name = "Reactor Flue"
	id = "flue"
	stage = 4
	grade = "#f2c3a6"
	ambience = 'sound/ambience/lavaland/magma.ogg'
	arrival_line = "danger. you have reached the reactor vent. heat is extreme"
