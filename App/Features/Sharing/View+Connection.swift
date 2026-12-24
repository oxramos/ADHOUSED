import Network
import SwiftUI

extension View {
    /// Keeps `isOffline` up to date for as long as the view is on screen.
    func watchesConnection(isOffline: Binding<Bool>) -> some View {
        task {
            for await path in NWPathMonitor() {
                isOffline.wrappedValue = path.status == .unsatisfied
            }
        }
    }
}
