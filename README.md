# swift-minesweeper
Minesweeper Game in Swift

A Minesweeper for iPhone, iPad and Mac, built with SwiftUI and SpriteKit. See [PLAN.md](PLAN.md) for the design.

## Building

- `swift test` runs the game logic and board tests without a simulator.
- Open `App/Minesweeper.xcodeproj` and run the **Minesweeper** scheme on an iOS simulator or "My Mac".

## iCloud and Game Center setup

The app is ready for both. They need capabilities on your Apple developer team, and Game Center also needs leaderboards in App Store Connect. Until these are set up, the app still runs: statistics stay on the device and Game Center sign-in fails quietly.

1. In Xcode, select the **Minesweeper** target, then **Signing & Capabilities**, and choose your team.
2. Check that the target shows the **iCloud** capability with **Key-value storage** ticked, and the **Game Center** capability. Both come from `App/Minesweeper.entitlements`, so Xcode registers them on the App ID when it signs.
3. In App Store Connect, create the app with bundle ID `com.colemancda.Minesweeper`. Then add three leaderboards under **Game Center**:

   | Leaderboard ID | Name | Score format | Sort |
   |---|---|---|---|
   | `com.colemancda.Minesweeper.beginner` | Beginner | Elapsed Time – To the Hundredth of a Second | Low to high |
   | `com.colemancda.Minesweeper.intermediate` | Intermediate | Elapsed Time – To the Hundredth of a Second | Low to high |
   | `com.colemancda.Minesweeper.expert` | Expert | Elapsed Time – To the Hundredth of a Second | Low to high |

Statistics sync uses the iCloud key-value store. Each device writes only its own results, and the app combines them: games are added up, best times are merged, and the current streak comes from the device that played last. Winning times are posted only for the three presets, and not for replayed boards or games where a hint was used.

Both can be turned off in Settings under **Online**.
