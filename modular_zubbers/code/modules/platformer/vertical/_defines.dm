/// Rows that belong to one section. Matches the height of the section maps.
#define VERTICAL_SECTION_HEIGHT 32
#define VERTICAL_SECTION_WIDTH 17
/// Rows of the neighboring sections copied above and below each section.
/// Must cover half the view, the camera lag and the radius of a lamp.
#define VERTICAL_PAD 14
#define VERTICAL_CENTER_COLUMN 9
/// A sealed row below the copies, then the copies and the section. Slots stacked on top of each other share the sealed row.
#define VERTICAL_SLOT_HEIGHT (VERTICAL_SECTION_HEIGHT + 2 * VERTICAL_PAD + 1)
/// Section maps have walls on both sides, so slots stand side by side without a gap.
#define VERTICAL_SLOT_WIDTH VERTICAL_SECTION_WIDTH
/// Every biome needs room for an entry, a middle and a way out.
#define VERTICAL_MIN_SECTIONS 3
#define VERTICAL_START_MAP "_maps/templates/vertical/ladder_start.dmm"

/// Biomes of this stage and above are hunted.
#define VERTICAL_MONSTER_STAGE 3
#define VERTICAL_MONSTER_HEAD_START 26
/// Rows per second.
#define VERTICAL_MONSTER_BASE_SPEED 1.6
#define VERTICAL_MONSTER_SPEED_PER_SECTION 0.04
#define VERTICAL_MONSTER_MAX_SPEED 4
/// The monster hurries while it is further away than this.
#define VERTICAL_MONSTER_LEASH 28

#define VERTICAL_RESPAWN_DELAY (6 SECONDS)
/// Climbed rows between height notices.
#define VERTICAL_MILESTONE 50
/// Pause between ordinary dispatcher lines.
#define VERTICAL_DISPATCH_MIN_GAP (3 MINUTES)
#define VERTICAL_DISPATCH_MAX_GAP (5 MINUTES)
#define VERTICAL_AMBIENCE_VOLUME 15

#define DISPATCH_INTRO "intro"
#define DISPATCH_CLIMB "climb"
#define DISPATCH_IDLE "idle"
#define DISPATCH_MONSTER "monster"
#define DISPATCH_CLOSE "close"
#define DISPATCH_DEATH "death"
