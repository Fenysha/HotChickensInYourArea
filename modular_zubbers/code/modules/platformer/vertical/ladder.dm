/// The one shaft shared by every climber. Built on first use.
GLOBAL_DATUM(vertical_ladder, /datum/vertical_ladder)

/// Returns the shaft, building it first if needed. Sleeps.
/proc/get_vertical_ladder()
	if(!GLOB.vertical_ladder)
		GLOB.vertical_ladder = new
		GLOB.vertical_ladder.build()
	var/datum/vertical_ladder/ladder = GLOB.vertical_ladder
	UNTIL(ladder.ready || ladder.failed)
	if(ladder.ready)
		return ladder
	// Lets the next call try again.
	if(GLOB.vertical_ladder == ladder)
		GLOB.vertical_ladder = null

/proc/cmp_vertical_biome(datum/vertical_biome/a, datum/vertical_biome/b)
	return a.stage - b.stage

/// A section map placed somewhere on the z-level.
/datum/vertical_section
	var/datum/vertical_biome/biome
	var/map_path
	/// Place in the climbing order, starting at 1.
	var/index
	/// Coordinates of the lower left tile, not counting the copied rows.
	var/base_x
	var/base_y

/**
 * An endless climb inside one z-level.
 *
 * The sections form a ring. A climber's level counts the sections they have passed and can be any integer,
 * while the level modulo the ring length picks the physical section. Sections are scattered over the z-level.
 * The edges of both neighbors are physically copied around every section, so a climber who steps into a copy
 * can be moved to the original without seeing a difference.
 *
 * Climbers see each other only on matching levels. See /datum/component/vertical_climber.
 */
/datum/vertical_ladder
	var/ready = FALSE
	var/failed = FALSE
	var/z
	/// Geometry for code compiled before this module, such as unit tests.
	var/section_height = VERTICAL_SECTION_HEIGHT
	var/section_width = VERTICAL_SECTION_WIDTH
	var/pad = VERTICAL_PAD
	var/center_column = VERTICAL_CENTER_COLUMN
	var/list/datum/vertical_section/sections = list()
	var/list/datum/component/vertical_climber/climbers = list()

/datum/vertical_ladder/proc/build()
	var/list/datum/vertical_biome/biomes = list()
	for(var/datum/vertical_biome/biome_type as anything in valid_subtypesof(/datum/vertical_biome))
		biomes += new biome_type
	sortTim(biomes, GLOBAL_PROC_REF(cmp_vertical_biome))
	var/list/slots = list()
	for(var/slot_x = VERTICAL_EDGE_MARGIN; slot_x + VERTICAL_SLOT_WIDTH <= world.maxx - VERTICAL_EDGE_MARGIN; slot_x += VERTICAL_SLOT_WIDTH)
		for(var/slot_y = VERTICAL_EDGE_MARGIN; slot_y + VERTICAL_SLOT_HEIGHT <= world.maxy - VERTICAL_EDGE_MARGIN; slot_y += VERTICAL_SLOT_HEIGHT)
			slots += list(list(slot_x, slot_y))
	if(length(slots) < VERTICAL_MIN_SECTIONS)
		failed = TRUE
		CRASH("The vertical shaft needs room for [VERTICAL_MIN_SECTIONS] sections but the world only fits [length(slots)]")
	place_biomes(biomes, length(slots))
	shuffle_inplace(slots)

	var/datum/space_level/new_level = SSmapping.add_new_zlevel("Vertical Shaft", list(ZTRAIT_GRAVITY = STANDARD_GRAVITY, ZTRAIT_NOPHASE = TRUE, ZTRAIT_NOPARALLAX = TRUE, ZTRAIT_LINKAGE = UNAFFECTED))
	z = new_level.z_value

	var/list/templates = list()
	for(var/datum/vertical_section/section as anything in sections)
		var/list/slot = slots[section.index]
		section.base_x = slot[1]
		section.base_y = slot[2] + VERTICAL_PAD + 1
		templates[section.map_path] = new /datum/map_template(section.map_path, "Vertical [section.map_path]", TRUE)

	for(var/datum/vertical_section/section as anything in sections)
		var/datum/vertical_section/above = section_at(section.index)
		var/datum/vertical_section/below = section_at(section.index - 2)
		load_rows(templates[section.map_path], section.base_x, section.base_y, 1, VERTICAL_SECTION_HEIGHT)
		load_rows(templates[above.map_path], section.base_x, section.base_y + VERTICAL_SECTION_HEIGHT, 1, VERTICAL_PAD)
		load_rows(templates[below.map_path], section.base_x, section.base_y - VERTICAL_SECTION_HEIGHT, VERTICAL_SECTION_HEIGHT - VERTICAL_PAD + 1, VERTICAL_SECTION_HEIGHT)
		// Keeps the air in.
		for(var/column in 0 to VERTICAL_SECTION_WIDTH - 1)
			for(var/cap_y in list(section.base_y - VERTICAL_PAD - 1, section.base_y + VERTICAL_SECTION_HEIGHT + VERTICAL_PAD))
				var/turf/cap = locate(section.base_x + column, cap_y, z)
				cap.ChangeTurf(/turf/closed/indestructible/vertical_shaft/riser)
		CHECK_TICK
	require_area_resort()
	ready = TRUE
	log_game("The vertical shaft was built on z-level [z] with [length(sections)] sections.")

