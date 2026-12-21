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

/// Where climbers appear in the start section. Without one, they start near the bottom of its middle column.
/obj/effect/landmark/vertical_start
	name = "vertical shaft start"

/// A section map placed somewhere in the shaft.
/datum/vertical_section
	var/datum/vertical_biome/biome
	var/map_path
	/// Level of the first climb through this section. The start is 0.
	var/index
	var/z
	/// Coordinates of the lower left tile, not counting the copied rows.
	var/base_x
	var/base_y
	/// Sections whose edges are copied above and below this one.
	var/datum/vertical_section/above
	var/datum/vertical_section/below
	/// Sections that copy this one's lower rows above themselves, and its upper rows below themselves.
	var/list/datum/vertical_section/copied_under = list()
	var/list/datum/vertical_section/copied_over = list()

/**
 * An endless climb in a few z-levels.
 *
 * The climb starts in its own section and goes through every biome in order. Each biome fills a z-level of its own
 * and ends in a transition into the next one. The last biome loops forever.
 * A climber's level counts the sections they have passed. The edges of both neighbors are physically copied
 * around every section, so a climber who steps into a copy can be moved to the original without seeing a difference.
 *
 * Climbers see each other only on matching levels. See /datum/component/vertical_climber.
 */
/datum/vertical_ladder
	var/ready = FALSE
	var/failed = FALSE
	var/list/z_levels = list()
	/// Geometry for code compiled before this module, such as unit tests.
	var/section_height = VERTICAL_SECTION_HEIGHT
	var/section_width = VERTICAL_SECTION_WIDTH
	var/pad = VERTICAL_PAD
	var/center_column = VERTICAL_CENTER_COLUMN
	/// Most sections per biome. 0 fills each z-level. Tests keep the shaft small with this.
	var/sections_per_biome = 0
	/// Sections in climbing order, starting with the start at level 0.
	var/list/datum/vertical_section/sections = list()
	/// Levels from here on repeat forever.
	var/loop_start
	var/list/datum/vertical_biome/biomes = list()
	var/list/datum/component/vertical_climber/climbers = list()

/datum/vertical_ladder/proc/build()
	for(var/datum/vertical_biome/biome_type as anything in valid_subtypesof(/datum/vertical_biome))
		biomes += new biome_type
	sortTim(biomes, GLOBAL_PROC_REF(cmp_vertical_biome))
	var/list/slots = list()
	for(var/slot_x = 1; slot_x + VERTICAL_SLOT_WIDTH - 1 <= world.maxx; slot_x += VERTICAL_SLOT_WIDTH)
		for(var/slot_y = 1; slot_y + VERTICAL_SLOT_HEIGHT <= world.maxy; slot_y += VERTICAL_SLOT_HEIGHT)
			slots += list(list(slot_x, slot_y))
	if(!length(biomes) || length(slots) < VERTICAL_MIN_SECTIONS + 1)
		failed = TRUE
		CRASH("The vertical shaft needs room for [VERTICAL_MIN_SECTIONS + 1] sections on a z-level but the world only fits [length(slots)]")
	if(!fexists(VERTICAL_START_MAP))
		failed = TRUE
		CRASH("The vertical shaft has no start map at [VERTICAL_START_MAP]")
	plan_sections(slots.Copy())
	var/list/templates = list()
	for(var/datum/vertical_section/section as anything in sections)
		if(templates[section.map_path])
			continue
		var/datum/map_template/template = new(section.map_path, "Vertical [section.map_path]", TRUE)
		templates[section.map_path] = template
		var/list/bounds = template.cached_map?.parsed_bounds
		if(!bounds || bounds[MAP_MAXX] - bounds[MAP_MINX] + 1 != VERTICAL_SECTION_WIDTH || bounds[MAP_MAXY] - bounds[MAP_MINY] + 1 != VERTICAL_SECTION_HEIGHT)
			stack_trace("[section.map_path] should be [VERTICAL_SECTION_WIDTH] by [VERTICAL_SECTION_HEIGHT] tiles")
	var/datum/vertical_biome/current_biome
	var/list/free_slots
	for(var/datum/vertical_section/section as anything in sections)
		if(section.biome != current_biome)
			current_biome = section.biome
			var/datum/space_level/new_level = SSmapping.add_new_zlevel("Vertical Shaft: [current_biome.name]", list(ZTRAIT_GRAVITY = STANDARD_GRAVITY, ZTRAIT_NOPHASE = TRUE, ZTRAIT_NOPARALLAX = TRUE, ZTRAIT_LINKAGE = UNAFFECTED))
			z_levels += new_level.z_value
			free_slots = shuffle(slots)
		var/list/slot = free_slots[length(free_slots)]
		free_slots.len--
		section.z = z_levels[length(z_levels)]
		section.base_x = slot[1]
		section.base_y = slot[2] + VERTICAL_PAD + 1
	for(var/datum/vertical_section/section as anything in sections)
		load_section(section, templates)
		CHECK_TICK
	require_area_resort()
	ready = TRUE
	log_game("The vertical shaft was built on z-levels [z_levels.Join(", ")] with [length(sections)] sections.")

