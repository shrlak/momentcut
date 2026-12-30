import Foundation
import Testing
@testable import MomentServices

/// What the website opens for each address, computed in Node with its own rules and the real URLSearchParams.
@Suite struct ShellLinksTests {
    static let website: [(link: String, opens: String)] = [
        ("?get=mc0123456789abcdef0123456789abcdef&ed=bday", "receive mc0123456789abcdef0123456789abcdef bday"),
        ("?get=mc0123456789abcdef0123456789abcdef&ed=nope", "receive mc0123456789abcdef0123456789abcdef xmas"),
        ("?get=mc0123456789abcdef0123456789abcdef", "receive mc0123456789abcdef0123456789abcdef xmas"),
        ("?get=&join=123456", "gallery 123456 xmas"),
        ("?join=123456&ed=basic", "gallery 123456 basic"),
        ("?join=mc0123456789abcdef0123456789abcdef&ed=ny", "gallery mc0123456789abcdef0123456789abcdef ny"),
        ("?ed=val&join=a%2Bb+c", "gallery a+b c val"),
        ("?duo=123456", "duo 123456"),
        ("?duo=123-456", "duo 123456"),
        ("?duo=12345", ""),
        ("?duo=12345&gift=AbCdEfGhIjKlMnOpQrSt_-", "gift AbCdEfGhIjKlMnOpQrSt_-"),
        ("?msg=AbCdEfGhIjKlMnOpQrSt_-", "message AbCdEfGhIjKlMnOpQrSt_-"),
        ("?msg=", "message "),
        ("?msg=bad%20id", "message bad id"),
        ("?album=AbCdEfGhIjKlMnOpQrSt_-", "album AbCdEfGhIjKlMnOpQrSt_-"),
        ("?album=short", ""),
        ("?album=AbCdEfGhIjKlMnOpQrSt_-&join=654321", "gallery 654321 xmas"),
        ("?remote=mcrc0123456789abcdef0123456789abcdef", "remote mcrc0123456789abcdef0123456789abcdef"),
        ("?remote=mc0123456789abcdef0123456789abcdef", "remote mc0123456789abcdef0123456789abcdef"),
        ("?remote", "remote "),
        ("?remote=%3Cx%3E", "remote <x>"),
        ("?relay=AbCdEfGhIjKlMnOpQrSt_-", "relay AbCdEfGhIjKlMnOpQrSt_-"),
        ("?relay=", "relay "),
        ("?gift=AbCdEfGhIjKlMnOpQrSt_-", "gift AbCdEfGhIjKlMnOpQrSt_-"),
        ("?gift=AbCdEfGhIjKlMnOpQrSt_-&lang=en", "gift AbCdEfGhIjKlMnOpQrSt_-"),
        ("?capsule=cap_abc123", "capsule cap_abc123"),
        ("?mc_bill=done&order=w_AbCdEfGhIjKlMnOp", "plans"),
        ("?mc_pay=done&order=o_AbCdEfGhIjKlMnOp", "moments"),
        ("?mc_pay=done&duo=111222", "duo 111222"),
        ("?invite=abc234", "invite ABC234"),
        ("?invite=%20abc234%20", "invite ABC234"),
        ("?invite=ab", ""),
        ("?invite=ABC234&gift=AbCdEfGhIjKlMnOpQrSt_-", "gift AbCdEfGhIjKlMnOpQrSt_-"),
        ("?demo", "demo"),
        ("?demo=1&lang=ko", "demo"),
        ("", ""),
        ("?utm=1", ""),
        ("?duo=111111&duo=222222", "duo 111111"),
        ("index.html?gift=AbCdEfGhIjKlMnOpQrSt_-", "gift AbCdEfGhIjKlMnOpQrSt_-"),
        ("?gift=AbCdEfGhIjKlMnOpQrSt_-#x", "gift AbCdEfGhIjKlMnOpQrSt_-"),
        ("?get=mc0123456789abcdef0123456789abcdef&gift=AbCdEfGhIjKlMnOpQrSt_-", "receive mc0123456789abcdef0123456789abcdef xmas"),
        ("?relay=AbCdEfGhIjKlMnOpQrSt_-&remote=mc0123456789abcdef0123456789abcdef", "remote mc0123456789abcdef0123456789abcdef"),
        ("?duo=%31%32%33%34%35%36", "duo 123456"),
        ("?&&gift=AbCdEfGhIjKlMnOpQrSt_-&", "gift AbCdEfGhIjKlMnOpQrSt_-")
    ]

