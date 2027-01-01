class_name AudioKeys
extends RefCounted

## Names of every sound cue and district sound. Cue sets (.tres files), the district
## audio config and the call sites all use these keys instead of raw numbers or strings.
## Keys are grouped by prefix: gameplay.*, menu.* and district.*.

# Gameplay cues (were the sound effect line numbers 931, 267, 475, 1138, 1141).
const GAMEPLAY_LAUNCH := &"gameplay.launch"
const GAMEPLAY_BUILDING_HIT := &"gameplay.building_hit"
const GAMEPLAY_GORILLA_HIT := &"gameplay.gorilla_hit"
const GAMEPLAY_VICTORY_A := &"gameplay.victory_a"
const GAMEPLAY_VICTORY_B := &"gameplay.victory_b"

# Menu cues (were 689, 572, 638, 643, 648, 653, 659, 663).
const MENU_TITLE := &"menu.title"
## Classic filename is beep-572.wav.
const MENU_BEEP := &"menu.beep"
const MENU_INTRO_MELODY_1 := &"menu.intro_melody_1"
const MENU_INTRO_MELODY_2 := &"menu.intro_melody_2"
const MENU_INTRO_MELODY_3 := &"menu.intro_melody_3"
const MENU_INTRO_MELODY_4 := &"menu.intro_melody_4"
const MENU_INTRO_DANCE_A := &"menu.intro_dance_a"
const MENU_INTRO_DANCE_B := &"menu.intro_dance_b"

# District sounds, played by GameAudioConfig.district_cues.
const DISTRICT_APEX := &"district.apex"
const DISTRICT_BELL := &"district.bell"
const DISTRICT_BRICK := &"district.brick"
const DISTRICT_SNAP := &"district.snap"
const DISTRICT_VICTORY := &"district.victory"
