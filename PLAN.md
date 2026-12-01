# Minesweeper for iOS & macOS — Implementation Plan

A native Minesweeper for iPhone, iPad and Mac. The app shell is SwiftUI and the board is drawn with SpriteKit.
GNOME Mines and the classic Windows Minesweeper are the references for **rules, controls and features**.
The art and sounds are our own or come from CC0 / Meshy.ai (see §5a). We don't copy either game's sprites, smiley face, fonts or sounds.

Toolchain: Xcode 27.2 / Swift 6.4, Swift 6 language mode with strict concurrency.

---

## 1. Feature scope

### Core (v1.0)

| Feature | Behaviour | Reference |
|---|---|---|
| Difficulties | Beginner 9×9 / 10, Intermediate 16×16 / 40, Expert 30×16 / 99 | Windows + GNOME |
| Custom game | Width 8–50, height 8–50, mines 1…(w·h − 9). The dialog shows mine density in % | GNOME custom size, Windows custom field |
| Safe first click | Mines are placed after the first reveal. The clicked cell and its 8 neighbours are mine-free, so the first click always opens an area | GNOME |
| Reveal / flood fill | Revealing a 0 opens its whole zero region and the numbered border around it | both |
| Flag / question mark | Secondary action cycles hidden → flag → (?) → hidden. The question-mark state can be turned off | Windows "Marks", GNOME "Use question flags" |
| Chording | When a number has as many flags around it as its value, clicking it (or left+right / middle click) reveals the other neighbours. A wrong flag means you lose | both |
| Mine counter | Mines − flags. It can go negative. Optional warning colour when there are too many flags around a number | Windows / GNOME "warn if too many flags" |
| Timer | Starts on the first reveal and stops on win or loss. Shown as `000` or `m:ss` (a setting) | both |
| Status / New Game button | Our own face-style button showing idle / pressing / won / lost. Clicking it starts a new game | Windows-style (original art) |
| Pause | Hides the board and stops the timer. Pauses on its own when the app goes to the background or the window loses focus | GNOME |
| Game over | On a loss: reveal all mines, show the mine that went off, mark wrong flags. On a win: flag the remaining mines and play a celebration | both |
| Best times & stats | For each difficulty: played, won, win %, current and best streak, and the top 10 times with dates | GNOME scores, Windows statistics |
| Replay | "Restart this board" (same layout) and "New game" | Windows 7 "Restart this game" |
| Settings | Question marks, chord on number click, reveal on mouse-up, sound, haptics, timer format, colour theme, auto-pause | — |

### Platform input

| Action | macOS | iOS / iPadOS |
|---|---|---|
| Reveal | Left click (fires on mouse-up; you can drag to change the pressed cell, Windows-style) | Tap |
| Flag | Right click / ctrl-click | Long-press (with haptic), or tap while in Flag mode |
| Chord | Click a number, middle click, or left+right together | Tap a number |
| Mode toggle | — | Reveal ⇄ Flag toggle in the toolbar |
| Zoom / pan | Pinch on trackpad, ⌘+/⌘−, scroll | Pinch, two-finger pan |
| Keyboard | Arrow keys move the cursor, Space reveals, F or ⇧Space flags, Return chords (GNOME has keyboard play) | Hardware keyboard: same |
| Pointer on iPad | — | Right click / secondary click flags |

### Stretch (after v1.0)
- **No-guess boards**: generate with a constraint solver until the board can be solved without guessing.
- **Hint**: reveal one safe cell, with a time penalty.
- iCloud sync of stats (`NSUbiquitousKeyValueStore`), Game Center leaderboards, a widget for best times.
- Save and restore an unfinished game across app launches.

---

## 2. Architecture

```
┌──────────────────────── SwiftUI (App target) ────────────────────────┐
│ MinesweeperApp ─ WindowGroup ─ GameView                              │
│   HeaderView (mine counter · status button · timer)                  │
│   SpriteView(scene: controller.scene)                                │
│   Toolbar / .commands (macOS menus) / sheets (Settings, Stats, Custom)│
└──────────────▲──────────────────────────────────┬────────────────────┘
               │ @Observable state                │ intents (newGame, pause…)
┌──────────────┴──────────────────────────────────▼────────────────────┐
│ GameController  (@MainActor @Observable)                             │
│   owns Game (model), Clock, StatsStore, Settings                     │
│   receives BoardInput from scene → calls Game → gets [GameEvent]     │
│   → forwards events to scene for animation, updates published state  │
└──────────────▲──────────────────────────────────┬────────────────────┘
               │ BoardInput (reveal/flag/chord @ coord)   │ apply([GameEvent])
┌──────────────┴──────────────────────────────────▼────────────────────┐
│ BoardScene : SKScene   (MinesweeperSpriteKit)                         │
│   CellNode grid · SKCameraNode zoom/pan · procedural texture atlas   │
│   platform input → BoardInput · animations · particles               │
└──────────────────────────────────────────────────────────────────────┘
┌──────────────────────────────────────────────────────────────────────┐
│ MinesweeperEngine (Foundation only, value types, fully unit tested)  │
│   Difficulty · Coordinate · Cell · Board · Game · GameEvent · RNG    │
└──────────────────────────────────────────────────────────────────────┘
```

