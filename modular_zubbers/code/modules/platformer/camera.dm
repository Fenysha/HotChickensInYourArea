/datum/component/platformer
	/// How far the camera currently trails behind the player, in pixels.
	var/camera_x = 0
	var/camera_y = 0
	/// Constant trembling in pixels. Set by hazards near the player.
	var/camera_tremor = 0
	/// Last values sent to the client.
	var/camera_sent_x = 0
	var/camera_sent_y = 0
	/// A relocation is replaying the player's glide until this time.
	var/camera_locked_until = 0

/// The camera leans away from the direction of travel and then catches up.
/datum/component/platformer/proc/push_camera(step_x, step_y)
	camera_x = clamp(camera_x - step_x * PLATFORMER_CAMERA_PULL, -PLATFORMER_CAMERA_MAX, PLATFORMER_CAMERA_MAX)
	camera_y = clamp(camera_y - step_y * PLATFORMER_CAMERA_PULL, -PLATFORMER_CAMERA_MAX, PLATFORMER_CAMERA_MAX)

/datum/component/platformer/proc/update_camera(mob/living/carbon/player)
	if(world.time < camera_locked_until)
		return
	camera_x *= PLATFORMER_CAMERA_DECAY
	camera_y *= PLATFORMER_CAMERA_DECAY
	var/client/user = player.client
	if(!user)
		return
	var/target_x = round(camera_x + (camera_tremor ? rand(-camera_tremor, camera_tremor) : 0), 1)
	var/target_y = round(camera_y + (camera_tremor ? rand(-camera_tremor, camera_tremor) : 0), 1)
	if(target_x == camera_sent_x && target_y == camera_sent_y)
		return
	camera_sent_x = target_x
	camera_sent_y = target_y
	animate(user, pixel_w = target_x, pixel_z = target_y, time = PLATFORMER_STEP_DELAY * 2)

/// Hides the jump of the eye during a relocation by replaying the last step as a camera pan.
/datum/component/platformer/proc/snap_camera(mob/living/carbon/player, step_x, step_y, delay)
	var/client/user = player.client
	if(!user)
		return
	camera_locked_until = world.time + delay
	user.pixel_w = camera_sent_x - step_x * ICON_SIZE_X
	user.pixel_z = camera_sent_y - step_y * ICON_SIZE_Y
	animate(user, pixel_w = camera_sent_x, pixel_z = camera_sent_y, time = delay)

/datum/component/platformer/proc/reset_camera(mob/living/carbon/player)
	camera_x = 0
	camera_y = 0
	camera_sent_x = 0
	camera_sent_y = 0
	camera_tremor = 0
	if(player.client)
		animate(player.client, pixel_w = 0, pixel_z = 0, time = 0.3 SECONDS)
