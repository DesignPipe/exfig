/// Visits each node that the moves can reach, the nearest nodes first.
/// Thus the first violation has the shortest trace.
struct Walker<Node: Hashable> {
    struct Report {
        var nodes = 0
        var depth = 0
        /// The rule that failed, or nil.
        var rule: String?
        /// The labels of the moves from the start to the violation.
        var trace: [String] = []
        /// The node after each move of the trace.
        var path: [Node] = []
        /// The goals that no node reached. A rule about a thing that never happens proves nothing.
        var missedGoals: [String] = []
        /// false when the walk stopped at the limit. Then "no violation" is not a result.
        var isComplete = false
    }

    var moves: (Node) -> [(label: String, node: Node)]
    var rules: [(name: String, holds: (Node) -> Bool)]
    var goals: [(name: String, isReached: (Node) -> Bool)] = []
    var limit = 100_000

    init(
        moves: @escaping (Node) -> [(label: String, node: Node)],
        rules: [(name: String, holds: (Node) -> Bool)],
        goals: [(name: String, isReached: (Node) -> Bool)] = [],
        limit: Int = 100_000
    ) {
        self.moves = moves
        self.rules = rules
        self.goals = goals
        self.limit = limit
    }

    func walk(from start: Node) -> Report {
        var report = Report()
        var nodes = [start]
        var seen: Set = [start]
        var origin: [(parent: Int, label: String)?] = [nil]
        var depths = [0]
        var open = goals

        func check(_ index: Int) -> Bool {
            let node = nodes[index]
            open.removeAll { $0.isReached(node) }
            report.nodes = nodes.count
            report.depth = max(report.depth, depths[index])
            report.missedGoals = open.map(\.name)
            guard let broken = rules.first(where: { !$0.holds(node) }) else { return true }
            report.rule = broken.name
            var current = index
            while let step = origin[current] {
                report.trace.insert(step.label, at: 0)
                report.path.insert(nodes[current], at: 0)
                current = step.parent
            }
            return false
        }

        guard check(0) else { return report }
        var next = 0
        while next < nodes.count {
            for move in moves(nodes[next]) where seen.insert(move.node).inserted {
                guard nodes.count < limit else { return report }
                nodes.append(move.node)
                origin.append((next, move.label))
                depths.append(depths[next] + 1)
                guard check(nodes.count - 1) else { return report }
            }
            next += 1
        }
        report.isComplete = true
        return report
    }
}
