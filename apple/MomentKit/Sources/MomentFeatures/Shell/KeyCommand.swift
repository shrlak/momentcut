import Foundation
import MomentServices

/// Everything a hardware keyboard can do, on the Mac and on an iPad. The menus of the Mac show the same commands.
public enum KeyCommand: Hashable, Sendable {
    /// ⌘1 … ⌘5
    case section(AppSection)
    /// ⌘,
    case settings
    /// Space on the camera: takes the waiting shot, else starts
    case shoot
    /// Esc on the camera: stops the sequence, else leaves the camera
    case stop
    /// Return: on to the next step
    case next
    /// ← and → on the home screen and in 갤러리: the neighbour
    case previous, following
    /// ⌘Z, ⇧⌘Z
    case undo, redo
    /// ⌘S, ⌘P
    case save, print
    /// Arrows with a chosen sticker, text or photo; `far` with Shift
    case move(Direction, far: Bool)
    /// Delete
    case delete
    /// ⌘+, ⌘− and ⌘0 in 프레임 스튜디오
    case zoomIn, zoomOut, zoomToFit
    /// Option with ↑ and ↓ in 프레임 스튜디오: the chosen layer goes over or under its neighbour
    case layerUp, layerDown
    /// Esc: lets go of what is chosen, or closes the picture or window in front
    case cancel

    public enum Direction: CaseIterable, Sendable { case left, right, up, down }

    /// A step of `move` in parts of the strip's width and height, like the website. The place stays within 0…1.
    public static func step(far: Bool) -> Double { far ? 0.02 : 0.005 }
    public static func moved(_ x: Double, _ y: Double, _ direction: Direction, far: Bool) -> (x: Double, y: Double) {
        let d = step(far: far)
        func held(_ v: Double) -> Double { min(1, max(0, v)) }
        switch direction {
        case .left: return (held(x - d), y)
        case .right: return (held(x + d), y)
        case .up: return (x, held(y - d))
        case .down: return (x, held(y + d))
        }
    }

    /// A key as the views get it, without system names. "s" with command is ⌘S.
    public enum Key: Hashable, Sendable { case space, escape, enter, delete, left, right, up, down, character(Character) }

    /// What a key does in this state; nil: the key belongs to the system or to the text field.
    public static func from(_ key: Key, command: Bool = false, shift: Bool = false, option: Bool = false, in state: KeyState) -> KeyCommand? {
        let arrows: [Key: Direction] = [.left: .left, .right: .right, .up: .up, .down: .down]
        var wanted: [KeyCommand] = []
        if command {
            guard case .character(let letter) = key else { return nil }
            switch letter.lowercased() {
            case "z": wanted = [shift ? .redo : .undo]
            case "s": wanted = [.save]
            case "p": wanted = [.print]
            case ",": wanted = [.settings]
            case "0": wanted = [.zoomToFit]
            // "=" is the key of "+" without Shift.
            case "+", "=": wanted = [.zoomIn]
            case "-": wanted = [.zoomOut]
            default: if let number = Int(String(letter)), AppSection.allCases.indices.contains(number - 1) { wanted = [.section(AppSection.allCases[number - 1])] }
            }
        } else {
            switch key {
            case .space: wanted = [.shoot]
            case .escape: wanted = [.stop, .cancel]
            case .enter: wanted = [.next]
            case .delete: wanted = [.delete]
            case .left: wanted = [.move(.left, far: shift), .previous]
            case .right: wanted = [.move(.right, far: shift), .following]
            case .up, .down: wanted = option ? [key == .up ? .layerUp : .layerDown] : [.move(arrows[key]!, far: shift)]
            case .character: return nil
            }
        }
        return wanted.first(where: state.allows)
    }
}

/// Everything that decides whether a command may be used now.
public struct KeyState: Equatable, Sendable {
    public var section = AppSection.shoot
    /// The step of 촬영
    public var place = EventModeModel.Place.start
    /// The cursor stands in a text field: only commands with ⌘ that are not typing work.
    public var isTyping = false
    /// A question, sheet or full screen lies over the section.
    public var isCovered = false
    public var isShooting = false
    /// A friend's camera is connected but this device does not press the shutter, or the friend is not there yet.
    public var mayShoot = true
    /// Enough photos are chosen to go on.
    public var isComplete = false
    public var hasSelection = false
    public var canUndo = false, canRedo = false
    /// A picture is open large in 갤러리.
    public var hasOpenPhoto = false
    /// 프레임 스튜디오 is open: ⌘S saves the frame, also while its name is typed.
    public var isStudio = false
    /// 행사 모드, or a guest: no way to the other sections.
    public var isKiosk = false
    /// 완성 is showing its strip, so there is something to print.
    public var isFinished: Bool { place == .edit || place == .finish }
    public init() {}

    public func allows(_ command: KeyCommand) -> Bool {
        let shoot = section == .shoot && !isCovered
        switch command {
        case .section, .settings: return !isKiosk && !isShooting && !isCovered
        case .shoot: return shoot && place == .camera && !isTyping && mayShoot
        case .stop: return shoot && place == .camera && (isShooting || !isKiosk)
        case .next: return shoot && !isTyping && (place == .start || place == .choose && isComplete)
        case .previous, .following: return !isTyping && !hasSelection && (shoot && place == .start || section == .gallery && hasOpenPhoto)
        case .undo: return canUndo && !isTyping && !isCovered
        case .redo: return canRedo && !isTyping && !isCovered
        case .save: return isStudio ? !isCovered : shoot && isFinished && !isTyping
        // Also while a name is typed: with ⌘ these are not typing work.
        case .zoomIn, .zoomOut, .zoomToFit: return isStudio && !isCovered
        case .layerUp, .layerDown: return isStudio && hasSelection && !isTyping && !isCovered
        case .print: return shoot && isFinished && !isTyping
        case .move, .delete: return hasSelection && !isTyping && !isCovered
        case .cancel: return hasSelection || hasOpenPhoto
        }
    }
}
