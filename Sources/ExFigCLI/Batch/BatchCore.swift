/// Decides what a batch run writes to the cache and to the checkpoint, and when.
///
/// This is a pure core: no files, no network, no clock, no UI.
/// `BatchSession` performs the effects. `BatchCoreWalkTests` visits each state that the core can reach.
///
/// Two rules come from it:
/// - The cache says "exported" only when the complete output of that config is on the disk.
/// - A resumed batch skips only such configs.
enum BatchCore {
    struct State: Hashable {
        /// `nil` when the version cache is off.
        var cache: ExportCacheStore?
        /// Configs that a resumed batch skips.
        var completed: Set<String> = []
        var failed: Set<String> = []
        /// Configs of this run that have no result yet.
        var pending: Set<String> = []
        /// Exported configs that still wait for the shared files, with their cache records.
        var waiting: [String: [ExportRecord]] = [:]

        /// Whether each config of the batch has a complete export.
        var isDone: Bool {
            failed.isEmpty && pending.isEmpty && waiting.isEmpty
        }
    }

    enum Event: Hashable {
        /// - Parameters:
        ///   - configs: Paths of the configs to export.
        ///   - completed: Paths of the configs that an interrupted batch exported.
        ///   - forgotten: Cache keys of the configs that a forced export replaces.
        case started(configs: Set<String>, completed: Set<String>, cache: ExportCacheStore?, forgotten: Set<String>)
        /// - Parameter needsSharedFiles: A part of the output goes into files that many configs share.
        ///   The batch writes these files after the last config.
        case exported(config: String, records: [ExportRecord], needsSharedFiles: Bool)
        case failed(config: String)
        /// The shared files are written, except for the configs in `failed` and `incomplete`.
        /// - Parameter incomplete: Configs with a problem that the user must correct, for example a missing marker.
        ///   They do not fail the batch, but the next run and `--resume` must export them again.
        case sharedFilesWritten(failed: Set<String>, incomplete: Set<String>)
        case finished
    }

    /// The runtime performs the effects in this order.
    enum Effect: Hashable {
        case saveCache(ExportCacheStore)
        case saveCheckpoint(completed: Set<String>, failed: Set<String>)
        case deleteCheckpoint
    }

    static func update(_ state: State, _ event: Event) -> (state: State, effects: [Effect]) {
        var next = state
        switch event {
        case let .started(configs, completed, cache, forgotten):
            next = State(cache: cache, completed: completed, pending: configs)
            // A forced export replaces an output that the cache calls up to date.
            // If it stops in the middle, the next run must not skip it.
            for config in forgotten {
                next.cache?.forget(config: config)
            }
            // Replace the checkpoint of an older batch now.
            // If this batch stops before its first result, `--resume` must not continue the older one.
            var effects: [Effect] = [.saveCheckpoint(completed: completed, failed: [])]
            if let forgottenCache = next.cache, forgottenCache != cache {
                effects.append(.saveCache(forgottenCache))
            }
            return (next, effects)

        case let .exported(config, records, needsSharedFiles):
            next.pending.remove(config)
            guard !needsSharedFiles else {
                next.waiting[config] = records
                return (next, [])
            }
            return complete([config: records], in: next)

        case let .failed(config):
            next.pending.remove(config)
            return fail([config], in: next)

        case let .sharedFilesWritten(failed, incomplete):
            let waiting = next.waiting
            next.waiting = [:]
            let failure = fail(failed.intersection(waiting.keys), in: next)
            let success = complete(
                waiting.filter { !failed.contains($0.key) && !incomplete.contains($0.key) }, in: failure.state
            )
            return (success.state, failure.effects + success.effects)

        case .finished:
            return (next, next.isDone ? [.deleteCheckpoint] : [])
        }
    }

    /// The cache comes first: when the process stops between the two effects,
    /// the resumed batch checks the config again and finds no changes.
    private static func complete(
        _ exports: [String: [ExportRecord]], in state: State
    ) -> (state: State, effects: [Effect]) {
        guard !exports.isEmpty else { return (state, []) }
        var next = state
        for record in exports.values.joined() {
            next.cache?.apply(record)
        }
        next.completed.formUnion(exports.keys)
        next.failed.subtract(exports.keys)

        var effects: [Effect] = [.saveCheckpoint(completed: next.completed, failed: next.failed)]
        if let cache = next.cache, cache != state.cache {
            effects.insert(.saveCache(cache), at: 0)
        }
        return (next, effects)
    }

    private static func fail(_ configs: Set<String>, in state: State) -> (state: State, effects: [Effect]) {
        guard !configs.isEmpty else { return (state, []) }
        var next = state
        next.failed.formUnion(configs)
        return (next, [.saveCheckpoint(completed: next.completed, failed: next.failed)])
    }
}
