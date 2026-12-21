/datum/unit_test/platformer/Run()
	var/turf/base = run_loc_floor_bottom_left
	var/mob/living/carbon/human/player = allocate(/mob/living/carbon/human/consistent, base)
	base.AddElement(/datum/element/platformer_floor)
	player.set_platformer_mode(TRUE)
	var/datum/component/platformer/mode = player.GetComponent(/datum/component/platformer)
	TEST_ASSERT_NOTNULL(mode, "Platformer did not start")
	mode.process(0.05)
	TEST_ASSERT_EQUAL(player.loc, base, "Fell through a marked floor")

	// Without a cursor, jumps go straight up and come back down. A full charge goes higher.
	var/room = run_loc_floor_top_right.y - base.y
	var/list/peaks = list()
	for(var/charged in list(FALSE, TRUE))
		mode.on_key_down(player, "Space")
		TEST_ASSERT_NOTNULL(mode.charge_start, "Could not charge a jump")
		if(charged)
			mode.charge_start -= 1 SECONDS
		mode.on_release(player)
		TEST_ASSERT(mode.airborne, "The jump did not leave the ground")
		var/peak = 0
		for(var/tick in 1 to 80)
			mode.process(0.05)
			peak = max(peak, player.y - base.y)
			if(!mode.airborne)
				break
		TEST_ASSERT(!mode.airborne, "The jump never landed")
		TEST_ASSERT_EQUAL(player.loc, base, "The jump did not return to the floor")
		TEST_ASSERT(peak >= 1, "The jump did not rise")
		peaks += peak
	if(room >= 4)
		TEST_ASSERT(peaks[2] > peaks[1], "A charged jump was not higher than a tap")
	TEST_ASSERT_EQUAL(player.get_brute_loss(), 0, "A normal jump caused fall damage")

	var/turf/above = get_step(base, NORTH)
	above.AddElement(/datum/element/platformer_ladder)
	player.forceMove(above)
	mode.process(0.05)
	TEST_ASSERT_EQUAL(player.loc, above, "Fell off a ladder")
	above.RemoveElement(/datum/element/platformer_ladder)

	// A hold caught in flight stops the fall and turns the momentum into a swing.
	var/obj/structure/hold = allocate(/obj/structure, above)
	hold.AddElement(/datum/element/platformer_grip)
	mode.start_flight(player, 4, -3)
	mode.on_click(player, hold, list(LEFT_CLICK = TRUE))
	TEST_ASSERT(!mode.airborne, "Catching a hold did not stop the flight")
	TEST_ASSERT(mode.swing_velocity != 0, "Catching a hold in flight did not swing the body")
	mode.process(0.05)
	TEST_ASSERT_EQUAL(player.loc, above, "Failed to hang from a handhold")
	TEST_ASSERT(mode.stamina[1] < 100 && mode.stamina[2] == 100, "Hands shared stamina")

	// The other hand reaches higher and the body follows it, while the first hand keeps its hold.
	var/turf/higher = get_step(above, NORTH)
	var/obj/structure/upper = allocate(/obj/structure, higher)
	upper.AddElement(/datum/element/platformer_grip)
	mode.on_click(player, upper, list(RIGHT_CLICK = TRUE))
	TEST_ASSERT_EQUAL(mode.grips[2], upper, "Could not grab a hold above")
	mode.next_climb = 0
	mode.process(0.05)
	TEST_ASSERT_EQUAL(player.loc, higher, "The body did not follow the leading hand")
	TEST_ASSERT_EQUAL(mode.grips[1], hold, "The lower hand let go of a hold within reach")

	mode.stamina[1] = 0.1
	mode.stamina[2] = 0.1
	mode.process(0.05)
	TEST_ASSERT(!mode.grips[1] && !mode.grips[2], "Exhaustion did not release the grips")
	for(var/tick in 1 to 40)
		mode.process(0.05)
		if(!mode.airborne)
			break
	TEST_ASSERT_EQUAL(player.loc, base, "Letting go did not drop the player to the floor")
	TEST_ASSERT_EQUAL(player.get_brute_loss(), 0, "A short drop caused fall damage")

	// Landing at the end of a long fall hurts.
	mode.start_flight(player, 0, -10)
	mode.fall_peak_y = player.y + 10
	mode.process(0.05)
	TEST_ASSERT(!mode.airborne, "Did not land on the floor")
	TEST_ASSERT(player.get_brute_loss() > 0, "A long fall caused no damage")
	player.set_platformer_mode(FALSE)
	TEST_ASSERT_NULL(player.GetComponent(/datum/component/platformer), "Mode did not turn off")


