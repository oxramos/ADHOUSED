import ADHOUSEDCore

/// Settings that the views read by themselves while they are drawn, like the icon style.
@MainActor
enum LiveActivitySettings {
    /// Call before drawing, because the extension can keep running while something changes in the app.
    static func refresh() {
        ADHOUSEDPreferences.shared.reloadFromSharedDefaults()
        ADHOUSEDFontRegistry.registerFontsIfNeeded()
    }
}
