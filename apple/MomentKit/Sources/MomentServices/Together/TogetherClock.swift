import Foundation

/// The time as the connection code sees it. The app uses the real one, tests move it by hand.
public struct TogetherClock: Sendable {
    public var now: @Sendable () -> Date
    /// Waits; throws `CancellationError` when the task is cancelled.
    public var sleep: @Sendable (_ seconds: Double) async throws -> Void
    public init(now: @escaping @Sendable () -> Date, sleep: @escaping @Sendable (Double) async throws -> Void) { self.now = now; self.sleep = sleep }
    public static let real = TogetherClock(now: { Date() }, sleep: { try await Task.sleep(nanoseconds: UInt64(max(0, $0) * 1_000_000_000)) })
}

/// A clock for tests: time stands still until `advance` moves it.
public final class ManualClock: @unchecked Sendable {
    private struct Sleeper { let id: Int; let until: Date; let wake: CheckedContinuation<Void, any Error> }
    private let lock = NSLock()
    private var time = Date(timeIntervalSince1970: 1_790_000_000)
    private var sleepers: [Sleeper] = []
    private var cancelled: Set<Int> = []
    private var count = 0
    public init() {}

    public var now: Date { lock.withLock { time } }
    /// How many waits are open.
    public var waiting: Int { lock.withLock { sleepers.count } }
    public var clock: TogetherClock { TogetherClock(now: { self.now }, sleep: { try await self.sleep($0) }) }

    private func sleep(_ seconds: Double) async throws {
        let id = lock.withLock { count += 1; return count }
        try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { (wake: CheckedContinuation<Void, any Error>) in
                let gone = lock.withLock { () -> Bool in
                    if cancelled.remove(id) != nil { return true }
                    sleepers.append(Sleeper(id: id, until: time.addingTimeInterval(seconds), wake: wake))
                    return false
                }
                if gone { wake.resume(throwing: CancellationError()) }
            }
        } onCancel: {
            let found = lock.withLock { () -> Sleeper? in
                guard let i = sleepers.firstIndex(where: { $0.id == id }) else { cancelled.insert(id); return nil }
                return sleepers.remove(at: i)
            }
            found?.wake.resume(throwing: CancellationError())
        }
    }

    /// Moves the time in steps to each wait that ends on the way, and lets the woken tasks run in between.
    public func advance(_ seconds: Double) async {
        await Self.settle()
        let end = now.addingTimeInterval(seconds)
        while true {
            let due = lock.withLock { () -> Sleeper? in
                guard let i = sleepers.indices.min(by: { (sleepers[$0].until, sleepers[$0].id) < (sleepers[$1].until, sleepers[$1].id) }), sleepers[i].until <= end else { return nil }
                time = max(time, sleepers[i].until)
                return sleepers.remove(at: i)
            }
            guard let due else { break }
            due.wake.resume()
            await Self.settle()
        }
        lock.withLock { time = end }
        await Self.settle()
    }
    /// Lets every task that can run do its work. It counts steps, not time: each step waits its turn on the main actor and in the background, so
    /// work that goes to and fro between the two gets on by one step each time, however long other tests hold the main actor.
    public static func settle() async {
        for i in 0..<60 {
            await MainActor.run {}
            await Task.detached {}.value
            await Task.yield()
            if i % 20 == 0 { try? await Task.sleep(nanoseconds: 500_000) }
        }
    }
}
