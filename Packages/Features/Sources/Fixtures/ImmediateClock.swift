#if DEBUG
/// A clock that doesn't wait, for `Ambient.$clock` in tests.
public struct ImmediateClock: Clock {
    public var now: ContinuousClock.Instant {
        ContinuousClock.now
    }

    public var minimumResolution: Duration {
        .zero
    }

    public init() {}

    public func sleep(until _: ContinuousClock.Instant, tolerance _: Duration?) async throws {
        try Task.checkCancellation()
        await Task.yield()
    }
}
#endif
