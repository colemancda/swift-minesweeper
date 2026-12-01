import MinesweeperEngine
import SwiftUI

/// Chooses the size and mine count for a custom game. The last values are remembered.
struct CustomGameSheet: View {

    let start: (Difficulty) -> Void

    @Environment(\.dismiss) private var dismiss

    @AppStorage(SettingsKey.customWidth) private var width = 20

    @AppStorage(SettingsKey.customHeight) private var height = 20

    @AppStorage(SettingsKey.customMines) private var mines = 60

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Stepper(value: $width, in: Difficulty.widthRange) {
                        LabeledContent("Width", value: "\(width)")
                    }
                    Stepper(value: $height, in: Difficulty.heightRange) {
                        LabeledContent("Height", value: "\(height)")
                    }
                    Stepper(value: $mines, in: minesRange, step: 1) {
                        LabeledContent("Mines", value: "\(clampedMines)")
                    }
                } footer: {
                    Text("\(Int((density * 100).rounded()))% of cells are mines.")
                }
            }
            .formStyle(.grouped)
            .navigationTitle("Custom Game")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Start") {
                        if let difficulty = try? Difficulty.custom(width: width, height: height, mines: clampedMines) {
                            start(difficulty)
                        }
                        dismiss()
                    }
                }
            }
        }
        #if os(macOS)
        .frame(minWidth: 340, minHeight: 260)
        #endif
        .onChange(of: minesRange) {
            mines = clampedMines
        }
    }

    private var minesRange: ClosedRange<Int> {
        Difficulty.minesRange(width: width, height: height)
    }

    private var clampedMines: Int {
        min(max(mines, minesRange.lowerBound), minesRange.upperBound)
    }

    private var density: Double {
        Double(clampedMines) / Double(width * height)
    }
}

#Preview {
    CustomGameSheet { _ in }
}
