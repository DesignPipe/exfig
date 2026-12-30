@testable import ExFigCLI
import Foundation

/// `BatchCore` and the things around it: Figma, the disk, the exported files and a process that can stop at any time.
///
/// The batch has two configs that read one Figma file.
/// A part of the output of `themed` goes into a file that many configs share.
struct BatchWorld: Hashable {
    enum Config: String, CaseIterable {
        case plain
        case themed
    }

    struct Checkpoint: Hashable {
        var completed: Set<String>
        var failed: Set<String>
    }

    enum Phase: Hashable {
        case starting
        case exporting
        case finishing
    }

    struct Process: Hashable {
        var core: BatchCore.State
        var effects: [BatchCore.Effect]
        var phase = Phase.starting
        /// The cache that the workers read. It does not change during the batch.
        let snapshot: ExportCacheStore?
        /// The version of the Figma file at the start of this process.
        let seen: Int
        /// `--force`: the workers do not read the cache.
        let isForced: Bool
        /// Completed configs that `--resume` skips.
        let skipped: Set<String>
        /// The version of the theme attributes that wait for the shared file.
        var collected: Int?
        var isWarned = false
    }

    enum Exit: Hashable {
        case success
        case successWithWarning
        case failure
    }

    /// The current version of the Figma file: 1 or 2.
    var figma = 1
    var cache = ExportCacheStore()
    var checkpoint: Checkpoint?
    /// The version of the files that each config wrote. 0 means missing or incomplete files.
    var output: [Config: Int] = [.plain: 0, .themed: 0]
    /// The version of the theme attributes in the shared file.
    var shared = 0
    var process: Process?
    var exit: Exit?

    // Facts for the rules and the goals. The program does not know them.

    /// The version of the Figma file at the start of the batch. A resumed batch keeps the old value.
    var required = 1
    var wasKilled = false
    var didResumeSkip = false
    var didCacheSkip = false

    func exportedVersion(_ config: Config) -> Int {
        let own = output[config] ?? 0
        return config == .themed ? min(own, shared) : own
    }
}

struct BatchWalk {
    typealias Move = (label: String, node: BatchWorld)

    static let fileId = "file"
    static let cacheIsHonest = "the cache says up to date only for a complete output"
    static let checkpointIsHonest = "the checkpoint says completed only for a complete output"
    static let successIsHonest = "exit code 0 means that each config has the output of this batch"
    static let failureCanResume = "a failed batch leaves a checkpoint"
    static let resumeKeepsProgress = "a resumed batch keeps the completed configs in the checkpoint"
    static let noOldCheckpoint = "a successful batch leaves no checkpoint"

    var usesCache = true

    func walker() -> Walker<BatchWorld> {
        var goals: [(name: String, isReached: (BatchWorld) -> Bool)] = [
            ("a batch exports version 2", { $0.exit == .success && $0.required == 2 }),
            ("a batch succeeds after a kill", { $0.exit == .success && $0.wasKilled }),
            ("a resumed batch skips a completed config", { $0.exit == .success && $0.didResumeSkip }),
        ]
        if usesCache {
            goals.append(("a batch skips an unchanged config", { $0.exit == .success && $0.didCacheSkip }))
        }
        return Walker(
            moves: moves,
            rules: [
                (Self.cacheIsHonest, { world in
                    BatchWorld.Config.allCases.allSatisfy { config in
                        !isUpToDate(config, version: world.figma, in: world.cache)
                            || world.exportedVersion(config) == world.figma
                    }
                }),
                (Self.checkpointIsHonest, { world in
                    BatchWorld.Config.allCases.allSatisfy { config in
                        world.checkpoint?.completed.contains(config.rawValue) != true
                            || world.exportedVersion(config) > 0
                    }
                }),
                (Self.successIsHonest, { world in
                    world.exit != .success
                        || BatchWorld.Config.allCases.allSatisfy { world.exportedVersion($0) >= world.required }
                }),
                (Self.failureCanResume, { $0.exit != .failure || $0.checkpoint != nil }),
                (Self.resumeKeepsProgress, { world in
                    guard let process = world.process, let checkpoint = world.checkpoint else { return true }
                    return checkpoint.completed.isSuperset(of: process.skipped)
                }),
                (Self.noOldCheckpoint, { $0.exit == nil || $0.exit == .failure || $0.checkpoint == nil }),
            ],
            goals: goals,
            limit: 2_000_000
        )
    }

    func moves(_ world: BatchWorld) -> [Move] {
        var result: [Move] = []
        if let process = world.process {
            result += processMoves(world, process)
        } else {
            for (resume, force) in [(false, false), (true, false), (false, true), (true, true)] {
                guard !resume || world.checkpoint != nil else { continue }
                let label = "start" + (resume ? " --resume" : "") + (force ? " --force" : "")
                result.append((label, start(world, resume: resume, force: force)))
            }
        }
        if world.figma == 1 {
            var next = world
            next.figma = 2
            result.append(("publish version 2", next))
        }
        return result
    }

    // MARK: - Process

