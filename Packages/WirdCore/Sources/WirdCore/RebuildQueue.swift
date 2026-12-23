import Foundation

/// Runs rebuilds of the reminder queue one after another, skipping any a newer one replaced while it
/// waited (during rapid page turns only the latest snapshot needs a rebuild).
@MainActor
public final class RebuildQueue {
    private var revision = 0
    private var latest: Task<Void, Never>?

    public init() {}

    /// Returns once the newest rebuild asked for is done, not merely this one skipped: a prayer ticked
    /// from its reminder just after Fajr asks twice (the day turned, the tick), and iOS was told the
    /// work was over before the queue was rebuilt.
    public func run(_ rebuild: @escaping @MainActor () async -> Void) async {
        revision += 1
        let requested = revision
        let previous = latest
        latest = Task {
            await previous?.value
            guard requested == revision else { return }
            await rebuild()
        }
        while let task = latest {
            await task.value
            if task == latest { break }
        }
    }
}
