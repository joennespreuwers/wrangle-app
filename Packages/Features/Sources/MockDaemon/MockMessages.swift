struct MockRequest: Decodable {
    let id: UInt64
    let method: String
}

struct MockParams<Params: Decodable>: Decodable {
    let params: Params
}

struct MockReply<Result: Encodable>: Encodable {
    let jsonrpc = "2.0"
    let id: UInt64
    let result: Result
}

struct MockErrorReply<Failure: Encodable>: Encodable {
    let jsonrpc = "2.0"
    let id: UInt64
    let error: Failure
}
