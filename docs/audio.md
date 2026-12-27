# Audio

Core audio infrastructure handles playback. Original music, ambience, movement, combat, creature, loot and UI sounds are extensible content. Advanced processing is optional. The game must remain playable with audio muted or unavailable.

The [sound designer](../.codex/agents/sound_designer.toml) covers composition, ambience, sound effects, mixing and adaptive playback. The following boundaries connect that work to the game.

## Gameplay and presentation

- Use the location, surface, equipment and gait to choose appropriate sounds. Align footsteps with visible contact.
- Keep attack warnings, release and results distinguishable. Use confirmed [combat](combat.md) outcomes for impact sounds. Audio timing cannot delay a warning, hit or cooldown.
- Tie drop and pickup feedback to the actual [loot and inventory](items-and-loot.md) events. Opening a bag is a different action from taking its contents.
- Allow the score to respond to location and combat intensity. Keep the region recognizable under pressure and leave space for gameplay cues.

Keep music, ambience, movement, combat and UI independently adjustable. Respect mute, saved player preferences and [Settings pause](settings-and-debug.md). On resume, discard stale cues. Effects that are disabled should do no ongoing processing.

**Check the result.** Test a fight and a pickup with music muted, all audio muted and normal playback. The same events must resolve in each case. Opening and closing Settings must not replay old hits or pickup cues.