    private func name(_ link: AppLink?) -> String {
        switch link {
        case nil: ""
        case .login: "login"
        case .together(.receive(let id, let ed)): "receive \(id) \(ed)"
        case .together(.gallery(let id, let ed)): "gallery \(id) \(ed)"
        case .together(.duo(let code)): "duo \(code)"
        case .together(.relay(let id)): "relay \(id)"
        case .together(.remote(let id)): "remote \(id)"
        case .album(let id): "album \(id)"
        case .keepsake(.gift(let id)): "gift \(id)"
        case .keepsake(.message(let id)): "message \(id)"
        case .keepsake(.capsule(let id)): "capsule \(id)"
        case .payment(.plans): "plans"
        case .payment(.moments): "moments"
        case .invite(let code): "invite \(code)"
        case .frameCode: "code"
        case .demo: "demo"
        }
    }

    @Test(arguments: website) func opensTheSameAsTheWebsite(_ link: String, _ opens: String) {
        #expect(name(AppLink("https://shrlak.github.io/momentcut/" + link)) == opens)
    }
    @Test(arguments: website) func opensTheSameWithTheAppsOwnScheme(_ link: String, _ opens: String) {
        guard link.hasPrefix("?") else { return }
        #expect(name(AppLink("momentcut://open" + link)) == opens)
    }

    @Test func readsTheAppsOwnAddresses() {
        let ticket = String(repeating: "a", count: 43)
        #expect(AppLink("momentcut://auth/callback?ticket=\(ticket)") == .login(URL(string: "momentcut://auth/callback?ticket=\(ticket)")!))
        #expect(name(AppLink("momentcut://auth/callback?error=cancelled")) == "login")
        #expect(name(AppLink("momentcut://capsule/cap_1a2b")) == "capsule cap_1a2b")
        #expect(name(AppLink("https://shrlak.github.io/momentcut/photos.html?album=AbCdEfGhIjKlMnOpQrSt_-")) == "album AbCdEfGhIjKlMnOpQrSt_-")
    }
    /// Every link the app itself makes comes back as the same thing.
    @Test func readsWhatTheAppWrites() {
        let id = "AbCdEfGhIjKlMnOpQrSt_-"
        for link: TogetherLink in [.duo(code: "123456"), .relay(id: id), .remote(peerID: TogetherLink.newRemoteID()), .gallery(host: "123456", edition: "bday"), .receive(peerID: "mcabc", edition: "basic")] {
            #expect(AppLink(link.url.absoluteString) == .together(link))
        }
        for link: KeepsakeLink in [.gift(id), .message(id), .capsule("cap_12")] { #expect(AppLink(link.url.absoluteString) == .keepsake(link)) }
    }
    @Test func findsTheLinkInAMessage() {
        #expect(name(AppLink("같이 네컷 찍어요. 코드 123456 (https://shrlak.github.io/momentcut/?duo=123456).")) == "duo 123456")
        #expect(name(AppLink("선물이야\nshrlak.github.io/momentcut/?gift=abc 열어 봐")) == "gift abc")
    }
    @Test func refusesEverythingElse() {
        for text in ["", "안녕", "123456", "https://example.com/momentcut/?duo=123456", "https://shrlak.github.io/other/?duo=123456", "https://shrlak.github.io/momentcutter/?duo=123456",
                     "https://shrlak.github.io.example.com/momentcut/?duo=123456", "https://example.com/?u=shrlak.github.io/other", "javascript:alert(1)", "MC1.short", "MC3.abcdefghijk"] {
            #expect(AppLink(text) == nil, "\(text)")
        }
    }
    @Test func readsFrameCodesWithLineBreaks() {
        #expect(AppLink("\u{feff}MC2.abcd\nefgh_-12 ") == .frameCode("MC2.abcdefgh_-12"))
    }
    @Test func keepsAnInviteBesideAnotherLink() {
        #expect(AppLink.invite(in: "https://shrlak.github.io/momentcut/?gift=abc&invite=abc234") == "ABC234")
        #expect(AppLink.invite(in: "https://example.com/?invite=abc234") == nil)
    }
    @Test func guestsAreKnown() {
        #expect(AppLink("momentcut://open?gift=a")!.isForGuests && AppLink("momentcut://open?get=a")!.isForGuests)
        #expect(!AppLink("momentcut://capsule/a")!.isForGuests && !AppLink("momentcut://open?demo")!.isForGuests)
    }
}
