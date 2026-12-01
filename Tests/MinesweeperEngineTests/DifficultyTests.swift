import Foundation
import Testing
@testable import MinesweeperEngine

@Suite struct DifficultyTests {

    @Test func presets() {
        #expect(Difficulty.beginner.width == 9)
        #expect(Difficulty.beginner.height == 9)
        #expect(Difficulty.beginner.mines == 10)
        #expect(Difficulty.intermediate.width == 16)
        #expect(Difficulty.intermediate.height == 16)
        #expect(Difficulty.intermediate.mines == 40)
        #expect(Difficulty.expert.width == 30)
        #expect(Difficulty.expert.height == 16)
        #expect(Difficulty.expert.mines == 99)
        #expect(Difficulty.presets.allSatisfy { $0.isPreset })
    }

    @Test func customEqualToPresetIsPreset() throws {
        let same = try Difficulty.custom(width: 9, height: 9, mines: 10)
        let different = try Difficulty.custom(width: 9, height: 9, mines: 11)
        #expect(same == .beginner)
        #expect(same.isPreset)
        #expect(!different.isPreset)
    }

    @Test func customValidation() throws {
        #expect(throws: DifficultyError.widthOutOfRange(7)) {
            try Difficulty.custom(width: 7, height: 10, mines: 5)
        }
        #expect(throws: DifficultyError.widthOutOfRange(51)) {
            try Difficulty.custom(width: 51, height: 10, mines: 5)
        }
        #expect(throws: DifficultyError.heightOutOfRange(0)) {
            try Difficulty.custom(width: 10, height: 0, mines: 5)
        }
        #expect(throws: DifficultyError.minesOutOfRange(0)) {
            try Difficulty.custom(width: 10, height: 10, mines: 0)
        }
        #expect(throws: DifficultyError.minesOutOfRange(92)) {
            try Difficulty.custom(width: 10, height: 10, mines: 92)
        }
        let densest = try Difficulty.custom(width: 10, height: 10, mines: 91)
        #expect(densest.safeCellCount == 9)
        let largest = try Difficulty.custom(width: 50, height: 50, mines: 500)
        #expect(largest.cellCount == 2500)
        #expect(largest.density == 0.2)
    }

    @Test func codableRoundTrip() throws {
        let data = try JSONEncoder().encode(Difficulty.expert)
        #expect(try JSONDecoder().decode(Difficulty.self, from: data) == .expert)
    }

    @Test func decodingRejectsInvalidValues() {
        let json = Data(#"{"width":4,"height":4,"mines":2}"#.utf8)
        #expect(throws: DifficultyError.self) {
            try JSONDecoder().decode(Difficulty.self, from: json)
        }
    }
}
