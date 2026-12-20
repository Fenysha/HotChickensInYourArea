# Platformer mode

Call `player.set_platformer_mode(TRUE)` or `player.set_platformer_mode(FALSE)` on a
`/mob/living/carbon`. Repeated entry preserves stamina. Death disables the mode.

## Mapping

Place helpers from `/obj/effect/mapping_helpers/atom_injector/element_injector/`.
Alternatively, call `AddElement(/datum/element/platformer_floor)` in a turf's
`Initialize` after the parent call. The other elements work the same way.

| Helper | Element | Placement |
| --- | --- | --- |
| `platformer_entry` | `/datum/element/platformer_gate` | Use on an open entry tile. Set `platform = 0` on the helper to disable its platform. |
| `platformer_entry/no_platform` | `/datum/element/platformer_gate/no_platform` | Entry preset with the platform disabled. |
| `platformer_exit` | `/datum/element/platformer_gate/exit` | Exit tile |
| `platformer_floor` | `/datum/element/platformer_floor` | Each tile the character stands on |
| `platformer_grip` | `/datum/element/platformer_grip` | Set `target_type` to the intended object type. Defaults to `/obj/structure`. Use `/turf` for walls. |
| `platformer_ladder` | `/datum/element/platformer_ladder` | Each tile of a vertical ladder. Every rung also acts as a handhold. |
| `platformer_platform` | `/datum/element/platformer_platform` | Open tile that supports standing and can be crossed from below |
| `platformer_platform/grippable` | `/datum/element/platformer_platform/grippable` | Open pass-through platform that also acts as a handhold |

Elements preserve existing sprites. Mark the route with visible props or decals.
For a small course, place an entry three tiles above a row of floor tiles, a
ladder beside the row and an exit on the upper landing. Press S at the entry
to drop into the course. Keep the route passable.
Solid obstacles stop falling but do not grant a jump unless the character's
tile provides support.

## Controls

- **A / D** move horizontally or lean into a swing while hanging.
- **W / S** climb up or down while standing on a ladder. While hanging,
  **W** pulls toward the hold or onto a reachable ledge above it. A hand
  gripping the ladder follows the next rung on a pull-up. Ordinary movement
  is locked until the character releases the hold or jumps. Ladder steps
  and pull-ups are spaced at least 0.2 seconds apart. Ground movement also
  has an additional slowdown while the mode is active.
- **S** drops through a pass-through platform, including the entry tile.
  Jumping up through one lets you land on it during descent.
- **Left / right mouse button** controls the corresponding hand. Hold a button
  to keep reaching: the hand closes on the nearest reachable hold towards the
  cursor, so precise clicks are not needed. Let go of the button to release the
  hold. A press shorter than 0.3 seconds latches the hand instead, and another
  short press opens it. A successful grab pulls the character onto the hold's
  tile if collision allows it. Each grip occupies its own inventory hand slot.
  A hand with an item in it uses that item. Shift, Ctrl and Alt clicks keep
  their ordinary actions.
- **Tab** opens the climbing pouch: eight slots around the character. The mouse
  button picks the hand that takes or stores an item. A gripping hand is busy.
- **Space** charges a jump. The arrow shows the launch direction and grows
  and changes color as strength increases. Release for one tile, two after
  0.2 seconds or three after 0.4 seconds.
- Hold **A** or **D** while charging to aim diagonally. Add **S** to jump
  horizontally. The launch keeps the direction shown when you release Space.
  Midair grabs become available 0.25 seconds after launch or when you land.
- **Coyote time** lets you release a jump up to 0.3 seconds after walking
  off a platform or ladder, letting go or losing the last grip. Gravity
  continues during this window. Jumping consumes the window.

## Stamina and falling

The two inventory hand slots show grip icons when occupied by a hold.
A grab requires a usable hand with at least 15 stamina. Items and disabled
limbs block grabs. A hand already gripping can transfer to another hold.
One hand drains 16 per second. Two hands
drain 8 each. A free hand recovers 10 per second.

Nearby visible handholds show a hand marker to the platformer player, brighter
when within reach. A gripping hand is drawn on its hold as part of the
character's sprite, so everybody can see what is being held. It shifts from
green toward red as stamina drops.

