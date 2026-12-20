/// Rows that belong to one section. Matches the height of the section maps.
#define VERTICAL_SECTION_HEIGHT 32
#define VERTICAL_SECTION_WIDTH 17
/// Rows of the neighboring sections copied above and below each section.
/// Must cover half the view, the camera lag and the radius of a lamp.
#define VERTICAL_PAD 14
#define VERTICAL_CENTER_COLUMN 9
/// Sealed row on each end plus the copies.
#define VERTICAL_SLOT_HEIGHT (VERTICAL_SECTION_HEIGHT + 2 * VERTICAL_PAD + 2)
#define VERTICAL_SLOT_WIDTH (VERTICAL_SECTION_WIDTH + 1)
#define VERTICAL_EDGE_MARGIN 2
/// A section and both of its neighbors have to be different places.
#define VERTICAL_MIN_SECTIONS 3

/// Rows climbed before the sweeper wakes up.
#define VERTICAL_SWEEPER_TRIGGER 40
#define VERTICAL_SWEEPER_HEAD_START 24
/// Rows per second.
#define VERTICAL_SWEEPER_BASE_SPEED 1.5
#define VERTICAL_SWEEPER_SPEED_PER_SECTION 0.12
#define VERTICAL_SWEEPER_MAX_SPEED 4
/// The sweeper hurries while it is further away than this.
#define VERTICAL_SWEEPER_LEASH 26

#define VERTICAL_RESPAWN_DELAY (6 SECONDS)
#define VERTICAL_MILESTONE 50

#define DISPATCH_INTRO "intro"
#define DISPATCH_CLIMB "climb"
#define DISPATCH_IDLE "idle"
#define DISPATCH_SWEEPER "sweeper"
#define DISPATCH_CLOSE "close"
#define DISPATCH_DEATH "death"
