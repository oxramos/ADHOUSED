import ADHOUSEDCore

extension ADHOUSEDPreferences {
    /// Whether this home stays in step with someone else's iPhone through iCloud.
    var sharesHome: Bool {
        isAcceptedCloudShareParticipant || cloudShareURLString != nil
    }
}
