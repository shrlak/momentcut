import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
import MomentEngine

/// City and weather of the 날짜·날씨 도장.
public struct PlaceWeather: Codable, Equatable, Sendable {
    /// At most 20 characters; empty when it is not known.
    public var city = ""
    public var sky: Sky?
    /// Whole degrees Celsius
    public var temperature: Int?
    /// When it was fetched
    public var at: Date?
    public init(city: String = "", sky: Sky? = nil, temperature: Int? = nil, at: Date? = nil) {
        self.city = DateStamp.cleanCity(city); self.sky = sky; self.temperature = temperature; self.at = at
    }
}

/// What the person chose for the stamp. One value for the whole app: 꾸미기 › 글자 and 설정 › 사진과 저장 show the same.
/// Not part of a frame, so it never leaves the device with one.
public struct StampSettings: Codable, Equatable, Sendable {
    public static let key = "momentcut:stamp:v1", temperatures = -60...60
    public var on = false
    /// "내 위치로"; otherwise typed by hand
    public var fromPlace = false
    /// Typed by hand. Values from the place are kept apart and only as long as the app runs.
    public var typed = PlaceWeather()
    public var place = DateStamp.Place.auto
    public var showsDate = true, showsCity = true, showsWeather = true
    public init() {}

    // A missing or unknown value keeps its default.
    private enum Keys: String, CodingKey { case on, fromPlace, typed, place, showsDate, showsCity, showsWeather }
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: Keys.self)
        func get<T: Decodable>(_ k: Keys, _ into: inout T) { if let v = try? c.decode(T.self, forKey: k) { into = v } }
        get(.on, &on); get(.fromPlace, &fromPlace); get(.typed, &typed); get(.place, &place); get(.showsDate, &showsDate); get(.showsCity, &showsCity); get(.showsWeather, &showsWeather)
        typed = PlaceWeather(city: typed.city, sky: typed.sky, temperature: typed.temperature.map { min(60, max(-60, $0)) })
    }
    /// The stamp for a photo of this day; empty parts are left out.
    public func stamp(day: Date, found: PlaceWeather?) -> DateStamp {
        let what = fromPlace ? found ?? PlaceWeather() : typed
        return DateStamp(date: showsDate ? stampDate(day) : "", city: showsCity ? what.city : "", sky: showsWeather ? what.sky : nil, temperature: showsWeather ? what.temperature : nil, place: place)
    }
}

/// Asks the same two public services as the website (js/stamp.js) for the weather and the city's name. Nothing about the person is sent: the
/// place is rounded to about one kilometre, and there is no login, no cookie and no id.
public struct StampWeatherService: Sendable {
    static let timeout: TimeInterval = 9
    private let transport: any HTTPTransport
    public init(transport: any HTTPTransport) { self.transport = transport }

    /// nil when neither of the two answered. One of them is enough.
    public func look(latitude: Double, longitude: Double, language: AppLanguage = .ko, now: Date = Date()) async -> PlaceWeather? {
        let lat = Self.rounded(latitude), lon = Self.rounded(longitude)
        async let weather = weather(lat, lon)
        async let city = city(lat, lon, language)
        let (w, c) = await (weather, city)
        guard w != nil || !c.isEmpty else { return nil }
        return PlaceWeather(city: c, sky: w?.sky, temperature: w?.temperature, at: now)
    }

    /// "37.57": two decimals, about one kilometre
    static func rounded(_ v: Double) -> String {
        let r = (v * 100 + 0.5).rounded(.down) / 100
        return r == r.rounded() ? String(Int(r)) : "\(r)"
    }
    private func get<T: Decodable>(_ address: String, _ type: T.Type) async -> T? {
        guard let url = URL(string: address) else { return nil }
        var request = URLRequest(url: url, timeoutInterval: Self.timeout)
        // MET Norway refuses apps that do not say who they are.
        request.setValue("MomentCut (\(AppConfig.website.absoluteString))", forHTTPHeaderField: "User-Agent")
        request.httpShouldHandleCookies = false
        guard let (data, response) = try? await transport.send(request), (200..<300).contains(response.statusCode) else { return nil }
        return try? JSONDecoder().decode(type, from: data)
    }

    private struct Forecast: Decodable {
        struct Properties: Decodable { var timeseries: [Moment] }
        struct Moment: Decodable { var data: Values }
        struct Values: Decodable { var instant: Instant?; var next_1_hours: Hours?; var next_6_hours: Hours? }
        struct Instant: Decodable { var details: Details? }
        struct Details: Decodable { var air_temperature: Double? }
        struct Hours: Decodable { var summary: Summary? }
        struct Summary: Decodable { var symbol_code: String? }
        var properties: Properties
    }
    private func weather(_ lat: String, _ lon: String) async -> (sky: Sky?, temperature: Int?)? {
        guard let now = await get("https://api.met.no/weatherapi/locationforecast/2.0/compact?lat=\(lat)&lon=\(lon)", Forecast.self)?.properties.timeseries.first?.data else { return nil }
        let symbol = [now.next_1_hours, now.next_6_hours].compactMap { $0?.summary?.symbol_code }.first { !$0.isEmpty }
        return (symbol.flatMap(Sky.init(met:)), now.instant?.details?.air_temperature.map { Int(($0 + 0.5).rounded(.down)) })
    }
    private struct City: Decodable { var city: String?; var locality: String?; var principalSubdivision: String? }
    private func city(_ lat: String, _ lon: String, _ language: AppLanguage) async -> String {
        let answer = await get("https://api.bigdatacloud.net/data/reverse-geocode-client?latitude=\(lat)&longitude=\(lon)&localityLanguage=\(language.rawValue)", City.self)
        return DateStamp.cleanCity([answer?.city, answer?.locality, answer?.principalSubdivision].compactMap { $0 }.first { !$0.isEmpty } ?? "")
    }
}
