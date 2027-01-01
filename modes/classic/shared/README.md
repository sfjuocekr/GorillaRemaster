# Classic mode assets

## Scene structure

`cga/` and `ega/` stay separate and never refer to each other. This folder holds what both use, and never refers to either of them.

- `prototype_game_mode_classic.tscn` is the base world for all four variants. It sets the skyline script, the random seed, the draw order of the building layers and the environment node. Its layout, sun, tile sets and actors are empty. Each variant fills them in, so the base does not run alone.
- `building_impact.tscn`, `classic_font.tres`, `classic_skyline.gd` and the cue sets in `audio/` are also used by both.

Each night scene changes only what differs by night:

- `night/visuals_night.tscn` inherits from the day `visuals.tscn` of the same variant. It changes colors and sprite rows.
- `night/intro_*_night.tscn` inherits from the day intro. It changes the gorilla frames and the heading color (CGA) or font (EGA).
- `night/prototype_game_mode_*_night.tscn` inherits from the shared base world, not from the day world. An inherited scene cannot swap the actors scene inside it.

A change to a day visuals or intro scene also reaches its night scene, unless the night scene overrides that value.

In a world scene, `RuntimeGameVisuals` has `index="5"`. This keeps it before `Environment`.

The launch scenes (`prototype_CGA.tscn`, `prototype_EGA.tscn` and their night versions) inherit straight from `core/match/prototype_unified.tscn`. Themes, suns, palettes, layouts, world profiles and tile sets are separate files, because Godot resources cannot inherit from each other.

## Art and audio

CGA art lives in `modes/classic/cga/art/`, EGA art in `modes/classic/ega/art/`, and the WAV files both share in `modes/classic/shared/audio/`. Raw records, palette and PLAY data, and full conversion notes live in [`assets/gorilla-bas-extract/README.md`](../../../../assets/gorilla-bas-extract/README.md).

Rebuild the mode-specific sheets and audio from the repository root with `python3 tools/asset-extraction/extract_gorilla_assets.py`. Rebuild only banana PNGs with `python3 tools/asset-extraction/extract_gorilla_assets.py --bananas-only`. Rebuild the Godot skyline TileSets from the repository root with `godot-mono --headless --path src --script "$(pwd)/tools/asset-extraction/build_skyline_tilesets.gd"`. The game-ready banana, gorilla, sun, and building/window textures each have separate CGA and EGA sheets. Individual banana frame PNGs and 32×32 gorilla pose PNGs are kept in top-level `assets/gorilla-bas-extract/textures/`. Use nearest-neighbor filtering.

The banana sheets are 32×8, with four centered 8×8 cells in left, down, up, right order.

The sun sheets are `cga/art/sun-cga-sheet.png` and `ega/art/sun-ega-sheet.png`, each 144×96 with day and night rows of 48×48 cells: happy, shocked, and day rays. Both use drawing origin (23, 23), with native-size artwork and transparent padding.

The building sheets are `cga/art/building-window-cga-sheet.png` (two rows of thirteen 4×5 cells) and `ega/art/building-window-ega-sheet.png` (thirteen 10×15 cells). Columns 0–2 are building fills, columns 3–4 are unlit/lit windows, and columns 5–12 are top-left, top, top-right, left, right, bottom-left, bottom, and bottom-right outline tiles. Outline pixels use the mode's background color. CGA only uses fill column 0. `cga/art/skyline-cga.tres` and `ega/art/skyline-ega.tres` expose those atlases through TileSetAtlasSource, with collision on solid fills and no collision on windows or outlines.

EGA fill columns 0–2 map source attributes 5, 6, and 7 to `#aaaaaa` light gray, `#aa0000` red, and `#00aaaa` cyan. Column 3 is the unlit attribute 8 window at `#555555` dark gray; column 4 is the lit attribute 14 window at `#ffff55`. The generator maps each random source fill attribute directly to its corresponding column.

See [the sprite-sheet and TileMap workflow](../../../../design/gorilla-bas-tilemap-workflow.md) for mode selection, layer order, procedural skyline generation, and collision tradeoffs.

CGA palette migration: the generated gorilla sheet contains day rows 0–1 and night rows 2–3 (normal and mirrored); the banana and building/window sheets contain day row 0 and night row 1. The source-derived pixel masks are unchanged; only opaque palette inks differ. The CGA skyline TileSet exposes both rows, with collision on each fill. The sun sheet already contains the yellow day sun and white night moon. Rebuild using the commands above and `build_character_tilesets.gd` for character TileSets. Binary PNGs are generated source assets, not edited imports. Verification: Godot headless import and gameplay, skyline, menu, and launch-anchor tests; display-rendered palette checks remain separate.