/**
 * Fills the ring with as many sections as the world has room for. The climb is endless with any number of them.
 * Biomes take turns, so that a small world keeps all of them with fewer sections each.
 */
/datum/vertical_ladder/proc/place_biomes(list/datum/vertical_biome/biomes, room)
	var/list/orders = list()
	var/list/shares = list()
	for(var/datum/vertical_biome/biome as anything in biomes)
		orders[biome] = biome.section_order()
		shares[biome] = 0
	var/placed_any = TRUE
	while(room && placed_any)
		placed_any = FALSE
		for(var/datum/vertical_biome/biome as anything in biomes)
			if(!room || shares[biome] >= length(orders[biome]))
				continue
			shares[biome]++
			room--
			placed_any = TRUE
	for(var/datum/vertical_biome/biome as anything in biomes)
		for(var/place in 1 to shares[biome])
			var/datum/vertical_section/section = new
			section.biome = biome
			section.map_path = biome.map_path(orders[biome][place])
			sections += section
			section.index = length(sections)

/// Loads the given rows of a section map. x and y are where the map's first row would start.
/datum/vertical_ladder/proc/load_rows(datum/map_template/template, x, y, first_row, last_row)
	var/datum/parsed_map/parsed = template.cached_map
	parsed.load(x, y, z, crop_map = TRUE, y_lower = first_row, y_upper = last_row)
	template.initTemplateBounds(parsed.bounds)

/// The physical section for a climber's level. Level 0 is the first section, and negative levels are valid.
/datum/vertical_ladder/proc/section_at(level)
	var/count = length(sections)
	return sections[level - floor(level / count) * count + 1]

/datum/vertical_ladder/proc/tile_at(datum/vertical_section/section, column, row)
	return locate(section.base_x + column - 1, section.base_y + row - 1, z)

/// Every copy of a tile, including the tile itself. Anything that changes a tile must change all of them.
/datum/vertical_ladder/proc/copies_of(turf/tile)
	. = list()
	if(!tile || tile.z != z)
		return
	for(var/datum/vertical_section/section as anything in sections)
		var/column = tile.x - section.base_x + 1
		var/row = tile.y - section.base_y + 1
		if(column < 1 || column > VERTICAL_SECTION_WIDTH || row <= -VERTICAL_PAD || row > VERTICAL_SECTION_HEIGHT + VERTICAL_PAD)
			continue
		var/datum/vertical_section/original = section
		if(row > VERTICAL_SECTION_HEIGHT)
			original = section_at(section.index)
			row -= VERTICAL_SECTION_HEIGHT
		else if(row < 1)
			original = section_at(section.index - 2)
			row += VERTICAL_SECTION_HEIGHT
		. += tile_at(original, column, row)
		if(row <= VERTICAL_PAD)
			. += tile_at(section_at(original.index - 2), column, row + VERTICAL_SECTION_HEIGHT)
		if(row > VERTICAL_SECTION_HEIGHT - VERTICAL_PAD)
			. += tile_at(section_at(original.index), column, row - VERTICAL_SECTION_HEIGHT)
		return

/datum/vertical_ladder/proc/start_tile()
	return tile_at(sections[1], 7, 2)

/datum/vertical_ladder/proc/join(mob/living/carbon/player)
	if(!ready || !istype(player) || player.stat == DEAD || player.GetComponent(/datum/component/vertical_climber))
		return FALSE
	player.AddComponent(/datum/component/vertical_climber, src)
	return TRUE

/// Hides players who share a physical section on different levels.
/datum/vertical_ladder/proc/refresh_visibility()
	for(var/datum/component/vertical_climber/viewer as anything in climbers)
		for(var/datum/component/vertical_climber/other as anything in climbers)
			if(viewer != other)
				viewer.set_hidden(other, viewer.section == other.section && viewer.level != other.level)
	for(var/datum/component/vertical_climber/climber as anything in climbers)
		climber.refresh_echo_viewers()
