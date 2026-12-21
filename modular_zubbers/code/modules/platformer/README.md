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

- **A / D** move on the ground, steer a little in the air, and swing the body
  while hanging.
- **W / S** climb up or down while standing on a ladder. While hanging, **W**
  climbs onto a ledge above the hold when there is one. Ordinary movement is
  locked while hanging, charging a jump or in the air.
- **S** drops through a pass-through platform. Jumping up through one lets you
  land on it on the way down.
- **Left / right mouse button** controls the corresponding hand. Hold a button
  to keep reaching: the hand closes on the nearest reachable hold towards the
  cursor, so precise clicks are not needed. Let go of the button to release the
  hold. A press shorter than 0.3 seconds latches the hand instead, and another
  short press on the same hold opens it. Pressing a holding hand's button over
  another hold moves that hand there. Both hands may share a hold to rest.
  The body follows the hand that closed last, one tile per 0.15 seconds, so
  quick alternating grabs climb smoothly. A hand left out of reach lets go.
  A hand with an item in it uses that item. Shift, Ctrl and Alt clicks keep
  their ordinary actions.
- **Tab** opens the climbing pouch: eight slots around the character. The mouse
  button picks the hand that takes or stores an item. A gripping hand is busy.
- **Space** charges a jump towards the cursor. A dotted arc shows the path the
  jump will take, stops where it would hit something, and marks the landing
  spot with a ring. It turns from white to orange as the charge grows, and the
  body crouches. A tap jumps about one and a half tiles high, a full charge of
  0.45 seconds about three and a half. Jumps from the ground always rise a
  little. Jumps from a hold or a ladder may aim slightly downwards.
- **Coyote time** lets you jump up to 0.15 seconds after walking off an edge or
  letting go.

## Physics

Flight is simulated every server tick with a velocity. Rising uses a gravity of
30 tiles per second squared, falling 48, and both are softer near the top of
the arc. Falls reach 19 tiles per second. Corners keep whichever axis is free,
ceilings stop the rise, and walls stop sideways movement. Afterimages trail fast
movement and the wind starts howling near top speed.

Falls of more than 5 tiles hurt on landing, falls of 22 tiles or more kill, and
falling for 44 tiles without landing kills in the air. A catch on a hold stops
the fall without damage and turns the momentum into a swing.

All tuning values are in `_defines.dm`.

## Hands and stamina

A grab requires a usable hand with at least 15 stamina. Items and disabled limbs
block grabs. One hand drains 16 per second. Two hands drain 8 each. A free hand
recovers 10 per second.

Hands are white and turn red as they tire: the hand slots at the bottom of the
screen, the grip items in them and the hands drawn on the holds. A gripping hand
is drawn on its hold with an arm reaching from the shoulder, as part of the
character's sprite, so everybody can see what is being held. Nearby visible
holds show a small hand marker to the climber, brighter within reach.

The body hangs below its hold and swings like a pendulum around the hands. A and
D push the swing. Two hands hold it steadier. Jumps squash and stretch the
body, and landings, grabs and climbing kick up dust.

Standing on a floor or platform or hanging from a hold restores up to 2 points
per second from each of brute, burn, oxygen and toxin damage. Soft and hard
critical states are disabled in this mode. Lethal damage can still kill.
Movement is flagged as flying for other systems. Platformer gravity controls
movement on the map, normal z-level flight is blocked, and the floating
animation is suppressed.

## Screen

The HUD is reduced to the two hands. Health, mood, alerts, action buttons and
clothing slots are hidden, and the clothing hotkeys are blocked. The previous
HUD returns when the mode ends. The camera trails behind movement, dips on hard
landings and catches up. A vignette, film grain and a color tint cover the view.

`set_grade()` changes the tint. `set_danger()` takes 0 to 1 and controls the
red glow from below and the camera tremor.

## Vertical shaft

An endless climb. Use the **Vertical Shaft** admin verb (Admin.Fun) to build it
ahead of time, place an entry ladder, send players in and bring them back. The
shaft is also built by the first climber if nobody built it before, which takes
a while.

### Entry

