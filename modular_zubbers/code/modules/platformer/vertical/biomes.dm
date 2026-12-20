/**
 * A themed stretch of the shaft. Each biome owns numbered section maps in _maps/templates/vertical.
 * To add a section, save <id>_<number>.dmm there and raise section_count.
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
	/// Screen tint while inside.
	var/grade = "#ffffff"
	var/ambience
	/// Spoken on arrival. Uses VOX words only.
	var/arrival_line

/datum/vertical_biome/proc/map_path(number)
	return "_maps/templates/vertical/[id]_[number].dmm"

/// Map numbers of this biome in the order they are climbed.
/datum/vertical_biome/proc/section_order()
	var/list/order = list()
	for(var/number in 1 to section_count)
		if(number != opening_section)
			order += number
	shuffle_inplace(order)
	if(opening_section)
		order.Insert(1, opening_section)
	return order

/datum/vertical_biome/riser
	name = "Maintenance Riser"
	id = "riser"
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
