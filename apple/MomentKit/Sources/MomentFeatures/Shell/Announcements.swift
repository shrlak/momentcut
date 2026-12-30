import Foundation
import MomentServices
import Observation

/// The one place for short notices and questions. The root view shows them above everything, sheets and full screens included.
@MainActor @Observable public final class Announcements: Announcer {
    public struct Notice: Identifiable, Equatable, Sendable {
        public let id: Int
        public let text: String
        /// How long it stays. The view also reads it aloud (`AccessibilityNotification.Announcement`).
        public let seconds: Double
    }
    /// The notice that shows now. A new one replaces it.
    public private(set) var notice: Notice?
    /// The question that shows now, as an alert: 취소 first, then `question.action`.
    public private(set) var question: Question?

    private var count = 0
    private var hiding: Task<Void, Never>?
    private var waiting: [(question: Question, answer: CheckedContinuation<Bool, Never>)] = []
    private let sleep: @Sendable (Double) async -> Void

    public init(sleep: @escaping @Sendable (Double) async -> Void = { try? await Task.sleep(for: .seconds($0)) }) { self.sleep = sleep }

    public func say(_ text: String) {
        guard !text.isEmpty else { return }
        count += 1
        let new = Notice(id: count, text: text, seconds: Self.seconds(text))
        notice = new
        hiding?.cancel()
        hiding = Task { [weak self, sleep] in
            await sleep(new.seconds)
            if !Task.isCancelled, self?.notice?.id == new.id { self?.notice = nil }
        }
    }
    /// The person swiped or tapped the notice away.
    public func hideNotice() { hiding?.cancel(); notice = nil }
    /// 2.3 seconds as on the website, and more for a text that takes longer to read.
    static func seconds(_ text: String) -> Double { min(6, max(2.3, 1 + Double(text.count) * 0.07)) }

    /// Several questions come one after the other; none is lost.
    public func ask(_ question: Question) async -> Bool {
        await withCheckedContinuation { answer in
            waiting.append((question, answer))
            if waiting.count == 1 { self.question = question }
        }
    }
    /// The button with `question.action` (true), 취소, Esc or a tap outside (false).
    public func answer(_ yes: Bool) {
        guard !waiting.isEmpty else { return }
        let first = waiting.removeFirst()
        question = waiting.first?.question
        first.answer.resume(returning: yes)
    }
    public static var cancel: String { L("취소") }
}
