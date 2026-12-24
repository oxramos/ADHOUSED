import ADHOUSEDCore
import SwiftUI

/// Everything about the timer that isn't needed all the time.
struct TimerMenu: View {
    @Binding var hidesNumbers: Bool
    let onChangeLength: (Int) -> Void
    let onPartlyDone: () -> Void
    let onStop: () -> Void

    var body: some View {
        Menu("More", systemImage: "ellipsis") {
            Menu("Change length", systemImage: "timer") {
                ForEach(ChoreMenu.timerLengths, id: \.self) { minutes in
                    Button(FocusTimerFormat.minutes(minutes)) { onChangeLength(minutes) }
                }
            }
            Button(
                hidesNumbers ? "Show the numbers" : "Hide the numbers",
                systemImage: hidesNumbers ? "eye" : "eye.slash"
            ) {
                hidesNumbers.toggle()
            }
            Button("I did some of it", systemImage: "circle.lefthalf.filled", action: onPartlyDone)
            Divider()
            Button("Stop without finishing", systemImage: "stop.circle", action: onStop)
        }
    }
}
