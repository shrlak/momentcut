import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
import MomentEngine
@testable import MomentServices
import Testing

@Suite struct EditStampTests {
    let server = FakeServer()
    var service: StampWeatherService { StampWeatherService(transport: server) }
    let met = #"{"properties":{"timeseries":[{"data":{"instant":{"details":{"air_temperature":-2.5}},"next_1_hours":{"summary":{"symbol_code":"lightsnow_day"}},"next_6_hours":{"summary":{"symbol_code":"rain"}}}}]}}"#
    let city = #"{"city":"","locality":"서울<b>특별시","principalSubdivision":"x"}"#

    /// The addresses of js/stamp.js, without a login, a cookie or an exact place.
    @Test func asksBothServices() async throws {
        server.on("api.met.no", 200, met); server.on("bigdatacloud", 200, city)
        let now = Date(timeIntervalSince1970: 1_000)
        let found = try #require(await service.look(latitude: 37.566535, longitude: 126.99999, now: now))
        #expect(found == PlaceWeather(city: "서울b특별시", sky: .snow, temperature: -2, at: now))
        #expect(Set(server.requests.map { $0.url!.absoluteString }) == [
            "https://api.met.no/weatherapi/locationforecast/2.0/compact?lat=37.57&lon=127",
            "https://api.bigdatacloud.net/data/reverse-geocode-client?latitude=37.57&longitude=127&localityLanguage=ko",
        ])
        for r in server.requests {
            #expect(r.httpMethod == "GET" && r.httpBody == nil && r.timeoutInterval == 9 && !r.httpShouldHandleCookies)
            #expect(r.value(forHTTPHeaderField: "Authorization") == nil)
            #expect(r.value(forHTTPHeaderField: "User-Agent") == "MomentCut (\(AppConfig.website.absoluteString))")
        }
    }
    @Test func oneAnswerIsEnough() async {
        server.on("api.met.no", 200, #"{"properties":{"timeseries":[{"data":{"next_6_hours":{"summary":{"symbol_code":"rain"}}}}]}}"#); server.on("bigdatacloud", 500, "{}")
        let found = await service.look(latitude: 1, longitude: 2)
        #expect(found?.sky == .rain && found?.temperature == nil && found?.city == "")
        let other = FakeServer()
        other.on("api.met.no", 403, "{}"); other.on("bigdatacloud", 200, #"{"city":"부산"}"#)
        #expect(await StampWeatherService(transport: other).look(latitude: 1, longitude: 2)?.city == "부산")
    }
    @Test func nothingAnswers() async {
        #expect(await service.look(latitude: 1, longitude: 2) == nil)
        server.on("api.met.no", 200, "nonsense"); server.on("bigdatacloud", 200, "{}")
        #expect(await service.look(latitude: 1, longitude: 2) == nil)
    }
    @Test func roundsLikeTheWebsite() {
        #expect([37.565, -0.004, 126.978, -33.865].map(StampWeatherService.rounded) == ["37.57", "0", "126.98", "-33.86"])
    }
    @Test func settingsSurviveOddValues() throws {
        let odd = try JSONDecoder().decode(StampSettings.self, from: Data(#"{"on":true,"place":"middle","typed":{"city":"아주아주아주아주아주아주아주아주 긴 도시 이름","temperature":900},"extra":1}"#.utf8))
        #expect(odd.on && odd.place == .auto && odd.showsCity && odd.typed.temperature == 60 && odd.typed.city.utf16.count <= 20)
        var s = StampSettings(); s.on = true; s.typed = PlaceWeather(city: "서울", sky: .clear, temperature: 3); s.place = .bottomLeft; s.showsWeather = false
        #expect(try JSONDecoder().decode(StampSettings.self, from: JSONEncoder().encode(s)) == s)
        let stamp = s.stamp(day: Date(), found: nil)
        #expect(stamp.city == "서울" && stamp.sky == nil && stamp.temperature == nil && !stamp.date.isEmpty && stamp.place == .bottomLeft)
        // Values from the place are not mixed with typed ones.
        s.fromPlace = true
        #expect(s.stamp(day: Date(), found: nil).city == "")
    }
}