Rules:
- **There is one source of truth**: the `Game` value in `GameController`. The scene never makes game decisions. It turns input into `BoardInput` and draws `GameEvent`s.
- **The engine is pure.** It has no SpriteKit, no SwiftUI and no clock. Randomness is injected, so every board can be reproduced from a seed.
- The scene is a plain class owned by the controller. SwiftUI re-renders don't recreate it.

---

## 3. Repository layout

```
swift-minesweeper/
├── Package.swift                      # MinesweeperKit package (iOS 18 / macOS 15)
├── Sources/
│   ├── MinesweeperEngine/
│   │   ├── Coordinate.swift
│   │   ├── Difficulty.swift           # presets + custom validation
│   │   ├── Cell.swift                 # isMine, adjacentMines, state
│   │   ├── Board.swift                # flat [Cell] storage, neighbours, mine placement
│   │   ├── Game.swift                 # state machine, reveal/flag/chord → [GameEvent]
│   │   ├── GameEvent.swift
│   │   ├── SeededRandom.swift         # SplitMix64 / Xoshiro for reproducible boards
│   │   └── Statistics.swift           # Codable stats + best-times model
│   └── MinesweeperSpriteKit/
│       ├── BoardScene.swift           # layout, camera, event application
│       ├── BoardScene+Input_iOS.swift # touches + gesture recognisers
│       ├── BoardScene+Input_macOS.swift # mouse, right/middle click, keys, scroll/magnify
│       ├── CellNode.swift
│       ├── TileTextureFactory.swift   # Core Graphics → SKTexture atlas (any scale, any theme)
│       ├── Theme.swift                # colours, number palette, light/dark
│       └── Effects.swift              # reveal cascade, explosion, win confetti
├── Tests/
│   ├── MinesweeperEngineTests/        # Swift Testing
│   └── MinesweeperSpriteKitTests/     # scene-graph smoke tests
└── App/
    ├── Minesweeper.xcodeproj          # one multiplatform target (iOS + macOS)
    └── Minesweeper/
        ├── MinesweeperApp.swift       # WindowGroup, Settings scene (macOS), .commands
        ├── GameController.swift
        ├── Views/ GameView, HeaderView, StatusButton, LEDCounter,
        │          CustomGameSheet, StatisticsView, SettingsView, PauseOverlay
        ├── Persistence/ StatsStore.swift, Settings.swift (@AppStorage keys)
        └── Resources/ Assets.xcassets (AppIcon, accent, vector icons), Sounds/
├── Design/                            # source art, not bundled: SVG masters, meshy/ (.glb, prompts)
└── CREDITS.md                         # provenance + licence for every third-party asset
```

The package sits at the repo root, so `swift test` runs the engine tests from the command line with no simulator.
The Xcode project uses folder-synchronised groups to keep `project.pbxproj` small and easy to merge. It depends on the local package.

---

## 4. Engine design (MinesweeperEngine)

