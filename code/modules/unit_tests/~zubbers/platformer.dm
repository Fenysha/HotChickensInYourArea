/datum/unit_test/platformer/Run()
	var/turf/base = run_loc_floor_bottom_left
	var/mob/living/carbon/human/player = allocate(/mob/living/carbon/human/consistent, base)
	base.AddElement(/datum/element/platformer_floor)
	player.set_platformer_mode(TRUE)
	var/datum/component/platformer/mode = player.GetComponent(/datum/component/platformer)
	TEST_ASSERT_NOTNULL(mode, "Platformer did not start")
	mode.process(0.2)
	TEST_ASSERT_EQUAL(player.loc, base, "Fell through a marked floor")
	for(var/height in 1 to 3)
		mode.on_key_down(player, "Space")
		mode.charge_start -= (height == 3 ? 20 : (height - 1) * 3)
		mode.on_release(player, null)
		for(var/tick in 1 to height)
			mode.process(0.4)
		TEST_ASSERT_EQUAL(player.y, base.y + height, "Wrong jump height")
		TEST_ASSERT_EQUAL(mode.ascent, 0, "Jump exceeded charged height")
		for(var/tick in 1 to height)
			mode.process(0.4)
		TEST_ASSERT_EQUAL(player.loc, base, "Jump did not return to floor")
		mode.process(0.4)
	TEST_ASSERT_EQUAL(player.get_brute_loss(), 0, "A normal jump caused fall damage")
	base.RemoveElement(/datum/element/platformer_floor)

	var/turf/above = get_step(base, NORTH)
	above.AddElement(/datum/element/platformer_ladder)
	player.forceMove(above)
	mode.process(0.2)
	TEST_ASSERT_EQUAL(player.loc, above, "Fell off a ladder")
	above.RemoveElement(/datum/element/platformer_ladder)

	var/obj/structure/hold = allocate(/obj/structure, above)
	hold.AddElement(/datum/element/platformer_grip)
	mode.fall_time = 1
	mode.on_click(player, hold, list(LEFT_CLICK = TRUE))
	mode.process(0.2)
	TEST_ASSERT_EQUAL(player.loc, above, "Failed to catch a handhold")
	TEST_ASSERT_EQUAL(mode.fall_time, 0, "Grabbing did not reset fall time")
	TEST_ASSERT(mode.stamina[1] < 100 && mode.stamina[2] == 100, "Hands shared stamina")
	mode.stamina[1] = 1
	mode.process(0.2)
	TEST_ASSERT_EQUAL(player.loc, base, "Exhaustion did not release the grip")
	player.forceMove(above)
	mode.fall_time = 1
	mode.process(0.2)
	TEST_ASSERT(player.get_brute_loss() > 0, "Long fall caused no airborne damage")
	player.set_platformer_mode(FALSE)
	TEST_ASSERT_NULL(player.GetComponent(/datum/component/platformer), "Mode did not turn off")