`/obj/structure/vertical_entrance` is an ordinary looking ladder for the
station. Clicking it plays a climb three tiles up, then the climber comes out in
the start section. Its sprite is `modular_zubbers/icons/platformer/entrance.dmi`,
state `ladder`, 32 by 96 pixels, standing on its tile. Held items are put away
on entry and returned on leaving through the exit hatch or the admin verb.

### Layout

- **Start:** `_maps/templates/vertical/ladder_start.dmm`, 17 by 32 tiles, always
  first. Place `/obj/effect/landmark/vertical_start` where climbers appear.
  The current file is a placeholder. Once a climber is past its upper edge, a
  hatch closes below them and they cannot go back.
- **Biomes:** each biome fills a z-level of its own with as many sections as
  fit: 60 in a world of 255 by 255 tiles. Set `section_limit` on a biome to
  use fewer. Maps are dealt from a shuffled deck, so the same map never comes
  twice in a row. `opening_section` picks the map that opens the biome.
- **Transitions:** if `<biome id>_transition.dmm` exists, it is the last section
  of the biome and leads into the next one. Without it, the biome ends on an
  ordinary section.
- **The end:** the last biome loops forever. Its last section repeats its first
  map, so the loop joins without a seam.

A climber's `level` counts the sections passed since the start, which is level
0. The outer 14 rows of both neighbors are loaded again around each section.
When a climber steps into such a copied row, `relocate()` moves them to the
original, carries their grips over and replays the step as a pixel animation.
Both places look the same, so the move is invisible, including across z-levels.
Anything that changes a tile at runtime has to change every tile returned by
`copies_of()`.

Climbers see and hear each other only on matching levels. A climber near the
edge of a section also gets an echo in the copied rows of the next one, so
players on both sides of an edge see each other.

Every 50 metres a big height notice appears on screen. The dispatcher speaks
at most once every three to five minutes, except for the greeting, biome
arrivals, the monster and deaths. Ambience plays at volume 15.

### The monster

It wakes 26 rows below a climber who enters a biome of stage 3 or above, climbs
after them, speeds up with each section and hurries when left far behind. Each
climber has their own and sees only that one. Contact is lethal. Dead climbers
start again at the start after six seconds.

The sprite and sounds are placeholders. Replace `icon`, `icon_state`,
`sprite_offset_x`, `sprite_offset_y`, `wake_sound`, `near_sounds` and
`catch_sound` on `/datum/vertical_monster` in `vertical/monster.dm`. The current
sprite is 96 by 96 pixels and hangs below the monster's height. Tuning values
are in `vertical/_defines.dm`.

### Adding content

- **Section:** draw a 17 by 32 map, save it as
  `_maps/templates/vertical/<biome id>_<number>.dmm` and raise `section_count`
  of the biome. Keep the outer column on each side a wall, and leave a way up
  through the top rows and the bottom rows, because sections follow each other
  in random order. Use a light range of 4 at most.
- **Biome:** add a `/datum/vertical_biome` subtype with its own `stage`.
- **Dispatcher line:** add it to `lines` in `vertical/dispatcher.dm`. Only words
  from `GLOB.vox_sounds` can be spoken. The unit test names any missing word.

## Source layout

- `platformer.dm` handles component lifetime, signals and processing.
- `movement.dm` handles flight, landing, jumping, relocation and climbing after
  the hands.
- `grips.dm` handles grabbing, stamina and facing.
- `pose.dm` handles the swing, squash and stretch.
- `input.dm` handles the mouse, the cursor position and the Tab key.
- `camera.dm` handles camera lag and tremor.
- `hud.dm` handles the reduced HUD, the hand slots and screen effects.
- `inventory.dm` handles the climbing pouch.
- `cursor.dm` handles cursor feedback.
- `jump_visuals.dm` handles the jump arc, dust and other effects.
- `markers.dm` handles handhold markers and the visible gripping hands.
- `elements.dm`, `mapping_helpers.dm` and `_defines.dm` contain map elements,
  helper presets and shared constants.
- `vertical/` contains the shaft: `ladder.dm` builds it, `climber.dm` tracks a
  player, `entrance.dm` is the way in, `monster.dm`, `dispatcher.dm`,
  `biomes.dm`, `structures.dm` and `admin.dm` cover the rest.
