class_name SoundCue
extends Resource
## An event can play a short sound, change the music, or do both.

enum MusicAction { KEEP, NEXT, INTERRUPT, SILENCE }

@export var event: StringName
## Empty matches any source. Otherwise use a placement ID or region ID.
@export var source: StringName
## A short, non-looping AudioStream, including AudioStreamRandomizer resources.
@export_file("*.ogg", "*.mp3", "*.wav", "*.tres") var sound: String
@export_enum("Effects", "Ambience", "Movement", "Combat", "UI") var bus := "Effects"
@export_range(-60, 0, 0.5, "suffix:dB") var volume_db := 0.0
@export var music_action: MusicAction
@export_file("*.ogg") var track: String
@export_range(0.1, 15, 0.1, "suffix:s") var fade_seconds := 2.0
@export_range(0, 300, 1, "or_greater", "suffix:s") var silence_seconds := 30.0
