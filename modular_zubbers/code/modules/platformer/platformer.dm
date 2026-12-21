/mob/living/carbon/proc/set_platformer_mode(enabled)
	var/datum/component/platformer/current = GetComponent(/datum/component/platformer)
	if(!enabled)
		qdel(current)
	else if(!current && stat != DEAD)
		AddComponent(/datum/component/platformer)

/// Called first by keyDown and keyUp. Returns TRUE when the key belongs to the platformer.
/client/proc/platformer_jump_input(key, pressed, mousepos_x, mousepos_y, sizex, sizey)
	if(key != "Space" && key != " " && key != "Tab")
		return FALSE
	if(!HAS_TRAIT(mob, TRAIT_PLATFORMER_ACTIVE))
		return FALSE
	var/datum/component/platformer/mode = mob.GetComponent(/datum/component/platformer)
	if(!mode)
		return FALSE
	if(key == "Tab")
		if(pressed)
			mode.toggle_pouch(mob)
		return TRUE
	mode.note_mouse_position(src, mousepos_x, mousepos_y, sizex, sizey)
	if(pressed)
		mode.on_key_down(mob, "Space")
	else
		mode.on_release(mob)
	return TRUE

/// Runs every server tick, because jumps and falls are simulated rather than played back.
PROCESSING_SUBSYSTEM_DEF(platformer)
	name = "Platformer"
	ss_flags = SS_NO_INIT | SS_KEEP_TIMING
	priority = FIRE_PRIORITY_DEFAULT + 10
	wait = 0.5

/datum/movespeed_modifier/platformer_weight
	multiplicative_slowdown = 0.25

/datum/component/platformer
	dupe_mode = COMPONENT_DUPE_UNIQUE
	/// Indices match the first left and right hand inventory slots.
	var/list/grips = list(null, null)
	var/list/stamina = list(100, 100)
	var/list/grip_items = list(null, null)
	/// The hand that closed last. The body follows it.
	var/lead_hand
	/// Ready markers keyed by their world atom.
	var/list/ready_markers = list()
	var/list/pending_grabs = list(null, null)
	var/list/grab_deadlines = list(0, 0)
	var/turf/drop_platform
	var/pull_requested = FALSE
	var/datum/weakref/hover_ref
	/// Only a real loss of support grants this window. A jump consumes it.
	var/coyote_until = 0
	var/charge_start
	var/next_climb = 0
	var/next_trail = 0
	var/next_visuals = 0
	var/recovery_time = 0
	/// Set while gravity moves the player. Velocities are in tiles per second.
	var/airborne = FALSE
	var/vel_x = 0
	var/vel_y = 0
	/// Progress towards the next tile on each axis, in tiles.
	var/sub_x = 0
	var/sub_y = 0
	/// Highest row of the current flight. Fall damage counts from here.
	var/fall_peak_y = 0
	/// Seconds spent falling without anything to land on.
	var/fall_time = 0
	var/jumping = FALSE
	var/turf/launch_tile
	var/grab_locked_until = 0
	var/whistled = FALSE
	/// Tiles covered by the latest physics step, before any relocation.
	var/last_step_x = 0
	var/last_step_y = 0
	/// Multiplies the stamina cost of hanging. Items can lower it for a while.
	var/stamina_drain = 1
	var/drain_reset_at = 0

/datum/component/platformer/Initialize()
	if(!iscarbon(parent))
		return COMPONENT_INCOMPATIBLE

/datum/component/platformer/RegisterWithParent()
	ADD_TRAIT(parent, TRAIT_PLATFORMER_ACTIVE, PLATFORMER_TRAIT_SOURCE)
	ADD_TRAIT(parent, TRAIT_NO_FLOATING_ANIM, PLATFORMER_TRAIT_SOURCE)
	ADD_TRAIT(parent, TRAIT_MOVE_FLYING, PLATFORMER_TRAIT_SOURCE)
	var/mob/living/carbon/player = parent
	player.add_traits(list(TRAIT_NOSOFTCRIT, TRAIT_NOHARDCRIT, TRAIT_NOCRITOVERLAY, TRAIT_NOCRITDAMAGE), PLATFORMER_TRAIT_SOURCE)
	player.add_movespeed_modifier(/datum/movespeed_modifier/platformer_weight)
	RegisterSignal(parent, COMSIG_MOB_CLIENT_PRE_MOVE, PROC_REF(on_move))
	RegisterSignal(parent, COMSIG_MOB_CLIENT_MOVED, PROC_REF(after_move))
	RegisterSignal(parent, COMSIG_ATOM_MOUSE_ENTERED, PROC_REF(on_hover))
	RegisterSignal(parent, COMSIG_MOB_CLICKON, PROC_REF(on_click))
	RegisterSignal(parent, COMSIG_MOB_LOGOUT, PROC_REF(on_logout))
	RegisterSignal(parent, COMSIG_LIVING_DEATH, PROC_REF(on_death))
	RegisterSignal(parent, COMSIG_MOB_LOGIN, PROC_REF(on_login))
	RegisterSignal(parent, COMSIG_MOB_HUD_REFRESHED, PROC_REF(on_hud_refreshed))
	RegisterSignals(parent, blocked_keybinds, PROC_REF(block_keybind))
	start_presentation(player)
	START_PROCESSING(SSplatformer, src)

