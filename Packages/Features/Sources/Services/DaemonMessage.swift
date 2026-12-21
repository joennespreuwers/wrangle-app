import WrangleAPI

/// What a line from the daemon is about. The result of a reply is decoded later, by the call that knows its type.
struct DaemonMessage: Decodable {
    let id: UInt64?
    let method: String?
    let error: RpcError?
}

struct DaemonReply<Result: Decodable>: Decodable {
    let result: Result
}

struct DaemonNotification: Decodable {
    let params: EventEnvelope
}
