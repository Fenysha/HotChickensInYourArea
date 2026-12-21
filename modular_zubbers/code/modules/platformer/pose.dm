/datum/component/platformer
	/// The part of the player's transform that belongs to the platformer. Undone before each change.
	var/matrix/applied_pose
	var/pose_key
	/// Swing around the hands, in degrees clockwise.
	var/swing_angle = 0
	var/swing_velocity = 0
	/// Squash and stretch. Springs back to 1.
	var/stretch_x = 1
	var/stretch_y = 1
	/// Where the body hangs relative to its tile, in pixels.
	var/lean_x = 0
	var/lean_y = 0

/datum/component/platformer/proc/kick_swing(amount)
	swing_velocity += amount

/datum/component/platformer/proc/squash(new_x, new_y)
	stretch_x = new_x
	stretch_y = new_y

/// Where a gripping hand closes, relative to the middle of the player's tile.
/datum/component/platformer/proc/hand_point(mob/living/carbon/player, hand)
	var/turf/hold_tile = get_turf(grips[hand])
	if(!hold_tile)
		return list(0, 0)
	var/side = hand == 1 ? -1 : 1
	var/point_x = (hold_tile.x - player.x) * ICON_SIZE_X
	var/point_y = (hold_tile.y - player.y) * ICON_SIZE_Y
	if(HAS_TRAIT(grips[hand], TRAIT_PLATFORMER_LADDER))
		return list(point_x + side * 7, point_y + 9)
	return list(point_x + side * 3, point_y + 3)

/// A pendulum hanging from the hands. A and D pump it. Two hands keep it steadier.
/datum/component/platformer/proc/update_pose(mob/living/carbon/player, seconds_per_tick)
	var/pivot_x = 0
	var/pivot_y = 0
	var/hands = (grips[1] ? 1 : 0) + (grips[2] ? 1 : 0)
	if(hands)
		var/input = player.client?.intended_direction
		var/limit = hands == 2 ? 9 : 26
		var/stiffness = hands == 2 ? 70 : 32
		var/drive = (input & EAST) ? -limit * 0.75 : ((input & WEST) ? limit * 0.75 : 0)
		swing_velocity += (stiffness * (drive - swing_angle) - 2.4 * swing_velocity) * seconds_per_tick
		swing_angle += swing_velocity * seconds_per_tick
		if(abs(swing_angle) > limit)
			swing_angle = clamp(swing_angle, -limit, limit)
			swing_velocity *= -0.3
		var/hang_x = 0
		var/hang_y = 0
		for(var/hand in 1 to 2)
			if(!grips[hand])
				continue
			var/list/point = hand_point(player, hand)
			pivot_x += point[1] / hands
			pivot_y += point[2] / hands
			var/turf/hold_tile = get_turf(grips[hand])
			if(HAS_TRAIT(grips[hand], TRAIT_PLATFORMER_LADDER))
				continue
			if(hold_tile == player.loc)
				hang_y -= 11 / hands
			else
				hang_x += clamp(hold_tile.x - player.x, -1, 1) * 5 / hands
				hang_y += clamp(hold_tile.y - player.y, -1, 1) * 5 / hands
		lean_x = round(hang_x)
		lean_y = round(hang_y)
	else
		// Leans into the flight and straightens up on the ground.
		var/tilt = airborne ? clamp(vel_x * 2.2, -14, 14) : 0
		swing_angle += (tilt - swing_angle) * min(1, 12 * seconds_per_tick)
		swing_velocity = 0
		lean_x = 0
		lean_y = 0
	if(!isnull(charge_start))
		var/fraction = charge_fraction()
		stretch_x = 1 + 0.12 * fraction
		stretch_y = 1 - 0.2 * fraction
	else
		var/spring = min(1, 10 * seconds_per_tick)
		stretch_x += (1 - stretch_x) * spring
		stretch_y += (1 - stretch_y) * spring
	apply_pose(player, pivot_x, pivot_y, world.tick_lag)

/// Squash and stretch keep the feet in place. The swing turns around the hands.
/datum/component/platformer/proc/apply_pose(mob/living/carbon/player, pivot_x, pivot_y, time)
	var/angle = round(swing_angle, 0.5)
	var/scale_x = round(stretch_x, 0.02)
	var/scale_y = round(stretch_y, 0.02)
	pivot_x = round(pivot_x)
	pivot_y = round(pivot_y)
	var/key = "[angle]|[scale_x]|[scale_y]|[lean_x]|[lean_y]|[pivot_x]|[pivot_y]"
	if(key == pose_key)
		return
	pose_key = key
	var/matrix/delta = matrix()
	delta.Scale(scale_x, scale_y)
	delta.Translate(0, (scale_y - 1) * ICON_SIZE_Y / 2)
	delta.Translate(lean_x, lean_y)
	if(angle)
		delta.Translate(-pivot_x, -pivot_y)
		delta.Turn(angle)
		delta.Translate(pivot_x, pivot_y)
	var/matrix/result = matrix(player.transform)
	if(applied_pose)
		var/matrix/undo = matrix(applied_pose)
		undo.Invert()
		result.Multiply(undo)
	result.Multiply(delta)
	applied_pose = delta
	animate(player, transform = result, time = time, flags = ANIMATION_PARALLEL)

/datum/component/platformer/proc/reset_pose(mob/living/carbon/player)
	swing_angle = 0
	swing_velocity = 0
	stretch_x = 1
	stretch_y = 1
	lean_x = 0
	lean_y = 0
	pose_key = null
	if(!applied_pose)
		return
	var/matrix/result = matrix(player.transform)
	var/matrix/undo = matrix(applied_pose)
	undo.Invert()
	result.Multiply(undo)
	applied_pose = null
	animate(player, transform = result, time = 0.2 SECONDS, flags = ANIMATION_PARALLEL)
