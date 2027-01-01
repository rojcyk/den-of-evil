# Audio

Core audio infrastructure handles playback. Original music, ambience, movement, combat, creature, loot and UI sounds are extensible content. Advanced processing is optional. The game must remain playable with audio muted or unavailable.

The [sound designer](../.codex/agents/sound_designer.toml) covers composition, ambience, sound effects, mixing and adaptive playback. The following boundaries connect that work to the game.

## Ashwick

The [Ashwick score](../game/audio/ashwick/score.tres) has three original instrumentals. All three can play anywhere in the village. The soft openings and unresolved endings share open strings, so each piece can follow either of the others.

| Piece | Length | What to listen for |
| --- | --- | --- |
| [The Rope Goes Slack](../game/audio/ashwick/well.ogg) | 2:14 | A plucked call by the well. A low bow answers only after several attempts. |
| [A Place Kept Warm](../game/audio/ashwick/hearth.ogg) | 2:06 | A thumb-picked lullaby by the cottage hearth, losing notes as it goes. |
| [Before the Last Amen](../game/audio/ashwick/chapel.ogg) | 2:14 | Long, strained bowed phrases leave the chapel to a few isolated plucks. |

After 2–5 seconds in town the first piece fades in. The [scheduler](../game/audio/music_schedule.gd) shuffles all three pieces and prevents consecutive repeats across shuffles. It joins one to three pieces with variable 3–8 second overlaps, then waits 20–80 seconds after the last note. Music-free time belongs to the world. You can still hear a door open.

