import Foundation
@testable import MomentFeatures
import MomentServices
import Testing

private let photo = DuoStage.photo
/// A person in the middle of a landscape camera: 40 % wide, from 20 % down to the lower edge.
private let ipad = DuoCamera(size: CGSize(width: 1280, height: 960), person: CGRect(x: 0.3, y: 0.2, width: 0.4, height: 0.8))
/// A phone held upright; the person stands right of the middle.
private let phone = DuoCamera(size: CGSize(width: 720, height: 1280), person: CGRect(x: 0.4, y: 0.3, width: 0.4, height: 0.7))
private func arranged(_ mode: DuoMode, host: DuoPlace = DuoPlace(x: 1.0 / 3), guest: DuoPlace = DuoPlace(x: 2.0 / 3)) -> DuoArrangement {
    var a = DuoArrangement(); a.mode = mode; a.host = host; a.guest = guest; return a
}
private func near(_ a: Double, _ b: Double, _ by: Double = 0.01) -> Bool { abs(a - b) <= by }
extension DuoStage {
    fileprivate var people: [Picture] { layers.compactMap { if case .person(let p) = $0 { p } else { nil } } }
    fileprivate var roomPictures: [Picture] { layers.compactMap { if case .room(let p) = $0 { p } else { nil } } }
}

@Suite struct TogetherStageTests {
    /// Numbers of `drawHalf` and `paint` in js/duo.js, computed in Node.
    @Test func splitIsThePictureOfTheWebsite() {
        let stage = DuoStage(size: photo, arrangement: arranged(.split), host: ipad, guest: phone, mirror: true)
        #expect(stage.roomPictures.map(\.who) == [.host, .guest])
        #expect(stage.roomPictures[0].source == CGRect(x: 320, y: 0, width: 640, height: 960) && stage.roomPictures[0].target == CGRect(x: 0, y: 0, width: 800, height: 1200))
        let source = stage.roomPictures[1].source
        #expect(near(source.minX, 0) && near(source.minY, 100) && near(source.width, 720) && near(source.height, 1080))
        #expect(stage.roomPictures[1].target == CGRect(x: 800, y: 0, width: 800, height: 1200))
        #expect(stage.roomPictures.allSatisfy { $0.mirrored && $0.fade == nil })
        #expect(stage.layers.last == .line(CGRect(x: 798, y: 0, width: 4, height: 1200)))
        #expect(DuoStage(size: CGSize(width: 480, height: 360), arrangement: arranged(.split), host: ipad, guest: phone, mirror: false).layers.last == .line(CGRect(x: 239, y: 0, width: 2, height: 360)))
        let swapped = DuoStage(size: photo, arrangement: arranged(.split, host: DuoPlace(x: 0.8), guest: DuoPlace(x: 0.2)), host: ipad, guest: phone, mirror: true)
        #expect(swapped.order == [.guest, .host] && swapped.roomPictures[0].who == .guest)
        #expect(DuoStage(size: photo, arrangement: .website, host: ipad, guest: phone, mirror: true) == stage)
    }

    @Test(arguments: [true, false]) func oneBackgroundPutsPeopleWhereTheyShouldBe(mirror: Bool) {
        let stage = DuoStage(size: photo, arrangement: arranged(.one, host: DuoPlace(x: 0.25), guest: DuoPlace(x: 0.7, size: 1.2)), host: ipad, guest: phone, mirror: mirror)
        #expect(stage.layers.first == .background(.color("#e9e4da")) && stage.roomPictures.isEmpty && stage.layers.count == 3)
        #expect(near(stage.frames[.host]!.midX, 400) && near(stage.frames[.guest]!.midX, 1120))
        // Nobody floats: the lower edge of each camera picture is not above the lower edge of the picture.
        #expect(stage.people.allSatisfy { $0.target.maxY >= 1199.99 && $0.clip == CGRect(x: 0, y: 0, width: 1600, height: 1200) && $0.mirrored == mirror })
        // The larger one is in front.
        #expect(stage.people.map(\.who) == [.host, .guest])
        // The camera pictures keep their shape, and size 1 is the size in 나란히.
        let host = stage.people[0]
        #expect(host.source == CGRect(x: 0, y: 0, width: 1280, height: 960) && near(host.target.width, 1600) && near(host.target.height, 1200))
        #expect(near(stage.people[1].target.height / stage.people[1].target.width, 1280.0 / 720))
    }