/datum/component/platformer/UnregisterFromParent()
	STOP_PROCESSING(SSplatformer, src)
	UnregisterSignal(parent, list(
		COMSIG_MOB_CLIENT_PRE_MOVE,
		COMSIG_MOB_CLIENT_MOVED,
		COMSIG_ATOM_MOUSE_ENTERED,
		COMSIG_MOB_CLICKON,
		COMSIG_MOB_LOGOUT,
		COMSIG_LIVING_DEATH,
		COMSIG_MOB_LOGIN,
		COMSIG_MOB_HUD_REFRESHED,
	) + blocked_keybinds)
	on_logout(parent)
	stop_presentation(parent)
	empty_pouch(parent)
	reset_pose(parent)
	var/mob/living/carbon/player = parent
	player.remove_movespeed_modifier(/datum/movespeed_modifier/platformer_weight)
	player.remove_traits(list(TRAIT_NOSOFTCRIT, TRAIT_NOHARDCRIT, TRAIT_NOCRITOVERLAY, TRAIT_NOCRITDAMAGE), PLATFORMER_TRAIT_SOURCE)
	REMOVE_TRAIT(parent, TRAIT_PLATFORMER_ACTIVE, PLATFORMER_TRAIT_SOURCE)
	REMOVE_TRAIT(parent, TRAIT_MOVE_FLYING, PLATFORMER_TRAIT_SOURCE)
	REMOVE_TRAIT(parent, TRAIT_NO_FLOATING_ANIM, PLATFORMER_TRAIT_SOURCE)

/datum/component/platformer/proc/on_death()
	SIGNAL_HANDLER
	qdel(src)

/datum/component/platformer/proc/on_logout(mob/living/carbon/player)
	SIGNAL_HANDLER
	hover_ref = null
	set_hand_cursor(player, FALSE)
	clear_markers(player.client)
	clear_jump_preview(player.client)
	coyote_until = 0
	charge_start = null
	reset_grab_buffer()
	drop_platform = null
	release_grips(player)
	unbind_client(player)

/datum/component/platformer/proc/on_login(mob/living/carbon/player)
	SIGNAL_HANDLER
	bind_client(player)

/datum/component/platformer/process(seconds_per_tick)
	var/mob/living/carbon/player = parent
	if(!isturf(player.loc) || player.buckled || player.throwing)
		halt(player)
		update_camera(player)
		return

	if(drain_reset_at && world.time >= drain_reset_at)
		stamina_drain = 1
		drain_reset_at = 0
	update_hands(player, seconds_per_tick)
	seek_holds(player)
	try_buffered_grabs(player)
	if(QDELETED(src))
		return
	if(grips[1] || grips[2])
		follow_hands(player)
	else
		simulate(player, seconds_per_tick)
	if(QDELETED(src))
		return
	pull_requested = FALSE
	if(player.loc != drop_platform)
		drop_platform = null
	update_pose(player, seconds_per_tick)
	update_jump_preview(player)
	update_hand_overlays(player)
	recover_health(player, seconds_per_tick)
	if(world.time >= next_visuals)
		next_visuals = world.time + PLATFORMER_STEP_DELAY
		refresh_cursor(player)
		update_markers(player)
	update_camera(player)

/// Something outside the platformer holds the player, such as a locker or a buckle.
/datum/component/platformer/proc/halt(mob/living/carbon/player)
	set_hand_cursor(player, FALSE)
	clear_markers(player.client)
	reset_grab_buffer()
	drop_platform = null
	coyote_until = 0
	release_grips(player)
	stop_flight()
	charge_start = null
	clear_jump_preview(player.client)
	recovery_time = 0

/datum/component/platformer/proc/recover_health(mob/living/carbon/player, seconds_per_tick)
	var/on_ground = supported(player) && (HAS_TRAIT(player.loc, TRAIT_PLATFORMER_FLOOR) || HAS_TRAIT(player.loc, TRAIT_PLATFORMER_PLATFORM))
	if(airborne || player.stat == DEAD || (!on_ground && !grips[1] && !grips[2]))
		recovery_time = 0
		return
	recovery_time += seconds_per_tick
	if(recovery_time < 0.5)
		return
	var/heal = recovery_time * 2
	recovery_time = 0
	player.heal_overall_damage(heal, heal, updating_health = FALSE)
	player.adjust_oxy_loss(-heal, updating_health = FALSE)
	player.adjust_tox_loss(-heal, updating_health = FALSE)
	player.updatehealth()
