import Foundation
import MomentEngine
import MomentServices
import Observation

/// 날짜·날씨 도장: a round stamp with the day, the city and the weather on the finished strip. 꾸미기 › 글자 and 설정 › 사진과 저장 use this one model.
@MainActor @Observable public final class StampModel {
    public enum Search: Equatable, Sendable {
        /// Not asked in this visit
        case none
        case findingPlace, asking
        case found(PlaceWeather)
        /// With the reason; `isDenied`: the permission is off, so the app's settings help.
        case failed(String, isDenied: Bool)
    }
    public private(set) var settings: StampSettings { didSet { if settings != oldValue { store.store(settings, StampSettings.key); onChange() } } }
    public private(set) var search = Search.none
    /// The last answer; it stays usable when a later search fails.
    private var found: PlaceWeather?
    @ObservationIgnored var onChange: () -> Void = {}
    @ObservationIgnored private let store: any KeyValueStore
    @ObservationIgnored private let service: StampWeatherService
    @ObservationIgnored private let location: any LocationDevice
    @ObservationIgnored private let system: any SystemDevice
    @ObservationIgnored private let now: () -> Date

    public init(store: any KeyValueStore, service: StampWeatherService, location: any LocationDevice, system: any SystemDevice, now: @escaping () -> Date = Date.init) {
        self.store = store; self.service = service; self.location = location; self.system = system; self.now = now
        settings = store.value(StampSettings.self, StampSettings.key) ?? StampSettings()
    }

    /// The switch 날짜·날씨 도장. It stays on for the next shoot.
    public var isOn: Bool { get { settings.on } set { settings.on = newValue } }
    /// What the row in 설정 says: "켬" with what is on it, or "끔"
    public var summary: String {
        guard isOn else { return L("끔") }
        let parts = [showsDate ? L("날짜") : nil, showsCity ? L("도시") : nil, showsWeather ? L("날씨") : nil].compactMap { $0 }
        return parts.isEmpty ? L("켬") : parts.joined(separator: ", ")
    }
    /// 날짜 · 도시 · 날씨 (with the temperature)
    public var showsDate: Bool { get { settings.showsDate } set { settings.showsDate = newValue } }
    public var showsCity: Bool { get { settings.showsCity } set { settings.showsCity = newValue } }
    public var showsWeather: Bool { get { settings.showsWeather } set { settings.showsWeather = newValue } }
    /// 직접 입력 or 내 위치로. Changing it asks for nothing yet, and both keep their values.
    public var usesPlace: Bool { get { settings.fromPlace } set { settings.fromPlace = newValue } }

    // MARK: typed by hand

    /// At most 20 characters. "직접 입력하면 아무 데도 보내지 않아요."
    public var city: String { get { settings.typed.city } set { settings.typed.city = DateStamp.cleanCity(newValue) } }
    public static let skies = Sky.allCases
    public static func name(_ sky: Sky?) -> String { sky.map { L($0.name) } ?? L("없음") }
    public var sky: Sky? { get { settings.typed.sky } set { settings.typed.sky = newValue } }
    /// Whole degrees from -60 to 60, nil for none.
    public var temperature: Int? { get { settings.typed.temperature } set { settings.typed.temperature = newValue.map { min(60, max(-60, $0)) } } }
    /// For a text field: takes "3", "-3" and "3.6"; anything else leaves no temperature.
    public func setTemperature(_ text: String) { temperature = Double(text.trimmingCharacters(in: .whitespaces)).flatMap { $0.isFinite ? Int(min(60, max(-60, ($0 + 0.5).rounded(.down)))) : nil } }

    // MARK: place of the stamp

    public static let places = DateStamp.Place.allCases
    public static func name(_ place: DateStamp.Place) -> String { L(place.name) }
    /// 자동 keeps away from the logo and the message's QR code.
    public var place: DateStamp.Place { get { settings.place } set { settings.place = newValue } }

    // MARK: from the place