    private func start(_ world: BatchWorld, resume: Bool, force: Bool) -> BatchWorld {
        var next = world
        let completed = resume ? world.checkpoint?.completed ?? [] : []
        let configs = Set(BatchWorld.Config.allCases.map(\.rawValue)).subtracting(completed)
        let (core, effects) = BatchCore.update(BatchCore.State(), .started(
            configs: configs, completed: completed,
            cache: usesCache ? world.cache : nil, forgotten: force ? configs : []
        ))
        next.process = BatchWorld.Process(
            core: core, effects: effects, snapshot: core.cache, seen: world.figma,
            isForced: force, skipped: completed
        )
        next.exit = nil
        next.didResumeSkip = !completed.isEmpty
        next.didCacheSkip = false
        if !resume {
            next.required = world.figma
        }
        // A process that stops before its first effect changes nothing. Thus the first effect belongs to the start.
        return performEffect(next)
    }

    private func processMoves(_ world: BatchWorld, _ process: BatchWorld.Process) -> [Move] {
        var killed = world
        killed.process = nil
        killed.wasKilled = true
        var result: [Move] = [("kill", killed)]

        let running = process.phase == .exporting ? BatchWorld.Config.allCases.filter {
            process.core.pending.contains($0.rawValue)
                && (process.isForced || !isUpToDate($0, version: process.seen, in: process.snapshot))
        } : []
        for config in running {
            var next = killed
            next.output[config] = 0
            result.append(("kill while \(config) writes", next))
        }

        guard process.effects.isEmpty else {
            return result + [("save", performEffect(world))]
        }
        switch process.phase {
        case .starting:
            break
        case .exporting:
            for config in BatchWorld.Config.allCases where process.core.pending.contains(config.rawValue) {
                result += exportMoves(world, config, isRunning: running.contains(config))
            }
            // The last config is ready, or --fail-fast stops the batch.
            if process.core.pending.isEmpty || !process.core.failed.isEmpty {
                result += sharedFileMoves(world, process)
            }
        case .finishing:
            result.append(("exit", exit(world, process)))
        }
        return result
    }

    private func exportMoves(_ world: BatchWorld, _ config: BatchWorld.Config, isRunning: Bool) -> [Move] {
        guard isRunning else {
            var next = send(
                .exported(config: config.rawValue, records: [], needsSharedFiles: false), to: world
            )
            next.didCacheSkip = true
            return [("\(config) has no changes", next)]
        }

        var exported = world
        exported.output[config] = world.figma
        if config == .themed {
            exported.process?.collected = world.figma
        }
        let success = BatchCore.Event.exported(
            config: config.rawValue,
            records: [record(config, version: world.process?.seen ?? 0)],
            needsSharedFiles: config == .themed
        )
        var broken = world
        broken.output[config] = 0
        let failure = BatchCore.Event.failed(config: config.rawValue)
        return [
            ("export \(config)", send(success, to: exported)),
            ("\(config) fails before the write", send(failure, to: world)),
            ("\(config) fails during the write", send(failure, to: broken)),
        ]
    }

    private func sharedFileMoves(_ world: BatchWorld, _ process: BatchWorld.Process) -> [Move] {
        func finish(_ world: BatchWorld, failed: Set<String> = [], incomplete: Set<String> = []) -> BatchWorld {
            var next = send(.sharedFilesWritten(failed: failed, incomplete: incomplete), to: world)
            next = send(.finished, to: next)
            next.process?.phase = .finishing
            return next
        }
        guard let version = process.collected else { return [("no shared files", finish(world))] }

        var written = world
        written.shared = version
        var warned = world
        warned.process?.isWarned = true
        let themed: Set = [BatchWorld.Config.themed.rawValue]
        return [
            ("write the shared file", finish(written)),
            ("the shared file fails", finish(world, failed: themed)),
            ("the shared file has no marker", finish(warned, incomplete: themed)),
        ]
    }

    private func exit(_ world: BatchWorld, _ process: BatchWorld.Process) -> BatchWorld {
        var next = world
        next.process = nil
        next.exit = !process.core.isDone ? .failure : process.isWarned ? .successWithWarning : .success
        return next
    }

    // MARK: - Effects

    private func send(_ event: BatchCore.Event, to world: BatchWorld) -> BatchWorld {
        guard let process = world.process else { return world }
        var next = world
        let (core, effects) = BatchCore.update(process.core, event)
        next.process?.core = core
        next.process?.effects += effects
        return next
    }

    /// Performs the next effect, as `BatchSession` does.
    private func performEffect(_ world: BatchWorld) -> BatchWorld {
        var next = world
        if let effect = next.process?.effects.first {
            next.process?.effects.removeFirst()
            switch effect {
            case let .saveCache(cache): next.cache = cache
            case let .saveCheckpoint(completed, failed):
                next.checkpoint = BatchWorld.Checkpoint(completed: completed, failed: failed)
            case .deleteCheckpoint: next.checkpoint = nil
            }
        }
        if next.process?.phase == .starting, next.process?.effects.isEmpty == true {
            next.process?.phase = .exporting
        }
        return next
    }

    // MARK: - Cache

    private func record(_ config: BatchWorld.Config, version: Int) -> ExportRecord {
        // A fixed date keeps the number of states finite.
        let info = CachedFileInfo(version: "\(version)", lastExport: Date(timeIntervalSince1970: 0))
        return ExportRecord(
            consumer: ExportConsumer(config: config.rawValue, asset: .colors), files: [Self.fileId: info]
        )
    }

    private func isUpToDate(_ config: BatchWorld.Config, version: Int, in cache: ExportCacheStore?) -> Bool {
        cache?.isUpToDate(fileId: Self.fileId, version: "\(version)", config: config.rawValue) ?? false
    }
}
