/// Which part of the Dynamic Island a view is for.
public enum LiveActivityIslandPart: Sendable {
    case compactLeading
    case compactTrailing
    /// The circle that is left while two apps share the island.
    case minimal

    // The parts of the island when it's expanded.
    case leading
    case trailing
    case center
    case bottom
}
