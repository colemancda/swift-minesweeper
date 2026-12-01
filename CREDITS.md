# Credits

Every third-party asset bundled with the app is listed here: where it came from, its licence, and when it was added.
Add a row in the same commit as the asset.

Only licences that require neither attribution nor share-alike are allowed in the app bundle (CC0, public domain).
Source files (SVG masters, 3D models, render files) live in `Design/` and are not bundled.

## Art

| Asset | File(s) | Source | Author | Licence | Added |
|---|---|---|---|---|---|

## Audio

| Asset | File(s) | Source | Author | Licence | Added |
|---|---|---|---|---|---|

## Original artwork and sound

The app icon is drawn by `Design/AppIcon/AppIconGenerator.swift`. The explosion and win sounds are synthesised at run
time by `App/Minesweeper/Audio/SoundEffects.swift`. Both are original to this project.

The reveal and flag sounds (`App/Minesweeper/Audio/Sounds/`) are from Kenney's UI Audio pack (click4 and click1,
converted to WAV), released under CC0: <https://kenney.nl/assets/ui-audio>.

## Code-drawn artwork

The tiles, numbers, flag, mine and question mark are drawn in code by `TileTextureFactory`
(`Sources/MinesweeperSpriteKit/TileTextureFactory.swift`). They are original to this project.
Vector icons in the app's asset catalog, named `TileFlag`, `TileMine` and `TileQuestion`, replace the drawn icons when present.
