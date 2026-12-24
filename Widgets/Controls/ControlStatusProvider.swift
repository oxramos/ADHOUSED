import ADHOUSEDCore
import WidgetKit

/// Reads the home for the controls that show something about it.
struct ControlStatusProvider: ControlValueProvider {
    var previewValue: WidgetControlStatus { .preview }

    func currentValue() async throws -> WidgetControlStatus {
        try await WidgetControlStatus.current()
    }
}
