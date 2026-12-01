import SwiftUI

/// Covers the board while the game is paused, so it can't be studied with the clock stopped.
struct PauseOverlay: View {

    let background: Color

    let resume: () -> Void

    var body: some View {
        ZStack {
            Rectangle()
                .fill(background)
            VStack(spacing: 16) {
                Image(systemName: "pause.circle")
                    .font(.system(size: 56, weight: .light))
                    .foregroundStyle(.secondary)
                Text("Paused")
                    .font(.title2.bold())
                Button("Resume", action: resume)
                    .buttonStyle(.borderedProminent)
                    .keyboardShortcut(.defaultAction)
            }
        }
        .accessibilityElement(children: .contain)
    }
}
