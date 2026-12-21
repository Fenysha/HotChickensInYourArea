#define TRAIT_PLATFORMER_FLOOR "platformer_floor"
#define TRAIT_PLATFORMER_GRIP "platformer_grip"
#define TRAIT_PLATFORMER_LADDER "platformer_ladder"
#define TRAIT_PLATFORMER_PLATFORM "platformer_platform"
#define PLATFORMER_TRAIT_SOURCE "platformer"
#define PLATFORMER_HAND_CURSOR 'modular_zubbers/icons/platformer/hand_cursor.png'
#define PLATFORMER_COYOTE_TIME (0.15 SECONDS)
#define PLATFORMER_MIN_GRIP 15
/// Pace of ordinary steps such as walking off a platform. Physics runs every server tick.
#define PLATFORMER_STEP_DELAY (0.1 SECONDS)
#define PLATFORMER_GRAB_BUFFER (0.25 SECONDS)
/// The body follows the hands at most one tile per this delay.
#define PLATFORMER_CLIMB_DELAY (0.15 SECONDS)
#define PLATFORMER_JUMP_GRAB_DELAY (0.15 SECONDS)
#define PLATFORMER_MAX_CHARGE (0.45 SECONDS)

// Physics, in tiles and seconds.
#define PLATFORMER_GRAVITY_RISE 30
#define PLATFORMER_GRAVITY_FALL 48
/// Gravity is softer near the top of a jump.
#define PLATFORMER_APEX_SPEED 2.5
#define PLATFORMER_APEX_GRAVITY 0.6
#define PLATFORMER_TERMINAL_SPEED 19
/// Launch speed of a tap and of a full charge.
#define PLATFORMER_JUMP_MIN_SPEED 9
#define PLATFORMER_JUMP_MAX_SPEED 14.5
/// Jumps may aim this far below the horizon, as the sine of the angle.
#define PLATFORMER_JUMP_MIN_RISE -0.35
#define PLATFORMER_AIR_SPEED 3.5
#define PLATFORMER_AIR_ACCELERATION 14
/// Falls longer than this hurt on landing, and falls past the lethal distance kill.
#define PLATFORMER_SAFE_FALL 5
#define PLATFORMER_LETHAL_FALL 22
/// Longest stretch of simulated time per physics step, so that lag does not tunnel through floors.
#define PLATFORMER_MAX_SUBSTEP 0.05

/// A press at least this long lets go of the hold when the button is released.
#define PLATFORMER_HOLD_PRESS (0.3 SECONDS)
/// Marks world objects that receive ordinary clicks from a free hand.
#define TRAIT_PLATFORMER_INTERACT "platformer_interact"
/// Sent to the player after each completed step: (step_x, step_y, delay)
#define COMSIG_PLATFORMER_STEPPED "platformer_stepped"
/// Sent to the player to ask whether something invisible holds them up: (turf/location)
#define COMSIG_PLATFORMER_CHECK_FLOOR "platformer_check_floor"
	#define PLATFORMER_FLOOR_FOUND (1<<0)
/// Sent to a handhold when a player closes a hand on it: (mob/living/carbon/player)
#define COMSIG_PLATFORMER_HOLD_GRABBED "platformer_hold_grabbed"

/// Pixels the camera falls behind for each tile travelled.
#define PLATFORMER_CAMERA_PULL 13
#define PLATFORMER_CAMERA_MAX 40
/// Fraction of the camera lag that survives each process tick.
#define PLATFORMER_CAMERA_DECAY 0.88

#define PLATFORMER_POUCH_SLOTS 8
#define PLATFORMER_SCREEN_ICON 'modular_zubbers/icons/platformer/screen.dmi'
#define PLATFORMER_EFFECTS_ICON 'modular_zubbers/icons/platformer/effects.dmi'
#define PLATFORMER_SHAFT_ICON 'modular_zubbers/icons/platformer/shaft.dmi'

// To prevent invalid varible error
var/static/fuck_you_Lumox_1 = VV_NULL