/// Lays out the start, then every biome in turn. The last one loops back on itself.
/datum/vertical_ladder/proc/plan_sections(list/slots)
	var/datum/vertical_section/start = new
	start.biome = biomes[1]
	start.map_path = VERTICAL_START_MAP
	add_section(start)
	for(var/datum/vertical_biome/biome as anything in biomes)
		var/endless = biome == biomes[length(biomes)]
		var/count = length(slots) - (biome == biomes[1] ? 1 : 0)
		if(biome.section_limit)
			count = min(count, biome.section_limit)
		if(sections_per_biome)
			count = min(count, sections_per_biome)
		count = max(count, VERTICAL_MIN_SECTIONS)
		var/first = length(sections)
		for(var/path in biome.section_sequence(count, endless))
			var/datum/vertical_section/section = new
			section.biome = biome
			section.map_path = path
			add_section(section)
		if(endless)
			// The last section repeats the first map of the biome, so it continues into the second section like the first did.
			loop_start = first + 1
	for(var/datum/vertical_section/section as anything in sections)
		section.above = section_at(section.index + 1)
		section.above.copied_under += section
		if(section.index > 0)
			section.below = sections[section.index]
			section.below.copied_over += section

/datum/vertical_ladder/proc/add_section(datum/vertical_section/section)
	sections += section
	section.index = length(sections) - 1

/datum/vertical_ladder/proc/load_section(datum/vertical_section/section, list/templates)
	load_rows(templates[section.map_path], section, 0, 1, VERTICAL_SECTION_HEIGHT)
	load_rows(templates[section.above.map_path], section, VERTICAL_SECTION_HEIGHT, 1, VERTICAL_PAD)
	if(section.below)
		load_rows(templates[section.below.map_path], section, -VERTICAL_SECTION_HEIGHT, VERTICAL_SECTION_HEIGHT - VERTICAL_PAD + 1, VERTICAL_SECTION_HEIGHT)
	// Nothing lies below the start.
	for(var/column in 1 to VERTICAL_SECTION_WIDTH)
		if(!section.below)
			for(var/row in 1 - VERTICAL_PAD to 0)
				var/turf/filler = tile_at(section, column, row)
				filler.ChangeTurf(/turf/closed/indestructible/vertical_shaft/riser, flags = CHANGETURF_NO_AREA_CHANGE)
		// Keeps the air in.
		for(var/row in list(-VERTICAL_PAD, VERTICAL_SECTION_HEIGHT + VERTICAL_PAD + 1))
			var/turf/cap = tile_at(section, column, row)
			cap.ChangeTurf(/turf/closed/indestructible/vertical_shaft/riser, flags = CHANGETURF_NO_AREA_CHANGE)

/// Loads the given rows of a map. offset moves the map's first row relative to the section's first row.
/datum/vertical_ladder/proc/load_rows(datum/map_template/template, datum/vertical_section/section, offset, first_row, last_row)
	var/datum/parsed_map/parsed = template.cached_map
	template.clear_atmos_for_load(tile_at(section, 1, offset + first_row), template.width, last_row - first_row + 1)
	parsed.load(section.base_x, section.base_y + offset, section.z, crop_map = TRUE, y_lower = first_row, y_upper = last_row)
	template.initTemplateBounds(parsed.bounds)

/// The physical section for a climber's level. The start is level 0. Levels past the end repeat the loop.
/datum/vertical_ladder/proc/section_at(level)
	var/last = length(sections) - 1
	if(level <= 0)
		return sections[1]
	if(level <= last)
		return sections[level + 1]
	var/period = last - loop_start + 1
	return sections[loop_start + (level - loop_start) % period + 1]

/datum/vertical_ladder/proc/tile_at(datum/vertical_section/section, column, row)
	return locate(section.base_x + column - 1, section.base_y + row - 1, section.z)

/// The section whose slot holds this tile, copies included.
/datum/vertical_ladder/proc/section_holding(turf/tile)
	if(!tile || !(tile.z in z_levels))
		return
	for(var/datum/vertical_section/section as anything in sections)
		if(section.z != tile.z)
			continue
		var/column = tile.x - section.base_x + 1
		var/row = tile.y - section.base_y + 1
		if(column >= 1 && column <= VERTICAL_SECTION_WIDTH && row > -VERTICAL_PAD && row <= VERTICAL_SECTION_HEIGHT + VERTICAL_PAD)
			return section

/// Every copy of a tile, including the tile itself. Anything that changes a tile must change all of them.
/datum/vertical_ladder/proc/copies_of(turf/tile)
	. = list()
	var/datum/vertical_section/holder = section_holding(tile)
	if(!holder)
		return
	var/column = tile.x - holder.base_x + 1
	var/row = tile.y - holder.base_y + 1
	var/datum/vertical_section/original = holder
	if(row > VERTICAL_SECTION_HEIGHT)
		original = holder.above
		row -= VERTICAL_SECTION_HEIGHT
	else if(row < 1)
		original = holder.below
		row += VERTICAL_SECTION_HEIGHT
	if(!original)
		return list(tile)
	. += tile_at(original, column, row)
	if(row <= VERTICAL_PAD)
		for(var/datum/vertical_section/lower as anything in original.copied_under)
			. |= tile_at(lower, column, row + VERTICAL_SECTION_HEIGHT)
	if(row > VERTICAL_SECTION_HEIGHT - VERTICAL_PAD)
		for(var/datum/vertical_section/upper as anything in original.copied_over)
			. |= tile_at(upper, column, row - VERTICAL_SECTION_HEIGHT)

/datum/vertical_ladder/proc/start_tile()
	var/datum/vertical_section/start = sections[1]
	for(var/column in 1 to VERTICAL_SECTION_WIDTH)
		for(var/row in 1 to VERTICAL_SECTION_HEIGHT)
			var/turf/tile = tile_at(start, column, row)
			if(locate(/obj/effect/landmark/vertical_start) in tile)
				return tile
	return tile_at(start, VERTICAL_CENTER_COLUMN, 2)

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
