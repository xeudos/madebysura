import SwiftUI

@main
struct IntervalApp: App {
    @StateObject private var store = WorkoutStore()
    @ViewBuilder private var root: some View {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("--session-ui-test") {
            SessionScreen(workout: Workout(name: "Sporten", loop: [TimerBlock(.work, 60), TimerBlock(.rest, 30)], rounds: 3),
                          cue: .off, countdownSeconds: 3, haptics: false, awake: false)
        } else { ContentView() }
        #else
        ContentView()
        #endif
    }
    var body: some Scene {
        WindowGroup {
            root
                .environmentObject(store)
                .preferredColorScheme(store.appearance.colorScheme)
                .tint(Theme.accent)
        }
    }
}