```swift
public struct Coordinate: Hashable, Sendable { public var x, y: Int }

public struct Difficulty: Hashable, Codable, Sendable {
    public var width, height, mines: Int
    public static let beginner     = Difficulty(width: 9,  height: 9,  mines: 10)
    public static let intermediate = Difficulty(width: 16, height: 16, mines: 40)
    public static let expert       = Difficulty(width: 30, height: 16, mines: 99)
    public static func custom(width:height:mines:) throws(DifficultyError) -> Difficulty
}

public struct Cell: Sendable {
    public enum Mark: Sendable { case none, flag, question }
    public internal(set) var isMine = false
    public internal(set) var adjacentMines: UInt8 = 0
    public internal(set) var isRevealed = false
    public internal(set) var mark: Mark = .none
}

public enum GameState: Sendable { case ready, playing, won, lost(detonated: Coordinate) }

public enum GameEvent: Sendable {
    case revealed(waves: [[Coordinate]])   // grouped by flood-fill distance → cascade animation
    case marked(Coordinate, Cell.Mark)
    case exploded(Coordinate)
    case gameOver(won: Bool, mines: [Coordinate], wrongFlags: [Coordinate])
}

public struct Game: Sendable {
    public let difficulty: Difficulty
    public private(set) var board: Board
    public private(set) var state: GameState
    public var questionMarksEnabled: Bool
    public var minesRemaining: Int { difficulty.mines - flagCount }   // may be negative

    public init(difficulty: Difficulty, seed: UInt64? = nil)
    public mutating func reveal(_ c: Coordinate) -> [GameEvent]
    public mutating func cycleMark(_ c: Coordinate) -> [GameEvent]
    public mutating func chord(_ c: Coordinate) -> [GameEvent]
    public mutating func primaryAction(_ c: Coordinate) -> [GameEvent] // reveal or chord on a number
    public func restarted() -> Game   // same seed/layout, fresh state
}
```

Algorithms:
- **Mine placement (deferred).** On the first `reveal`, build the candidate list = all cells − (first cell + its neighbours). If there are too few candidates, leave out only the first cell. Pick with a Fisher–Yates shuffle using the seeded RNG. Then compute `adjacentMines` in one pass. Store the seed and the first-click coordinate so `restarted()` can rebuild the exact board.
- **Flood fill.** Iterative BFS with a visited bitset, so there is no recursion and no stack overflow on 50×50 boards. Each BFS layer becomes one `waves` entry.
- **Chord.** Only on a revealed number whose flagged neighbours == its number. It reveals the unflagged hidden neighbours. If a wrong flag let a mine through, that's a loss (Windows/GNOME behaviour).
- **Win check.** `revealedCount == width·height − mines`. Flags aren't needed to win.
- **Storage.** A flat `[Cell]` indexed `y * width + x`. Neighbour offsets are precomputed. The board is a value type, so it is cheap to copy for undo and tests.

---

## 5. SpriteKit board (MinesweeperSpriteKit)

- **Nodes.** One `CellNode: SKSpriteNode` per cell (2,500 at most). All textures come from **one generated atlas** so SpriteKit can batch the draw calls. Numbers are baked into textures, not drawn with `SKLabelNode`.
- **Textures.** `TileTextureFactory` builds the atlas at `cellSize × displayScale`. It rebuilds when the theme, the scale or the cell-size bucket changes, so tiles stay sharp at any zoom.
  - **Drawn in code with Core Graphics:** tile backgrounds (raised hidden, pressed, revealed), the numbers 1–8 and the cursor ring.
  - **Rasterised from vector assets** (SVG/PDF, see §5a): the flag, mine, exploded mine, wrong-flag cross and question mark. Core Graphics provides placeholders until those assets are chosen.
  - The look is a modern bevelled tile with our own palette. Number colours follow the usual "each number has a distinct colour" idea, and the palette is checked for colour-blind contrast.
- **Layout.** `scaleMode = .resizeFill`. `didChangeSize` computes `cellSize = min(fit size, max size)` with a 28 pt minimum on iOS (for touch). If the board is larger than the view at the minimum size, the `SKCameraNode` turns on pan and zoom, clamped to the board's bounds. On iPhone in portrait, Expert is shown **transposed** (16×30) so it fits. Only the view mapping changes, not the model.
- **Input mapping.** Scene point → `Coordinate` via the cell grid's frame. Pressed-cell feedback shows on touch-down or mouse-down. The action fires on touch-up or mouse-up (cancelled if you drag off the board). macOS: `mouseDown/Up`, `rightMouseDown`, `otherMouseDown`, `keyDown`, `scrollWheel`, `magnify`. iOS: gesture recognisers added in `didMove(to:)`, namely tap, long-press (0.35 s, cancels the tap), pinch and two-finger pan.
- **Animations.**
  - The reveal cascade plays each `waves[i]` after an `i × 12 ms` delay, as a scale/fade flip.
  - Explosion: an `SKEmitterNode` burst plus a camera shake.
  - Loss reveal staggers outward from the mine that went off.
  - Win: confetti emitter and a status-button bounce.
  - "Reduce Motion" turns all of these into instant changes.
- **Accessibility.** Each `CellNode` sets `isAccessibilityElement`, `accessibilityLabel` ("Row 3, column 5, 2 mines nearby" / "flagged" / "hidden") and `accessibilityFrame`. VoiceOver custom actions: Reveal, Flag, Chord. On macOS, the keyboard cursor makes the game fully playable without a mouse.