    @Test func headsStayInThePicture() {
        for size in [0.6, 1, 1.4] {
            let stage = DuoStage(size: photo, arrangement: arranged(.one, host: DuoPlace(x: 0.3, size: size), guest: DuoPlace(x: 0.7, size: size)), host: ipad, guest: phone, mirror: false)
            for who in DuoPerson.allCases { #expect(stage.frames[who]!.minY >= 35.9 && stage.frames[who]!.maxY >= 1199.9) }
        }
    }

    @Test func theSmallPictureIsTheSamePicture() {
        for mode in DuoMode.allCases {
            let a = arranged(mode, host: DuoPlace(x: 0.6, size: 1.1), guest: DuoPlace(x: 0.2, size: 0.8))
            let large = DuoStage(size: photo, arrangement: a, host: ipad, guest: phone, mirror: true), small = DuoStage(size: CGSize(width: 800, height: 600), arrangement: a, host: ipad, guest: phone, mirror: true)
            for who in DuoPerson.allCases { #expect(near(large.frames[who]!.midX, small.frames[who]!.midX * 2, 0.1) && near(large.frames[who]!.minY, small.frames[who]!.minY * 2, 0.1)) }
            #expect(large.layers.count == small.layers.count && large.order == [.guest, .host])
        }
    }

    @Test func someoneWhoIsNotFoundKeepsTheRoom() {
        let empty = DuoCamera(size: ipad.size)
        let stage = DuoStage(size: photo, arrangement: arranged(.one), host: ipad, guest: empty, mirror: true)
        #expect(stage.people.map(\.who) == [.host] && stage.roomPictures.map(\.who) == [.guest] && stage.roomPictures[0].target.minX == 800)
        guard case .background = stage.layers[0], case .room = stage.layers[1] else { Issue.record("the room must lie behind the person"); return }
        // A camera without a picture draws nothing, and nothing breaks.
        for mode in DuoMode.allCases where mode != .split { #expect(DuoStage(size: photo, arrangement: arranged(mode), host: ipad, guest: DuoCamera(size: .zero), mirror: true).layers.count <= 2) }
    }

    @Test(arguments: [0.0, 0.1, 0.33, 0.5, 0.9, 1.0]) func roomsJoinWithoutAHole(x: Double) {
        for size in [0.6, 1.0, 1.4] {
            for guest in [ipad, phone] {
                let stage = DuoStage(size: photo, arrangement: arranged(.blend, host: DuoPlace(x: x, size: size), guest: DuoPlace(x: 0.6)), host: ipad, guest: guest, mirror: true)
                let left = stage.roomPictures[0], right = stage.roomPictures[1]
                #expect(left.fade == nil && right.fade != nil)
                #expect(left.clip.minX == 0 && near(right.clip.maxX, 1600))
                // The left room is solid until the right one covers it completely.
                #expect(near(right.fade!.from, right.clip.minX) && near(right.fade!.to, left.clip.maxX) && near(right.fade!.to - right.fade!.from, 480))
                for room in [left, right] {
                    #expect(room.target.minX <= room.clip.minX + 0.01 && room.target.maxX >= room.clip.maxX - 0.01)
                    #expect(room.target.minY <= 0.01 && room.target.maxY >= 1199.99)
                }
                // The sharp cut-out lies exactly on the person in the room, and above both rooms.
                for person in stage.people { #expect(person.target == stage.roomPictures.first { $0.who == person.who }!.target) }
                #expect(stage.people.count == 2)
                if case .person = stage.layers[1] { Issue.record("people are above the rooms") }
            }
        }
    }

    @Test func theFadeIsSoftAndEven() {
        let fade = DuoStage.Fade.rising(100, 300)
        #expect(fade.alpha(at: 0) == 0 && fade.alpha(at: 100) == 0 && fade.alpha(at: 300) == 1 && fade.alpha(at: 999) == 1 && near(fade.alpha(at: 200), 0.5))
        let values = stride(from: 100.0, through: 300, by: 5).map(fade.alpha)
        #expect(zip(values, values.dropFirst()).allSatisfy { $0 <= $1 })
        // Nearly flat at both ends: no visible edge.
        #expect(fade.alpha(at: 110) < 0.02 && fade.alpha(at: 290) > 0.98)
        #expect(zip(values, values.reversed()).allSatisfy { near($0 + $1, 1, 0.0001) })
    }

    @Test func brightnessMeetsInTheMiddle() {
        let tones = DuoStage.matched(host: DuoTone(r: 0.6, g: 0.5, b: 0.4), guest: DuoTone(r: 0.4, g: 0.5, b: 0.5))
        let host = tones[.host]!, guest = tones[.guest]!
        #expect(near(0.6 * host.r, 0.4 * guest.r) && host.g == 1 && near(0.4 * host.b, 0.5 * guest.b))
        let far = DuoStage.matched(host: DuoTone(r: 0.9, g: 0.9, b: 0), guest: DuoTone(r: 0.1, g: 0.9, b: 1))
        #expect(far[.host]!.r == 0.74 && far[.guest]!.r == 1.35 && far[.host]!.b == 1)
    }

    @Test func draggingSnapsLightly() {
        let start = DuoPlace(x: 0.2)
        #expect(DuoStage.moved(start, dx: 40, width: 400).place.x == 0.2 + 0.1)
        let caught = DuoStage.moved(start, dx: 50, width: 400)   // 0.325
        #expect(caught.snapped && caught.place.x == 1.0 / 3)
        #expect(DuoStage.moved(DuoPlace(x: 0.4), dx: 38, width: 400).place.x == 0.5 && DuoStage.moved(DuoPlace(x: 0.6), dx: 28, width: 400).place.x == 2.0 / 3)
        #expect(DuoStage.moved(start, dx: 9999, width: 400).place.x == 1 && DuoStage.moved(start, dx: -9999, width: 400).place.x == 0)
        #expect(DuoStage.moved(start, dx: 0, zoom: 1.2, width: 400).place == DuoPlace(x: 0.2, size: 1.2))
        #expect(DuoStage.moved(start, dx: 0, zoom: 1.02, width: 400).place.size == 1 && DuoStage.moved(start, dx: 0, zoom: 9, width: 400).place.size == 1.4)
        #expect(!DuoStage.moved(DuoPlace(x: 0.5), dx: 0, zoom: 1.1, width: 0).snapped)
        var a = arranged(.one, host: DuoPlace(x: 0.1, size: 0.7), guest: DuoPlace(x: 0.9, size: 1.3))
        a.swap()
        #expect(a.host == DuoPlace(x: 0.9, size: 0.7) && a.guest == DuoPlace(x: 0.1, size: 1.3))
    }

    @Test func findsWhoWasTouched() {
        let stage = DuoStage(size: photo, arrangement: arranged(.one, host: DuoPlace(x: 0.5), guest: DuoPlace(x: 0.55, size: 1.1)), host: ipad, guest: phone, mirror: false)
        #expect(stage.person(at: CGPoint(x: 850, y: 900)) == .guest)   // in front
        #expect(stage.person(at: CGPoint(x: 500, y: 900)) == .host && stage.person(at: CGPoint(x: 10, y: 10)) == nil)
    }

    @Test func aBoxStaysCalm() {
        var follower = DuoBox()
        let a = CGRect(x: 0.3, y: 0.2, width: 0.4, height: 0.8), b = CGRect(x: 0.5, y: 0.2, width: 0.4, height: 0.8)
        follower.follow(a, at: 0)
        #expect(follower.box == a)
        follower.follow(b, at: 1.0 / 30)
        #expect(follower.box!.minX < 0.32)   // one picture later it has hardly moved
        for i in 2..<120 { follower.follow(b, at: Double(i) / 30) }
        #expect(near(follower.box!.minX, 0.5))
        follower.follow(nil, at: 4.5)
        #expect(follower.box != nil)         // a missed detection changes nothing
        follower.follow(nil, at: 5.1)
        #expect(follower.box == nil)
        follower.follow(a, at: 5.2)
        #expect(follower.box == a)
    }
}
