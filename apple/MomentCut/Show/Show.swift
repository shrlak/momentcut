/// A window or a tool that only a view knows about (a sheet, a menu page) starts open when its picture is wanted:
/// `@State private var showsAll = Show.is("frames-all")`. In the app of the App Store this is always false.
@MainActor enum Show {
    #if DEBUG
    static var current = ""
    static func `is`(_ ids: String...) -> Bool { ids.contains(current) }
    #else
    static func `is`(_ ids: String...) -> Bool { false }
    #endif
}