---

## 5a. Art & audio assets (CC0 / Meshy.ai, vector first)

Order of preference: **vector CC0 → vector made by us → Meshy.ai renders → raster CC0**.

| Asset | Primary source | Format | Notes |
|---|---|---|---|
| Mine, flag, question mark, wrong-flag cross | CC0 icon/game packs: Kenney.nl (all CC0), OpenGameArt filtered to CC0, Openclipart (public domain) | SVG → single-scale PDF/SVG in `Assets.xcassets` with **Preserve Vector Data** | Recolour to match the theme (template rendering or palette substitution at rasterise time) |
| Explosion, confetti particles | CC0 particle sprites (Kenney "Particle Pack") or simple shapes drawn in code | PNG (small) + `.sks` emitter files | Particles are tiny, so raster is fine here |
| Status-button faces (idle / pressing / won / lost) | CC0 emoji-style vector set (OpenMoji is CC BY-SA, so **not** usable without attribution; prefer Kenney or our own SVG) | SVG | Must not look like the Windows smiley |
| App icon | Meshy.ai: a 3D model of a stylised mine (text-to-3D, or text-to-image for a concept), rendered to a 1024 px icon; or a CC0 vector composition | PNG 1024 (Icon Composer layers for iOS 26+) | The icon is the one place where a 3D-rendered look adds value |
| Optional "3D" theme | Meshy.ai models for the mine and flag, rendered offline (Blender / Reality Composer) into sprite PNGs at @2x/@3x | PNG atlas | SpriteKit can't use meshes directly, and SceneKit-in-SpriteKit (`SK3DNode`) is legacy. Pre-render instead |
| UI chrome (toolbar, menus) | SF Symbols | system | Allowed in iOS/macOS apps; SF Symbols may **not** be used in the app icon |
| Sounds (click, flag, explosion, win) | CC0: Kenney audio packs, Freesound filtered to CC0 | `.caf` / short `.wav` | Preload with `SKAction.playSoundFileNamed` |

How vector assets reach SpriteKit: `TileTextureFactory` loads the vector image (`UIImage`/`NSImage` by name), draws it into a `UIGraphicsImageRenderer` / `NSImage` context at exactly `cellSize × scale`, tints it, and adds it to the generated atlas. Sprites stay one texture each, so batching isn't affected, and we keep resolution independence.

Licensing rules:
- Every third-party file gets a row in `CREDITS.md`: name, source URL, author, licence and date added. Add the row in the same commit as the file. CC0 doesn't require credit, but the ledger proves where each file came from.
- Only licences that don't require attribution or share-alike (CC0, public domain, Kenney) go into the bundle. CC BY and CC BY-SA assets are out unless we deliberately add an in-app credits screen.
- **Meshy.ai:** output ownership and licence depend on the account plan. Check Meshy's current terms for that plan before shipping anything generated (free-tier outputs may come with a licence that requires attribution). Generation costs credits, so each asset is confirmed before it is generated. Keep the prompt, the task id and the source model (`.glb`) in `Design/meshy/` so it can be re-rendered.
- Source files (SVG masters, `.glb`, Blender files) live in `Design/`, outside the app bundle. Only exported assets go into `Assets.xcassets`.

---

## 6. SwiftUI shell (App target)

- **`GameController`** (`@MainActor @Observable`) holds `game`, `isPaused`, `elapsed` (a `ContinuousClock` start instant plus an accumulated `Duration`, so pausing is exact), `pressedState` for the status button, and `settings`. It conforms to the scene's `BoardSceneDelegate`. It records results to `StatsStore` when a game ends.
- **`GameView`.** `HeaderView` above a `SpriteView(scene:options: [.allowsTransparency])`. The header has a seven-segment-style `LEDCounter` (drawn in SwiftUI `Canvas`, our own design), the `StatusButton` and the timer, which uses `TimelineView(.periodic(by: 1))` only while playing.
- **macOS.**
  - A `.commands` **Game** menu: New ⌘N, Restart ⌘R, Beginner ⌘1, Intermediate ⌘2, Expert ⌘3, Custom… ⌘4, Pause ⌘P, Statistics ⌘⇧S.
  - A `Settings { SettingsView() }` scene.
  - The window content size follows the board. `.windowResizability(.contentMinSize)`, and the window resizes when the difficulty changes.
