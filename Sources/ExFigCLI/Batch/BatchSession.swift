import Foundation

/// Runs `BatchCore` and performs its effects on the disk.
///
/// `send(_:)` has no suspension point, so events of parallel configs cannot interleave.
actor BatchSession {
    private(set) var state = BatchCore.State()
    private var checkpoint: BatchCheckpoint
    private let directory: URL
    private let cachePath: URL
    private let ui: TerminalUI

    init(checkpoint: BatchCheckpoint, directory: URL, cachePath: URL, ui: TerminalUI) {
        self.checkpoint = checkpoint
        self.directory = directory
        self.cachePath = cachePath
        self.ui = ui
    }

    func send(_ event: BatchCore.Event) {
        let result = BatchCore.update(state, event)
        state = result.state
        for effect in result.effects {
            perform(effect)
        }
    }

    private func perform(_ effect: BatchCore.Effect) {
        switch effect {
        case let .saveCache(cache):
            do {
                try cache.save(to: cachePath)
            } catch {
                ui.error("Failed to save cache: \(error.localizedDescription)")
            }
        case let .saveCheckpoint(completed, failed):
            checkpoint.completedConfigs = completed
            checkpoint.failedConfigs = failed
            try? checkpoint.save(to: directory)
        case .deleteCheckpoint:
            do {
                try BatchCheckpoint.delete(from: directory)
            } catch {
                let path = directory.appendingPathComponent(BatchCheckpoint.fileName).path
                ui.warning("Failed to delete checkpoint: \(error.localizedDescription). Delete manually: \(path)")
            }
        }
    }
}