    /// 위치로 가져오기. Asks for the place only when the person taps this.
    public func locate() async {
        guard search != .findingPlace, search != .asking else { return }
        search = .findingPlace
        let place: (latitude: Double, longitude: Double)
        do { place = try await location.place() } catch {
            search = error == .denied ? .failed(L("위치 권한이 꺼져 있어요. 설정에서 켜거나 직접 입력해 주세요."), isDenied: true) : .failed(L("위치를 찾지 못했어요. 직접 입력해 주세요."), isDenied: false)
            return
        }
        search = .asking
        guard let answer = await service.look(latitude: place.latitude, longitude: place.longitude, language: Localizer.shared.language.printed, now: now()) else {
            search = .failed(L("날씨를 가져오지 못했어요. 잠시 뒤 다시 하거나 직접 입력해 주세요."), isDenied: false)
            return
        }
        found = answer
        search = .found(answer)
        onChange()
    }
    public func openSettings() { system.openAppSettings() }
    public var isSearching: Bool { search == .findingPlace || search == .asking }
    /// "서울 · 맑음 · 3°C (14:05에 가져왔어요)"
    public var searchText: String {
        switch search {
        case .none: return L("아직 가져오지 않았어요.")
        case .findingPlace: return L("위치를 확인하는 중이에요…")
        case .asking: return L("날씨와 도시를 가져오는 중이에요…")
        case .failed(let text, _): return text
        case .found(let what):
            let parts = [what.city, what.sky.map { Self.name($0) } ?? "", what.temperature.map { "\($0)°C" } ?? ""].filter { !$0.isEmpty }
            let time = Calendar.current.dateComponents([.hour, .minute], from: what.at ?? now())
            return L("{0} ({1}에 가져왔어요)", parts.isEmpty ? L("정보 없음") : parts.joined(separator: " · "), "\(time.hour ?? 0):\(String(format: "%02d", time.minute ?? 0))")
        }
    }
    /// Has to be readable before the first use.
    public var privacyText: String { L("누르면 위치를 물어봐요. 위치는 약 1km 단위로 줄여서 날씨는 MET Norway에, 도시 이름은 BigDataCloud에 보내요. 위치는 저장하지 않아요.") }
    public var typedText: String { L("직접 입력하면 아무 데도 보내지 않아요.") }
    /// Must stay visible with values from the place; the licence asks for it.
    public var creditText: String { L("날씨 정보: Based on data from MET Norway (CC BY 4.0) · 도시 이름: BigDataCloud") }

    // MARK: drawing

    /// nil: nothing is printed.
    func stamp(day: Date) -> DateStamp? {
        guard isOn else { return nil }
        let stamp = settings.stamp(day: day, found: found)
        return stamp.isEmpty ? nil : stamp
    }
    /// The stamp on its own, also while it is off: transparent, `side` pixels wide, in the ink of this frame.
    public func preview(for frame: FrameConfig, day: Date? = nil, side: Double = 240) -> any CanvasImage {
        let canvas = Engine.makeCanvas(Int(side), Int(side))
        let L = getLayout(frame.layout, frame), layer = StampLayer(Self.shown(settings.stamp(day: day ?? now(), found: found)))
        // The layer draws at its place on a strip; this moves that place into the middle of the canvas.
        let probe = PlaceProbe(L, frame, layer.stamp.place)
        let k = side / probe.width * 0.94
        canvas.setTransform(k, 0, 0, k, side / 2 - probe.x * k, side / 2 - probe.y * k)
        layer.draw(canvas, L, frame, scale: k, stage: .compose)
        return canvas
    }
    private static func shown(_ stamp: DateStamp) -> DateStamp { var s = stamp; s.place = .bottomRight; return s }
    /// Middle and width of a stamp at the bottom right, the same sum as in the engine (js/stamp.js `place`).
    private struct PlaceProbe {
        let x: Double, y: Double, width: Double
        init(_ L: StripLayout, _ frame: FrameConfig, _ place: DateStamp.Place) {
            let side = (L.W - L.W * 0.62) / 2
            width = max(40 * L.k, min(L.footer.h * 0.8, side * 0.8, 110 * L.k))
            x = L.W - min(side / 2, width / 2 + 16 * L.k); y = L.footer.y + L.footer.h / 2 - 2 * L.k
        }
    }
}