- **iOS / iPadOS.** A `NavigationStack` toolbar with the difficulty `Menu`, the Reveal/Flag mode toggle, pause, stats and settings. Custom, stats and settings open as sheets. Haptics use `.sensoryFeedback` (flag = selection, explosion = error, win = success).
- **Lifecycle.** `@Environment(\.scenePhase)` and `controlActiveState` on macOS pause the game when it goes inactive.
- **Persistence.**
  - Settings use `@AppStorage`.
  - Stats are `Codable` JSON in Application Support, written through a small `StatsStore` actor.
  - The current game is saved on background (seed + first click + marks + reveals) so it can be restored. This is a stretch goal, but the model already supports it.

---

## 7. Milestones

| # | Milestone | Deliverable | Done when |
|---|---|---|---|
| M0 | Scaffolding | `Package.swift` with 2 libraries + tests. Multiplatform Xcode app target linked to the package. Optional GitHub Actions (`swift test` + `xcodebuild` for both platforms) | Empty app launches on iOS Simulator and macOS. `swift test` is green |
| M1 | Engine | Everything in §4 + Swift Testing suite | Tests listed in §8 pass |
| M2 | Static board | `TileTextureFactory` (Core Graphics placeholders + vector-asset rasterising), `CellNode`, `BoardScene` drawing a `Board`, light/dark themes. Pick the CC0 vector icon set and start `CREDITS.md` | Seeded boards render correctly at every difficulty and window size |
| M3 | Input | Platform input mapping, pressed-state feedback, controller wiring | Full game playable on Mac (mouse) and iPhone (touch), win and loss |
| M4 | Shell | Header (counter, status button, timer), menus/toolbar, difficulty switching, custom-game sheet, pause | Feature table §1 "Core" is complete apart from stats and polish |
| M5 | Results | Game-over sequences, stats store, best-times/statistics view, restart same board | Stats survive relaunch. New best time is highlighted |
| M6 | Polish | Animations and particles, zoom/pan, portrait transpose, keyboard navigation, VoiceOver, Reduce Motion, CC0 sounds, haptics, app icon (Meshy.ai render or CC0 vector) | Accessibility Inspector audit is clean. 60 fps on Expert on an older iPhone |
| M7 | Stretch | No-guess generator + hint, iCloud stats, Game Center, save/restore | Each item on its own |

M1 and M2 can be built side by side once the `Board` API from §4 is fixed.

---

## 8. Testing

**Engine (Swift Testing, `swift test`)**
- Presets have the right sizes. Custom validation rejects out-of-range values.
- The same seed + first click always gives the same layout. Different seeds give different layouts.
- The first click is never a mine, and its neighbours are mine-free when density allows. Property test over 1,000 seeds × all difficulties.
- The mine count is always exactly `difficulty.mines`. `adjacentMines` matches a brute-force recount.
- Flood fill reveals exactly the zero region + border (compared against a reference recursive implementation on random boards). The wave grouping is monotonic.
- Chord: does nothing when the flag count is wrong, reveals neighbours when it is right, loses when a flag is misplaced.
- Mark cycling with question marks on and off. Revealed cells ignore marks.
- Win when the last safe cell is revealed. Loss records the mine that went off and the wrong flags. No changes after the game ends.
- `restarted()` gives the same layout in a fresh state.
- Stats: streaks, top-10 insertion and ordering, Codable round-trip.

**SpriteKit (XCTest/Swift Testing, hosted)**: the scene builds `w·h` cell nodes. Point↔coordinate mapping round-trips, including the transposed layout. Applying events changes the right textures.

**UI (XCUITest smoke)**: launch, start Beginner, tap a cell, the timer starts, open settings and stats.

**Manual check**: run on the iOS Simulator (iPhone + iPad) and macOS. Check right-click and middle-click chording with a mouse, and trackpad pinch.

---

## 9. Open decisions

1. **Minimum OS.** The proposal is iOS 18 / macOS 15 (needed for `@Observable`, and it reaches most devices). iOS 26 / macOS 26 would allow newer-only APIs, but nothing in this plan needs them.
2. **Project generation.** Option A is a hand-maintained `.xcodeproj` with synchronised folders (no extra tools). Option B is XcodeGen / Tuist. The proposal is **A**.
3. **Visual style.** Option A is the proposed modern bevelled tiles. Option B is a flatter GNOME-like look. Both are procedural, so a theme switch can offer both later.
4. **Meshy.ai scope.** The proposal is to use Meshy for the app icon only (plus an optional 3D theme later), with flat CC0 vectors for the board. This keeps the board crisp and recolourable, and keeps credit spend small. The Meshy plan's output licence needs checking first.