/// Builds the shaft and checks everything the seamless transitions rely on.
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

	var/datum/vertical_ladder/ladder = get_vertical_ladder()
	TEST_ASSERT_NOTNULL(ladder, "The shaft was not built")
	var/height_rows = ladder.section_height
	var/center = ladder.center_column

	// Each copied row must match its original tile by tile.
	var/count = length(ladder.sections)
	for(var/datum/vertical_section/section as anything in ladder.sections)
		var/datum/vertical_section/above = ladder.section_at(section.index)
		var/datum/vertical_section/below = ladder.section_at(section.index - 2)
		for(var/column in 1 to ladder.section_width)
			for(var/row in 1 to ladder.pad)
				check_copy(ladder.tile_at(section, column, height_rows + row), ladder.tile_at(above, column, row))
				check_copy(ladder.tile_at(section, column, row - ladder.pad), ladder.tile_at(below, column, height_rows - ladder.pad + row))
	TEST_ASSERT_EQUAL(ladder.section_at(count), ladder.sections[1], "The ring does not close upwards")
	TEST_ASSERT_EQUAL(ladder.section_at(-1), ladder.sections[count], "The ring does not close downwards")
	TEST_ASSERT_EQUAL(length(ladder.copies_of(ladder.tile_at(ladder.sections[1], center, 1))), 2, "An edge tile does not know its copy")
	TEST_ASSERT_EQUAL(length(ladder.copies_of(ladder.tile_at(ladder.sections[1], center, 0))), 2, "A copied tile does not know its original")

	var/turf/origin = run_loc_floor_bottom_left
	var/mob/living/carbon/human/first = allocate(/mob/living/carbon/human/consistent, origin)
	var/mob/living/carbon/human/second = allocate(/mob/living/carbon/human/consistent, origin)
	TEST_ASSERT(ladder.join(first) && ladder.join(second), "Players could not join")
	var/datum/component/vertical_climber/climber = first.GetComponent(/datum/component/vertical_climber)
	var/datum/component/vertical_climber/other = second.GetComponent(/datum/component/vertical_climber)
	var/datum/component/platformer/mode = first.GetComponent(/datum/component/platformer)
	TEST_ASSERT_NOTNULL(mode, "Joining did not start platformer mode")

	// Climb over the upper edge of every section, hanging from the ladder by one hand.
	for(var/step_level in 0 to count)
		TEST_ASSERT_EQUAL(climber.level, step_level, "Wrong level")
		first.forceMove(ladder.tile_at(climber.section, center, height_rows))
		var/height = climber.height()
		mode.grab_hold(first, first.loc, 1)
		TEST_ASSERT_NOTNULL(mode.grips[1], "Could not hold the ladder")
		mode.physics_step(first, NORTH)
		TEST_ASSERT_EQUAL(climber.height(), height + 1, "Crossing an edge changed the height by the wrong amount")
		TEST_ASSERT_EQUAL(climber.row(), 1, "Crossing an edge led to the wrong row")
		TEST_ASSERT_EQUAL(first.loc, ladder.tile_at(ladder.section_at(step_level + 1), center, 1), "Crossing an edge led to the wrong place")
		TEST_ASSERT(mode.can_grip(first, mode.grips[1], 1), "Crossing an edge broke the grip")
		climber.update_echo(first)
		TEST_ASSERT_EQUAL(climber.echo?.loc, ladder.tile_at(ladder.section_at(step_level), center, height_rows + 1), "The echo is in the wrong place")
		mode.release_grips(first)

	// The first player is now more than a lap ahead, in sections the second can also reach.
	TEST_ASSERT_EQUAL(climber.level, count + 1, "Did not complete a lap")
	TEST_ASSERT_EQUAL(climber.section, ladder.sections[2], "A lap did not return to the same sections")
	TEST_ASSERT_EQUAL(other.level, 0, "Progress is shared between players")

	first.forceMove(ladder.tile_at(climber.section, center, 1))
	mode.physics_step(first, SOUTH)
	TEST_ASSERT_EQUAL(climber.level, count, "Could not go back down")
	TEST_ASSERT_EQUAL(climber.row(), height_rows, "Going down led to the wrong row")

	climber.sweeper.wake(climber.height() - 1)
	climber.sweeper.advance(first, 10)
	TEST_ASSERT_EQUAL(first.stat, DEAD, "The sweeper did not catch a player it passed")
	climber.retry()
	TEST_ASSERT_NOTEQUAL(first.stat, DEAD, "The player was not revived")
	TEST_ASSERT_EQUAL(climber.level, 0, "A new attempt did not start at the bottom")

	mode = first.GetComponent(/datum/component/platformer)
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

/datum/unit_test/vertical_shaft/proc/check_copy(turf/copy, turf/original)
	if(copy.type != original.type)
		TEST_FAIL("[AREACOORD(copy)] is [copy.type] but copies [original.type]")
	for(var/obj/structure/thing in original)
		if(!(locate(thing.type) in copy))
			TEST_FAIL("[AREACOORD(copy)] lacks a copy of [thing.type]")
