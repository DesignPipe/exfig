/// Runs PKL evaluations one at a time.
///
/// pkl-swift reads the output of `pkl server` with a blocking call on a thread of the Swift concurrency pool.
/// The pool has one thread for each core.
/// When all threads wait for `pkl`, no thread can answer the requests of `pkl`, and the process stops forever.
actor EvaluationQueue {
    static let shared = EvaluationQueue()

    private var isBusy = false
    private var waiting: [CheckedContinuation<Void, Never>] = []

    nonisolated func run<T: Sendable>(_ evaluation: () async throws -> T) async rethrows -> T {
        await enter()
        do {
            let result = try await evaluation()
            await leave()
            return result
        } catch {
            await leave()
            throw error
        }
    }

    private func enter() async {
        guard isBusy else {
            isBusy = true
            return
        }
        await withCheckedContinuation { waiting.append($0) }
    }

    private func leave() {
        if waiting.isEmpty {
            isBusy = false
        } else {
            waiting.removeFirst().resume()
        }
    }
}