/// Builds a small shaft and checks everything the seamless transitions rely on.
/datum/unit_test/vertical_shaft
	priority = TEST_LONGER

/datum/unit_test/vertical_shaft/Run()
	var/datum/vertical_dispatcher/voice = allocate(/datum/vertical_dispatcher)
	var/list/spoken = list()
	for(var/topic in voice.lines)
		spoken += voice.lines[topic]
	for(var/datum/vertical_biome/biome_type as anything in valid_subtypesof(/datum/vertical_biome))
		spoken += biome_type::arrival_line
	for(var/line in spoken)
		for(var/word in voice.words_of(line))
			if(!GLOB.vox_sounds[word])
				TEST_FAIL("The dispatcher has no recording of \"[word]\"")

	var/datum/vertical_ladder/previous = GLOB.vertical_ladder
	var/datum/vertical_ladder/ladder = new
	ladder.sections_per_biome = 3
	GLOB.vertical_ladder = ladder
	ladder.build()
	TEST_ASSERT(ladder.ready, "The shaft was not built")
	var/height_rows = ladder.section_height
	var/count = length(ladder.sections)
	TEST_ASSERT_EQUAL(length(ladder.z_levels), length(ladder.biomes), "Biomes do not have a z-level each")
	TEST_ASSERT_EQUAL(count, 1 + 3 * length(ladder.biomes), "Wrong number of sections")

	// Each copied row must match its original tile by tile.
	for(var/datum/vertical_section/section as anything in ladder.sections)
		for(var/column in 1 to ladder.section_width)
			for(var/row in 1 to ladder.pad)
				check_copy(ladder.tile_at(section, column, height_rows + row), ladder.tile_at(section.above, column, row))
				if(section.below)
					check_copy(ladder.tile_at(section, column, row - ladder.pad), ladder.tile_at(section.below, column, height_rows - ladder.pad + row))
	var/datum/vertical_section/last = ladder.sections[count]
	TEST_ASSERT_EQUAL(ladder.section_at(count), ladder.sections[ladder.loop_start + 1], "The last biome does not loop")
	TEST_ASSERT_EQUAL(last.map_path, ladder.section_at(ladder.loop_start - 1).map_path, "The loop does not repeat the map it continues from")
	TEST_ASSERT_EQUAL(length(ladder.copies_of(ladder.tile_at(ladder.sections[2], 1, 1))), 2, "An edge tile does not know its copy")

	var/turf/origin = run_loc_floor_bottom_left
	var/mob/living/carbon/human/first = allocate(/mob/living/carbon/human/consistent, origin)
	var/mob/living/carbon/human/second = allocate(/mob/living/carbon/human/consistent, origin)
	TEST_ASSERT(ladder.join(first) && ladder.join(second), "Players could not join")
	var/datum/component/vertical_climber/climber = first.GetComponent(/datum/component/vertical_climber)
	var/datum/component/vertical_climber/other = second.GetComponent(/datum/component/vertical_climber)
	var/datum/component/platformer/mode = first.GetComponent(/datum/component/platformer)
	TEST_ASSERT_NOTNULL(mode, "Joining did not start platformer mode")
	TEST_ASSERT_EQUAL(climber.level, 0, "Climbers do not start in the start section")

	// Climb over the upper edge of every section and into the loop.
	for(var/step_level in 0 to count)
		TEST_ASSERT_EQUAL(climber.level, step_level, "Wrong level")
		var/datum/vertical_section/next = ladder.section_at(step_level + 1)
		var/column = open_column(ladder, climber.section, next)
		if(!column)
			TEST_NOTICE(src, "[climber.section.map_path] and [next.map_path] have no open column across their edge")
			first.forceMove(ladder.tile_at(next, 1, 1))
			climber.keep_in_section(first)
			climber.enter_level(first, step_level + 1)
			continue
		first.forceMove(ladder.tile_at(climber.section, column, height_rows))
		var/height = climber.height()
		mode.physics_step(first, NORTH)
		TEST_ASSERT_EQUAL(climber.height(), height + 1, "Crossing an edge changed the height by the wrong amount")
		TEST_ASSERT_EQUAL(climber.row(), 1, "Crossing an edge led to the wrong row")
		TEST_ASSERT_EQUAL(first.loc, ladder.tile_at(next, column, 1), "Crossing an edge led to the wrong place")
		climber.update_echo(first)
		TEST_ASSERT_EQUAL(climber.echo?.loc, ladder.tile_at(ladder.section_at(step_level), column, height_rows + 1), "The echo is in the wrong place")
	TEST_ASSERT_EQUAL(climber.level, count + 1, "Did not climb into the loop")
	TEST_ASSERT_EQUAL(other.level, 0, "Progress is shared between players")
	if(length(ladder.biomes) >= 3)
		TEST_ASSERT(climber.monster.awake, "The monster did not wake in the third biome")
	TEST_ASSERT(climber.shutter, "The start was not closed behind the climber")

	var/climbed = climber.best_height - climber.start_height
	climber.process(0.05)
	TEST_ASSERT_EQUAL(climber.last_milestone, floor(climbed / 50) * 50, "The height notice is wrong")

	climber.monster.wake(climber.height() - 1)
	climber.monster.advance(first, 10)
	TEST_ASSERT_EQUAL(first.stat, DEAD, "The monster did not catch a player it reached")
	climber.retry()
	TEST_ASSERT_NOTEQUAL(first.stat, DEAD, "The player was not revived")
	TEST_ASSERT_EQUAL(climber.level, 0, "A new attempt did not start at the start")
	TEST_ASSERT(!climber.monster.awake, "The monster kept hunting a new attempt")
	TEST_ASSERT_NULL(climber.shutter, "A new attempt started with the start closed")
	mode = first.GetComponent(/datum/component/platformer)

	// The start cannot be entered again from above.
	var/column = open_column(ladder, ladder.sections[1], ladder.sections[2])
	if(column)
		first.forceMove(ladder.tile_at(ladder.sections[1], column, height_rows))
		mode.physics_step(first, NORTH)
		TEST_ASSERT_EQUAL(climber.level, 1, "Could not leave the start")
		var/turf/bottom = first.loc
		mode.physics_step(first, SOUTH)
		TEST_ASSERT_EQUAL(climber.level, 1, "Went back into the start")
		TEST_ASSERT_EQUAL(first.loc, bottom, "Moved through the closed start")
		TEST_ASSERT(mode.supported(first), "The closed start does not hold the climber up")

	var/obj/item/vertical/chalk/chalk = allocate(/obj/item/vertical/chalk)
	TEST_ASSERT(mode.stow(first, chalk), "Could not stow an item")
	mode.use_pouch_slot(first, 1, 2)
	TEST_ASSERT_EQUAL(first.get_item_for_held_index(2), chalk, "Could not take an item from the pouch")
	mode.stamina[1] = 5
	chalk.use_chalk(first)
	TEST_ASSERT_EQUAL(mode.stamina[1], 100, "Chalk did not restore stamina")

	qdel(climber)
	qdel(other)
	TEST_ASSERT_EQUAL(first.loc, origin, "Leaving did not return the player")
	TEST_ASSERT_NULL(first.GetComponent(/datum/component/platformer), "Leaving did not end platformer mode")
	GLOB.vertical_ladder = previous

/// A column open on both sides of the edge between two sections, so that a step can cross it.
/datum/unit_test/vertical_shaft/proc/open_column(datum/vertical_ladder/ladder, datum/vertical_section/lower, datum/vertical_section/upper)
	for(var/column in 1 to ladder.section_width)
		var/turf/lower_tile = ladder.tile_at(lower, column, ladder.section_height)
		var/turf/upper_tile = ladder.tile_at(upper, column, 1)
		if(!lower_tile.is_blocked_turf(exclude_mobs = TRUE) && !upper_tile.is_blocked_turf(exclude_mobs = TRUE))
			return column

/datum/unit_test/vertical_shaft/proc/check_copy(turf/copy, turf/original)
	if(copy.type != original.type)
		TEST_FAIL("[AREACOORD(copy)] is [copy.type] but copies [original.type]")
	for(var/obj/structure/thing in original)
		if(!(locate(thing.type) in copy))
			TEST_FAIL("[AREACOORD(copy)] lacks a copy of [thing.type]")
