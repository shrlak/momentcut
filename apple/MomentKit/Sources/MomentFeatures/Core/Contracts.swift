import Foundation
import MomentEngine
import MomentServices
import Observation

// What every part of the function code shares. A screen gets one model (an @Observable class), reads its properties and calls its
// functions; a model never knows which views exist. Everything that needs the device comes in through a protocol, so that tests and
// Xcode previews can use a stand-in.

/// Features that need a plan. The names are the server's and the website's.
public enum Feature: String, Codable, CaseIterable, Sendable {
    case nomark, frames, stickers, studio, event, gallery, duo, relay, remote, album
}

/// Knows what the person's plan opens.
@MainActor public protocol PlanGate: AnyObject {
    func isOpen(_ feature: Feature) -> Bool
    /// True when the feature is open. Otherwise shows the plans and answers whether it is open afterwards.
    func require(_ feature: Feature) async -> Bool
}

/// A question before something that cannot be undone.
public struct Question: Identifiable, Equatable, Sendable {
    public let id = UUID()
    public var title: String
    public var message: String
    /// Text of the button that does it, a verb: "모두 지우기".
    public var action: String
    public var destructive: Bool
    public init(_ title: String, message: String = "", action: String, destructive: Bool = true) {
        self.title = title; self.message = message; self.action = action; self.destructive = destructive
    }
    public static func == (a: Question, b: Question) -> Bool { a.id == b.id }
}

/// Short notices and questions. The app shows them in one place, on every screen the same.
@MainActor public protocol Announcer: AnyObject {
    /// A short notice that goes away by itself.
    func say(_ text: String)
    /// Asks and waits for the answer.
    func ask(_ question: Question) async -> Bool
}

/// Reads, writes and scales pictures.
public protocol ImageTools: Sendable {
    func decode(_ data: Data) -> (any CanvasImage)?
    func jpeg(_ image: any CanvasImage, quality: Double) -> Data?
    func png(_ image: any CanvasImage) -> Data?
    /// The same picture, at most `side` pixels wide and high.
    func fitted(_ image: any CanvasImage, side: Int) -> any CanvasImage
    func pixels(_ image: any CanvasImage) -> PixelData
    func image(_ pixels: PixelData) -> any CanvasImage
}

/// Loading, empty, ready or failed: every list and page that waits for something has one of these.
public enum Loadable<Value> {
    case loading
    case ready(Value)
    /// Text for the person; `offline` offers "다시 시도".
    case failed(String, offline: Bool)
    public var value: Value? { if case .ready(let v) = self { v } else { nil } }
    public var isLoading: Bool { if case .loading = self { true } else { false } }
}

/// One photo taken.
public struct Shot: Identifiable {
    public let id: UUID
    /// 4:3, at most 1600 pixels wide, already mirrored when "거울처럼 보기" is on.
    public var image: any CanvasImage
    public var takenAt: Date
    /// The short clip around the shot (움직이는 네컷).
    public var clip: URL?
    public init(id: UUID = UUID(), image: any CanvasImage, takenAt: Date = Date(), clip: URL? = nil) {
        self.id = id; self.image = image; self.takenAt = takenAt; self.clip = clip
    }
}
