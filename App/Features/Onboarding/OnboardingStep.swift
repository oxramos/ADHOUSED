/// Everything onboarding asks, in order, and the way out for people who were invited to a home that exists already.
enum OnboardingStep: String, Codable {
    case welcome, people, chores, reminders, look, invited

    /// The ones that count as progress.
    static let questions: [OnboardingStep] = [.welcome, .people, .chores, .reminders, .look]
}
