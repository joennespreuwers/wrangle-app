/// Services that every module uses without passing them around.
public enum Ambient {
    @TaskLocal public static var clock: any Clock<Duration> = ContinuousClock()
}