[Ashwick's outdoor sounds](../game/audio/ashwick/ambience.tscn) continue through those rests. The [wind](../game/audio/wind.gd) starts at a random point in a 64-second recording of leaves rustling in small groups. After 10–26 seconds of breeze it eases down over 4–9 seconds, holds a light rustle for 3–9 seconds and builds back up over 5–11 seconds. The timing varies independently of the recording loop. The strongest breeze reaches the Wind player's −2 dB setting. Lulls stay 10–12 dB below that level so the leaves remain audible.

The distant wolf waits 4–9 minutes before its first call and between calls. Inside a building the outdoor sounds fall by about 8 dB over a second. Stepping outside restores the current breeze or lull without restarting the wind. Open-sided roofs such as the smithy pergola leave the outdoor sounds at full volume.

Each lit [fireplace](../game/audio/ashwick/fireplace.tscn) crackles within six metres of the traveller. The sound fades with distance and follows the camera's left and right as you orbit. Zooming leaves the level unchanged. The [local player](../game/audio/local_loop.gd) starts the loop at a random point and releases it when you leave earshot, put out the fire or mute **Effects**.

Opening the church door, any of the five house entrances or any of the three bedroom doors plays a short wooden latch sound. Bedroom doors leave the music schedule unchanged. The church favors *Before the Last Amen* and the houses favor *A Place Kept Warm* at the next opening if the piece still has a turn. Closing and reopening a door cannot keep restarting its theme. An existing rest continues. Loading a save with an open door does not sound the latch again.

### Interaction sounds

In Settings, turn **Music** down and leave **Effects** up to hear the [village interactions](ashwick.md#walk-the-village). Try the church lock, the altar candles and the [cellar chest](ashwick.md#storage-cellar). Locking and unlocking have distinct sounds. Try a locked door or tap a locked, keyless chest. The lock rattles as the message appears. **Open** moves the lid and **Close** seats it. **Search** leaves the open lid quiet. Listen for the puff as the candles go out and the flicker as they catch. All six altar wicks share one sound.

In Ashwick and on the Asset Map, right-click the [waypoint](ashwick.md#walk-the-village) and choose **Activate**. A deep resonance swells through the stone as light spreads from the centre to the outer runes. The low [hum](../game/audio/ashwick/waypoint_hum.ogg) carries a glassy overtone that swells every two seconds. The blue glow follows each swell. The hum fades out over 5.5 metres. **Deactivate** draws the glow inward as the sound drops in pitch and fades. Both cues last under a second. Returning within earshot or unmuting **Effects** restores only the hum. Leaving the map or reloading a save returns the stone to silence.

Try the fireplace in the western cottage or on the Asset Map. Putting it out cuts off the crackle with the same puff you hear from a candle. Relighting it plays the ignition sound once and brings back the crackle.

Reverse a door or chest lid mid-swing and the new movement cuts off that object's previous sound. A partly open door or lid takes less time to close, so its closing impact comes sooner. Reopen a chest as the lid falls and you hear the hinge stop as the lid reaches the top. Other objects keep sounding and the door's music request stands. Changing maps stops swing sounds. Restoring a saved state plays no interaction sounds.

Listen for coins, a key or the rustle of rope when items enter Inventory. A mixed **Take All** uses one rustle. A partial pickup sounds like the items that fit. If nothing fits, a softer refusal replaces the pickup sound. Turn **Effects** down to zero to keep the music and see the same results without the sounds.

## Cellars

The [storage cellar](ashwick.md#storage-cellar) replaces the village wind and wolf with [cellar ambience](../game/audio/cellar/ambience.tscn). A hollow resonance rises and recedes under the floor for the whole visit. It fades in over two seconds from a random point in a 56-second loop. Pausing holds its position. Resuming a save starts the loop at a fresh point.

Water strikes the flagstones every 5–15 seconds, joists creak every 27–65 seconds and stone shifts every 28–68 seconds. Each has an independent timer and slight pitch and level variation. Godot avoids immediate repeats among the three drip recordings and the two creaks. The mix accounts for the roof reducing the level by about 8 dB.

To reuse these sounds in another basement, set its map or region `ambience_path` to `res://game/audio/cellar/ambience.tscn`. The **Effects** slider controls the whole room. Resuming a save downstairs starts fresh timers. Climbing back up the ladder restores the cottage sounds.

## Dungeon previews

Open **M** and choose a preview. Each map has two original instrumentals. Either piece can start the visit. The [scheduler](../game/audio/music_schedule.gd) alternates them, sometimes leaving a rest after the first piece. The more tense piece can play during exploration. Neither piece depends on a combat event.

| Map and score | Piece | Length | What to listen for |
| --- | --- | --- | --- |
| [Church Basement](../game/audio/undercroft/score.tres) | [The Last Dry Leaf](../game/audio/undercroft/the_last_dry_leaf.ogg) | 1:56 | A falling figure on plucked gut strings. A low bow answers in the gaps. |
| Church Basement | [When the Bellows Falter](../game/audio/undercroft/when_the_bellows_falter.ogg) | 1:48 | A bowed line pulls against an uneven pluck as the organ fades. |
| [Basement Massacre](../game/audio/massacre/score.tres) | [The Prayer Breaks Off](../game/audio/massacre/the_prayer_breaks_off.ogg) | 1:56 | A low, wavering organ gives way to high, scraping strings. The bow digs in harder with each answer. |
| Basement Massacre | [Teeth at the Door](../game/audio/massacre/teeth_at_the_door.ogg) | 1:52 | A pair of dull drumbeats keeps returning under the low strings. The pulse speeds up and breaks off. |
| [Abandoned Crypt](../game/audio/crypt/score.tres) | [Water at the Shroud](../game/audio/crypt/water_at_the_shroud.ogg) | 1:52 | Bow hair catches against a string. A thin metallic tone hangs over the silence. |
| Abandoned Crypt | [Pallbearers Below](../game/audio/crypt/pallbearers_below.ogg) | 2:00 | A muffled drum sets a slow funeral pace, then drops out under the last cello phrase. |
| [Dirty Cave](../game/audio/cave/score.tres) | [The Last Shift](../game/audio/cave/the_last_shift.ogg) | 1:56 | A low flute call gets shorter each time it returns. |
| Dirty Cave | [The Hoist Slips](../game/audio/cave/the_hoist_slips.ogg) | 2:03 | Short down-bows, hollow wood and hide drums pull against each other like a failing winch. |

The crypt leaves the longest rests, from 18 to 42 seconds. Church Basement leaves 12 to 32 seconds and Dirty Cave leaves 9 to 27. In Basement Massacre the music starts after 0.7–1.8 seconds and leaves 7–19 seconds for water and shifting stone between runs. The [cellar sounds](#cellars) stay audible with Music muted. The Asset Map stays unscored. Run `godot --headless --script res://tests/run.gd -- ashwick_music` to verify both pieces on each map and the release of their streams after travel.

## Author a location

1. Make a [MusicScore](../game/audio/music_score.gd) resource. Add paths to non-looping Ogg Vorbis recordings and tune the entrance, overlap and rest ranges in seconds. Set `max_run` to 1 to leave silence after every piece. Keep overlaps shorter than the shortest recording. Include the audio files when exporting with a resource selection filter.
2. Set `music` on the [map](../game/world/map_definition.gd). A [region](../game/world/map_region.gd) can override it. Leave the region field empty to inherit the map, assign the same resource to carry a piece across a boundary, or supply an empty score for a quiet area.
3. Set `shared_cues` on a map to reuse a library such as [Ashwick's interaction sounds](../game/audio/ashwick/interaction_cues.tres). Each [SoundCue](../game/audio/sound_cue.gd) pairs an event with an optional source ID. For the same pair, map `audio_cues` override the library and region `audio_cues` override both.
4. Set `ambience_path` on a map or region to a scene like Ashwick's. Regions inherit the map path by default. The [ambience player](../game/audio/ambience.gd) loads only the listener's scene and keeps it playing across regions that share a path. Leaving the area or muting Effects releases its recordings and timers.

Make each direct child of the ambience scene an `AudioStreamPlayer` with the [ambient sound script](../game/audio/ambient_sound.gd). Set its outdoor volume, use the Ambience bus and choose Stream playback. For continuous sound, enable Loop on the Ogg import and leave `interval` at zero. For intermittent sounds, disable Loop, add a one-shot child named `Timer` and set `interval` to the minimum and maximum seconds between starts. Pause and focus loss freeze the wind and timers and discard any short sound in progress.

The player's committed tile selects the region. Streaming a neighboring region does not change the score. Maps and regions hold paths and timing data. The [player](../game/audio/music.gd) loads recordings on a background thread shortly before playback and uses two Godot audio players for equal-power fades. The [cue player](../game/audio/cue_player.gd) loads short effects for the current area and limits simultaneous effects to twelve. Keep short sounds finite. A Godot `AudioStreamRandomizer` resource can supply alternate takes. Use the MusicScore for long recordings.

## Trigger a sound or music change

Use the exact action name, such as `Open`, and the target placement ID, such as `chapel_entry`. A successful explicit interaction and opening a door automatically while walking both reach the same rules. A collected item keeps its placement ID through its final `Take`. On stairs, author `Enter` or `Exit` on the departure side. The sound can finish across the boundary and any music request applies after the destination score is ready.

For each event the cue player tries the exact source first, then the rule with no source. Only if neither matches the original action does it try a fallback event in the same order. Even a music-only action rule takes priority. [Ashwick's six main entrances](../game/world/ashwick.tres) have their own `Open` rules for the latch and music. Bedroom doors use `DoorOpen`. Only the library's `DoorClose`, `ChestOpen` and `ChestClose` recordings skip ahead for a shorter swing.

The [western cottage staircase](ashwick.md#western-cottage-lever) uses a separate `Pull lever` rule on `cottage_hearth`. A successful release plays [unlock.ogg](../game/audio/interaction/unlock.ogg) once and leaves the music unchanged. The cue stays silent on **Examine**, an interrupted approach or a reload.

A loose `Take` falls back to `TakeCoins`, `TakeKey` or `TakeCloth`. Container withdrawals use those events directly without a source. The [prayer book](ashwick.md#church-key-and-letter) uses the `TakeKey` fallback only when **Examine** grants the Church key. Later readings are silent. Pickups with no room use `InventoryFull`. Canceling an approach plays no sound.

Confirmed lock refusals use `Locked`. On a locked, keyless chest, `Examine` falls back to `Locked` whether you tap the chest or choose the action from the menu.

Crossing a region boundary sends `EnterRegion` with the destination region ID. Starting or restoring a map selects its score without replaying an arrival action. An incoming urgent request takes precedence over routine requests while the new recording loads. A subsequent urgent event can bring back the same music after a rest begins.

For a new event, connect the gameplay signal to a presentation callback in the game scene. For example, a confirmed encounter could call `$Cues.trigger(&"Encounter", encounter_id)`. The gameplay system never waits on the audio system. Set the optional effect path, bus and volume on the cue. Choose what the music should do independently.

| Music action | Behavior | Example use |
| --- | --- | --- |
| Keep | Play only the short sound. | A pickup |
| Next | Queue a piece for the next opening, respecting the current phrase and rest. | Entering a familiar place |
| Interrupt | Crossfade to the requested piece over `fade_seconds`, even during a rest. After the piece, wait before returning to the area score. | A major encounter |
| Silence | Fade the music out over one second, cancel the pending piece and wait `silence_seconds`. Effects remain audible. | The aftermath of a battle |

Settings saves **Music** and **Effects** independently. Zero mutes that category. In the [bus layout](../default_bus_layout.tres), Ambience, Movement, Combat and UI have independent mixer levels and feed the Effects slider. Music feeds Master separately. Settings and Maps pause music and its timers, and discard short effects. A new game session chooses a fresh schedule for the restored location. No playback position, event queue or audio random state belongs to the world save.

Run `godot --headless --script res://tests/run.gd -- ashwick_ambience ashwick_music` for scheduling, door events, volume, pause, travel and recovery checks. For a listening check, start in [Ashwick](ashwick.md), walk into the western cottage and back outside and stay through a rest. Verify the wind and latch with Music at zero, then the score with Effects at zero.

## Gameplay and presentation

- Use the location, surface, equipment and gait to choose appropriate sounds. Align footsteps with visible contact.
- Keep attack warnings, release and results distinguishable. Use confirmed [combat](combat.md) outcomes for impact sounds. Audio timing cannot delay a warning, hit or cooldown.
- Tie drop and pickup feedback to the actual [loot and inventory](items-and-loot.md) events. Opening a bag is a different action from taking its contents.
- Allow the score to respond to location and combat intensity. Keep the region recognizable under pressure and leave space for gameplay cues.

Keep music, ambience, movement, combat and UI independently adjustable. Respect mute, saved player preferences and [Settings pause](settings-and-debug.md). On resume, discard stale cues. Effects that are disabled should do no ongoing processing.

**Check the result.** Test a fight and a pickup with music muted, all audio muted and normal playback. The same events must resolve in each case. Opening and closing Settings must not replay old hits or pickup cues.
