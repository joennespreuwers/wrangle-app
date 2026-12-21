/// How fast the pretend copies go.
public struct MockPace: Sendable {
    let steps: Int
    let step: Duration

    public init(steps: Int, step: Duration) {
        self.steps = steps
        self.step = step
    }

    /// Slow enough to look at: about 12 seconds to copy, and as long to verify.
    public static let demo = Self(steps: 120, step: .milliseconds(100))
    public static let test = Self(steps: 5, step: .milliseconds(5))
}