Airborne moves use a glide matched to their step interval. Powered jump
steps take 0.2 seconds and the descent from a jump uses 0.15-second steps.
The character appears closer to the camera during launch. Jumping and
grabbing play different sounds. Jumps and falls leave short afterimages,
and the character tumbles during a fall. Airborne movement preserves facing
unless the player steers left or right. Continuous falls deal increasing
damage after 0.6 seconds and become fatal at 3 seconds.
Landing adds no impact damage.
Standing on a floor or platform or hanging from a hold restores up to
2 points per second from each of brute, burn, oxygen and toxin damage.
Soft and hard critical states are disabled in this mode. Lethal damage
can still kill the character.
Movement is flagged as flying for other systems. Platformer gravity controls
movement on the map, normal z-level flight is blocked, and the floating
animation is suppressed.

## Screen

The HUD is reduced to the two hands. Health, mood, alerts, action buttons and
clothing slots are hidden, and the clothing hotkeys are blocked. The previous
HUD returns when the mode ends. The camera trails behind movement and catches
up. A vignette, film grain and a color tint cover the view.

`set_grade()` changes the tint. `set_danger()` takes 0 to 1 and controls the
red glow from below and the camera tremor.

## Vertical shaft

An endless climb on a single z-level. Use the **Vertical Shaft** admin verb
(Admin.Fun). The first use builds the z-level. The verb then places entry
hatches, sends players in and brings them back. Players can also leave through
the exit hatch at the start. Held items are returned on leaving.

### How it loops

Section maps form a ring ordered by biome stage. A climber's `level` counts the
sections they have passed and has no limit. The level modulo the ring length
picks the physical section. Sections stand in random places on the z-level.

The outer 14 rows of both neighbors are loaded again around each section. When
a climber steps into such a copied row, `relocate()` moves them to the original,
carries their grips over and replays the step as a pixel animation. Both places
look the same, so the move is invisible.

Anything that changes a tile at runtime has to change every tile returned by
`copies_of()`.

Climbers see and hear each other only on matching levels. A climber near the
edge of a section also gets an echo in the copied rows of the next one, so
players on both sides of an edge see each other. Clicking an echo does nothing.

### The Sweeper

A maintenance rig wakes up 24 rows below a climber who has reached 40 m. It
speeds up with each section and hurries when left far behind. Each climber has
their own and sees only that one. Contact is lethal. Dead climbers start again
at the bottom after six seconds. Tuning values are in `vertical/_defines.dm`.

### Adding content

- **Section:** draw a 17 by 32 map, save it as
  `_maps/templates/vertical/<biome id>_<number>.dmm` and raise `section_count`
  of the biome. Keep a ladder in column 9 on the first and last three rows,
  because every section has to connect to every other one. Keep the two outer
  columns on each side as walls. Use a light range of 4 at most.
- **Biome:** add a `/datum/vertical_biome` subtype with its own `stage`.
- **Dispatcher line:** add it to `lines` in `vertical/dispatcher.dm`. Only words
  from `GLOB.vox_sounds` can be spoken. The unit test names any missing word.

The ring uses as many sections as the world has room for, shared evenly between
the biomes. A world of 255 by 255 tiles has room for all 16. A smaller world
gets a random selection, and at least three have to fit.

## Source layout

- `platformer.dm` handles component lifetime, signals and processing.
- `movement.dm` handles movement, relocation, ladder transitions, jumping and
  gravity.
- `grips.dm` handles targeting, stamina, facing and swing animation.
- `input.dm` handles held mouse buttons and the Tab key.
- `camera.dm` handles camera lag and tremor.
- `hud.dm` handles the reduced HUD and screen effects.
- `inventory.dm` handles the climbing pouch.
- `cursor.dm` handles cursor feedback.
- `jump_visuals.dm` handles the charge arrow and launch scaling.
- `markers.dm` handles handhold markers and the visible gripping hands.
- `elements.dm`, `mapping_helpers.dm` and `_defines.dm` contain map elements,
  helper presets and shared constants.
- `vertical/` contains the shaft: `ladder.dm` builds it, `climber.dm` tracks a
  player, `sweeper.dm`, `dispatcher.dm`, `biomes.dm`, `structures.dm` and
  `admin.dm` cover the rest.
