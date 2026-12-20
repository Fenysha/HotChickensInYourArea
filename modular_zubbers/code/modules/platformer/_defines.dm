#define TRAIT_PLATFORMER_FLOOR "platformer_floor"
#define TRAIT_PLATFORMER_GRIP "platformer_grip"
#define TRAIT_PLATFORMER_LADDER "platformer_ladder"
#define TRAIT_PLATFORMER_PLATFORM "platformer_platform"
#define PLATFORMER_TRAIT_SOURCE "platformer"
#define PLATFORMER_HAND_CURSOR 'icons/ui/inventory/hand_r.png'
#define PLATFORMER_COYOTE_TIME (0.3 SECONDS)
#define PLATFORMER_MIN_GRIP 15
#define PLATFORMER_STEP_DELAY (0.1 SECONDS)
#define PLATFORMER_GRAB_BUFFER (0.25 SECONDS)
#define PLATFORMER_CLIMB_DELAY (0.2 SECONDS)
#define PLATFORMER_JUMP_DELAY (0.2 SECONDS)
#define PLATFORMER_JUMP_DESCENT_DELAY (0.15 SECONDS)
#define PLATFORMER_JUMP_GRAB_DELAY (0.25 SECONDS)
#define PLATFORMER_MAX_CHARGE (0.4 SECONDS)
#define PLATFORMER_MID_CHARGE (0.2 SECONDS)
/// A press at least this long lets go of the hold when the button is released.
#define PLATFORMER_HOLD_PRESS (0.3 SECONDS)
/// Marks world objects that receive ordinary clicks from a free hand.
#define TRAIT_PLATFORMER_INTERACT "platformer_interact"
/// Sent to the player after each completed step: (step_x, step_y, delay)
#define COMSIG_PLATFORMER_STEPPED "platformer_stepped"
/// Sent to a handhold when a player closes a hand on it: (mob/living/carbon/player)
#define COMSIG_PLATFORMER_HOLD_GRABBED "platformer_hold_grabbed"

/// Pixels the camera falls behind for each tile travelled.
#define PLATFORMER_CAMERA_PULL 13
#define PLATFORMER_CAMERA_MAX 40
/// Fraction of the camera lag that survives each process tick.
#define PLATFORMER_CAMERA_DECAY 0.8

#define PLATFORMER_POUCH_SLOTS 8
#define PLATFORMER_SCREEN_ICON 'modular_zubbers/icons/platformer/screen.dmi'
#define PLATFORMER_SHAFT_ICON 'modular_zubbers/icons/platformer/shaft.dmi'
