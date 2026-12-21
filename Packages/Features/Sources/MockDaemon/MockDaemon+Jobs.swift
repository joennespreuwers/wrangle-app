import Foundation
import WrangleAPI

extension MockDaemon {
    func plan(_ request: OffloadRequest) throws -> Plan {
        let roots = try roots(of: request)
        let copies = request.copies ?? 2
        let sample = MockJob(
            id: "",
            source: request.source,
            state: .preparing,
            createdUnix: 0,
            cardName: cardName(of: request),
            roots: roots
        )
        return Plan(
            source: request.source,
            roots: roots,
            files: UInt64(sample.clips.count),
            bytes: sample.totalBytes,
            mode: request.mode ?? .sourceDest,
            algos: request.hash ?? [.xxh64],
            copies: copies,
            tokens: request.tokens,
            reports: request.reports ?? [.txt, .csv, .json],
            warnings: warnings(roots: roots),
            notes: notes(copies: copies, roots: roots),
            refusal: refusal(source: request.source, roots: roots)
        )
    }

    func start(_ request: OffloadRequest) throws -> Started {
        let roots = try roots(of: request)
        let id = "mock-\(UUID().uuidString.prefix(8).lowercased())"
        var job = MockJob(
            id: id,
            source: request.source,
            state: .preparing,
            createdUnix: Int64(Date.now.timeIntervalSince1970),
            cardName: cardName(of: request),
            roots: roots
        )
        job.requiredCopies = Int(request.copies ?? 2)
        job.mode = request.mode ?? .sourceDest

        let newJob = job
        try world.withLock { world in
            guard !world.jobs.contains(where: { $0.detail.source == request.source && $0.isRunning }) else {
                throw RpcError(code: -32_004, message: "\(request.source) is already in an active job")
            }

            world.jobs.insert(newJob, at: 0)
        }
        run(id, isResumed: false)
        return Started(jobId: id)
    }

    func pause(_ id: String) throws -> Empty {
        guard try job(id).isRunning else {
            throw RpcError(code: -32_002, message: "job \(id) is not running")
        }

        update(id, { $0.command = .pause })
        enter(id, .pausing)
        return Empty()
    }

    func resume(_ params: ResumeParams) throws -> Started {
        let job = try job(params.jobId)
        guard !job.isRunning else {
            throw RpcError(code: -32_004, message: "job \(params.jobId) is already running")
        }
        guard job.detail.state != .cancelled, job.detail.report?.outcome != .verified else {
            throw RpcError(code: -32_005, message: "job \(params.jobId) can't be resumed")
        }

        update(params.jobId) { job in
            job.command = nil
            if let source = params.source {
                job.detail.source = source
            }
            for moved in params.movedDestinations ?? [] where job.roots.indices.contains(Int(moved.destination)) {
                job.roots[Int(moved.destination)] = "\(moved.path)/\(job.cardName)"
            }
        }
        run(params.jobId, isResumed: true)
        return Started(jobId: params.jobId)
    }

    func cancel(_ id: String) throws -> Empty {
        let job = try job(id)
        if job.isRunning {
            update(id, { $0.command = .cancel })
        } else if job.detail.state == .paused {
            finish(
                id,
                state: .cancelled,
                outcome: .cancelled,
                lost: []
            )
        } else {
            throw RpcError(code: -32_002, message: "job \(id) already finished")
        }
        return Empty()
    }
}

// MARK: - Requests

extension MockDaemon {
    func cardName(of request: OffloadRequest) -> String {
        request.cardName ?? URL(filePath: request.source).lastPathComponent
    }

    func roots(of request: OffloadRequest) throws -> [String] {
        let preset: Preset? = switch request.preset {
        case let .name(name):
            try self.preset(named: name)

        case let .inline(preset):
            preset

        case .none, .unrecognized:
            nil
        }

        let destinations = (preset?.destinations ?? []) + request.destinations
        guard !destinations.isEmpty else {
            throw RpcError(code: -32_002, message: "no destination")
        }

        let tokens = (preset?.tokens ?? [:]).merging(request.tokens, uniquingKeysWith: { $1 })
        let folder = (request.path ?? preset?.path).map({ expand($0, tokens: tokens) })
        return destinations.map { destination in
            let base = switch destination {
            case let .path(path):
                path

            case let .volume(volume):
                ["/Volumes/\(volume.volume ?? "")", volume.path].compactMap(\.self).joined(separator: "/")
            }
            return [base, folder, cardName(of: request)].compactMap(\.self).joined(separator: "/")
        }
    }

    /// Good enough for a demo: the real rules are in `wrangle-core`.
    func expand(_ template: String, tokens: [String: String]) -> String {
        template.replacing(/\{(\w+)(?::[^}]*)?\}/) { match in
            let name = String(match.output.1)
            return tokens[name] ?? (name == "date" ? "20261221" : name)
        }
    }

    func warnings(roots: [String]) -> [Warning] {
        let volumes = world.withLock({ world in roots.compactMap({ world.volume(holding: $0)?.mount }) })
        let shared = Dictionary(grouping: volumes, by: \.self).filter({ $0.value.count > 1 }).keys.sorted()
        return shared.isEmpty ? [] : [.sameDevice(WarningSameDevice(destinations: shared))]
    }

    func notes(copies: UInt32, roots: [String]) -> [String] {
        guard copies > roots.count else {
            return []
        }

        return [
            """
            \(copies) copies are needed but there are only \(roots.count) destination(s): the card will not be SAFE TO \
            FORMAT
            """
        ]
    }

    func refusal(source: String, roots: [String]) -> Refusal? {
        if let nested = roots.first(where: { $0.hasPrefix(source + "/") }) {
            return Refusal(kind: "nested", message: "\(nested) is inside the source")
        }

        let missing = world.withLock({ world in roots.first(where: { world.volume(holding: $0) == nil }) })
        return missing.map({ Refusal(kind: "destination_missing", message: "\($0) does not exist") })
    }
}
