import Foundation
import MomentEngine
import MomentServices
import Observation

/// 설정 › 계정 › 프로필, and the seller's name and agreement.
///
/// What a person typed stays in the model until it is saved or the account changes, also when the page is left.
@MainActor @Observable public final class ProfileModel {
    public private(set) var state = Loadable<Profile>.loading

    // What is typed. Fields that are locked show the saved value. The lengths are the server's: it would cut a longer text and lock the rest.
    public var name = "" { didSet { if name.utf16.count > 30 { name = name.limited(30) } } }
    /// nil until a day is chosen, so nobody locks today's date by accident.
    public var birthday: Date?
    public var contactEmail = "" { didSet { if contactEmail.utf16.count > 120 { contactEmail = contactEmail.limited(120) } } }
    public var phone: PhoneNumber
    public var sellerName = "" { didSet { if sellerName.utf16.count > 20 { sellerName = sellerName.limited(20) } } }
    /// Once saved it stays on; it cannot be taken back in the app.
    public var agreesToSellerTerms = false

    /// Result of the last save, one line.
    public private(set) var message = ""
    public private(set) var isSaving = false
    public private(set) var photoMessage = ""
    public private(set) var isSavingPhoto = false
    public private(set) var sellerMessage = ""
    /// The login's address, shown as an example for 연락용 이메일. "" for Kakao.
    public private(set) var loginEmail = ""
    /// Moments for each birthday, from the server.
    public private(set) var birthdayMoments = 5

    @ObservationIgnored private let service: AccountService
    @ObservationIgnored private let images: any ImageTools
    @ObservationIgnored private let system: any SystemDevice
    @ObservationIgnored private let announcer: any Announcer
    @ObservationIgnored private let home: String
    @ObservationIgnored private let now: () -> Date
    @ObservationIgnored private var uid: String?

    /// `home`: the country the phone menu starts with, see `PhoneNumber.homeCountry`.
    public init(service: AccountService, images: any ImageTools, system: any SystemDevice, announcer: any Announcer, home: String, now: @escaping () -> Date = { Date() }) {
        self.service = service; self.images = images; self.system = system; self.announcer = announcer; self.home = home; self.now = now
        phone = PhoneNumber(country: home)
    }

    /// Another person, or none: everything of the last one goes.
    func change(to uid: String?) {
        guard uid != self.uid else { return }
        self.uid = uid
        state = .loading
        name = ""; birthday = nil; contactEmail = ""; phone = PhoneNumber(country: home); sellerName = ""; agreesToSellerTerms = false
        message = ""; photoMessage = ""; sellerMessage = ""; loginEmail = ""
    }

    /// Reads the profile. Call it when the page appears, and for 다시 시도.
    public func load() async {
        guard let uid else { return }
        do {
            let answer = try await service.profile()
            guard uid == self.uid else { return }
            loginEmail = answer.login.email
            if let gift = answer.birthday { birthdayMoments = gift.credits }
            take(answer.profile)
        } catch { if uid == self.uid, state.value == nil { state = failed(error) } }
    }
    /// Takes the saved values but keeps what was typed and not saved yet.
    private func take(_ new: Profile) {
        let old = state.value
        func fresh(_ typed: String, _ before: String?, _ locked: Bool) -> Bool { locked || typed == (before ?? "") }
        if fresh(name, old?.name, new.locked.name) { name = new.name }
        if new.locked.birthday || birthday == old.flatMap({ Self.day($0.birthday) }) { birthday = Self.day(new.birthday) }
        if fresh(contactEmail, old?.contactEmail, new.locked.contactEmail) { contactEmail = new.contactEmail }
        if phone == PhoneNumber(stored: old?.phone ?? "", home: home) { phone = PhoneNumber(stored: new.phone, home: home) }
        if fresh(sellerName, old?.sellerName, false) { sellerName = new.sellerName }
        if new.sellerAgreedAt != nil { agreesToSellerTerms = true }
        state = .ready(new)
    }

    // MARK: Birthday

    /// Days that can be chosen: 1900 until today.
    public var birthdays: ClosedRange<Date> { Day.calendar.date(from: DateComponents(year: 1900, month: 1, day: 1))!...now() }
    static func day(_ text: String) -> Date? {
        let parts = text.split(separator: "-").compactMap { Int($0) }
        return parts.count == 3 ? Day.calendar.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2])) : nil
    }
    /// "2001-03-04": a calendar day without a time zone
    static func text(_ day: Date) -> String {
        let part = Day.calendar.dateComponents([.year, .month, .day], from: day)
        func digits(_ value: Int, _ count: Int) -> String { String(repeating: "0", count: max(0, count - String(value).count)) + String(value) }
        return digits(part.year!, 4) + "-" + digits(part.month!, 2) + "-" + digits(part.day!, 2)
    }
    /// "2001년 3월 4일"
    public static func longText(_ day: Date) -> String {
        let part = Day.calendar.dateComponents([.year, .month, .day], from: day)
        return L("{0}년 {1}월 {2}일", part.year!, part.month!, part.day!)
    }

    // MARK: Hints

    public var onceHint: String { L("한 번 저장하면 바꿀 수 없어요.") }
    public var birthdayHint: String { L("한 번 저장하면 바꿀 수 없어요. 생일마다 {0}를 선물로 드려요.", momentsText(birthdayMoments)) }
    public var phoneHint: String { L("적은 경우에만 저장해요. 문자 인증은 하지 않아요.") }
    public var emailExample: String { loginEmail.isEmpty ? "me@example.com" : loginEmail }

    // MARK: Saving

    /// Texts are sent as the server will keep them, so the question shows exactly what is locked.
    private var changes: ProfileChanges {
        var all = ProfileChanges()
        guard let saved = state.value else { return all }
        let name = name.oneLine(30, keepsBrackets: true), mail = contactEmail.oneLine(120, keepsBrackets: true).filter { $0 != " " }
        if !saved.locked.name, !name.isEmpty, name != saved.name { all.name = name }
        if !saved.locked.birthday, let birthday { all.birthday = Self.text(birthday) }
        if !saved.locked.contactEmail, !mail.isEmpty, mail != saved.contactEmail { all.contactEmail = mail }
        // A number from an old version has no country code; it is only sent again when the person changed it.
        if phone != PhoneNumber(stored: saved.phone, home: home), phone.stored != saved.phone { all.phone = phone.stored }
        return all
    }
    /// Something is typed that is not saved yet.
    public var hasChanges: Bool { !changes.isEmpty }

    /// 저장: only what changed. Asks before a value is locked; 취소 keeps everything typed and saves nothing.
    public func save() async {
        guard !isSaving, state.value != nil else { return }
        let changes = changes
        guard !changes.isEmpty else { message = L("바뀐 내용이 없어요."); return }
        isSaving = true
        defer { isSaving = false }
        let once = [changes.name.map { (L("이름"), $0) }, changes.birthday.flatMap(Self.day).map { (L("생일"), Self.longText($0)) }, changes.contactEmail.map { (L("연락용 이메일"), $0) }].compactMap { $0 }
        if !once.isEmpty {
            let list = once.map { $0.0 + ": " + $0.1 }.joined(separator: "\n")
            let text = L("아래 정보는 한 번 저장하면 바꾸거나 지울 수 없어요. 바꾸려면 고객센터에 문의해야 해요.") + "\n\n" + list
            guard await announcer.ask(Question(L("이대로 저장할까요?"), message: text, action: L("저장하기"), destructive: false)) else { return }
        }
        message = L("저장하는 중이에요…")
        message = await send(changes) ?? message
    }
    /// 판매자 정보 저장: the name buyers see, and the agreement to the seller terms.
    public func saveSeller() async {
        guard !isSaving, let saved = state.value else { return }
        var changes = ProfileChanges()
        let name = sellerName.oneLine(20, keepsBrackets: true)
        if name != saved.sellerName { changes.sellerName = name }
        if agreesToSellerTerms, saved.sellerAgreedAt == nil { changes.sellerAgree = true }
        guard !changes.isEmpty else { sellerMessage = L("바뀐 내용이 없어요."); return }
        isSaving = true; sellerMessage = L("저장하는 중이에요…")
        defer { isSaving = false }
        sellerMessage = await send(changes) ?? sellerMessage
    }
    /// The result line; nil when the person changed meanwhile.
    private func send(_ changes: ProfileChanges) async -> String? {
        let uid = uid
        do {
            let new = try await service.update(changes)
            guard uid == self.uid else { return nil }
            // What was sent counts as saved, also when the server wrote it a little differently.
            if changes.name != nil { name = state.value?.name ?? "" }
            if changes.contactEmail != nil { contactEmail = state.value?.contactEmail ?? "" }
            if changes.birthday != nil { birthday = state.value.flatMap { Self.day($0.birthday) } }
            if changes.phone != nil { phone = PhoneNumber(stored: state.value?.phone ?? "", home: home) }
            if changes.sellerName != nil { sellerName = state.value?.sellerName ?? "" }
            take(new)
            return L("저장했어요.")
        } catch {
            guard uid == self.uid else { return nil }
            // Saved on another device meanwhile: show those values. Nothing of this request was saved.
            if (error as? APIError)?.code == "locked" { await load() }
            return accountErrorText(error)
        }
    }

    // MARK: Photo

    /// Saves a chosen picture as the profile photo: the centre square, at most 256 × 256, JPEG of at most 60 KB.
    public func setPhoto(_ data: Data) async {
        guard !isSavingPhoto else { return }
        guard let jpeg = profileJPEG(data, images) else { photoMessage = L("사진을 줄이지 못했어요. 다른 사진으로 해 주세요."); return }
        await sendPhoto(jpeg, L("사진을 올리는 중이에요…"), L("프로필 사진을 바꿨어요."))
    }
    public func removePhoto() async {
        guard !isSavingPhoto, state.value?.photo.isEmpty == false else { return }
        await sendPhoto(Data(), L("저장하는 중이에요…"), L("사진을 지웠어요."))
    }
    private func sendPhoto(_ jpeg: Data, _ working: String, _ done: String) async {
        let uid = uid
        isSavingPhoto = true; photoMessage = working
        defer { isSavingPhoto = false }
        do {
            let photo = try await service.setPhoto(jpeg)
            guard uid == self.uid else { return }
            if var saved = state.value { saved.photo = photo; state = .ready(saved) }
            photoMessage = done
        } catch { if uid == self.uid { photoMessage = accountErrorText(error) } }
    }

    // MARK: Links

    /// 저장한 정보 바꾸기 문의, shown when `state.value?.hasLocked`
    public func askForChange() { system.open(AppConfig.page("support.html")) }
    /// 어떤 정보를 왜 저장하나요?
    public func openPrivacy() { system.open(AppConfig.page("privacy.html#profile")) }
    /// 약관 보기 for sellers
    public func openSellerTerms() { system.open(AppConfig.page("terms.html#market")) }
    public var payoutText: String {
        L("판매 수익 출금(정산)은 아직 준비 중이에요. 판매 수익은 Moments 단위로 안전하게 쌓이고, 정산이 열리면 본인 확인과 계좌 정보를 받아요. 지금은 계좌·신분증 정보를 받지 않아요.")
    }
}

/// The profile photo as the server takes it; nil when the file is not a picture or does not get small enough.
func profileJPEG(_ data: Data, _ images: any ImageTools) -> Data? {
    guard let picture = images.decode(data), picture.pixelWidth >= 1, picture.pixelHeight >= 1 else { return nil }
    // Scaled down first, so that cutting out the square never holds a full camera picture as raw pixels.
    let long = max(picture.pixelWidth, picture.pixelHeight), short = min(picture.pixelWidth, picture.pixelHeight), side = Double(AccountService.photoSide)
    let small = short > side ? images.fitted(picture, side: Int((side * long / short).rounded(.up))) : picture
    let square = images.fitted(images.image(centreSquare(images.pixels(small))), side: AccountService.photoSide)
    return [0.86, 0.75, 0.6, 0.45].lazy.compactMap { images.jpeg(square, quality: $0) }.first { !$0.isEmpty && $0.count <= AccountService.photoLimit }
}
func centreSquare(_ picture: PixelData) -> PixelData {
    let side = min(picture.width, picture.height), left = (picture.width - side) / 2, top = (picture.height - side) / 2
    var out: [UInt8] = []
    out.reserveCapacity(side * side * 4)
    for y in top..<(top + side) { let start = (y * picture.width + left) * 4; out += picture.data[start..<(start + side * 4)] }
    return PixelData(width: side, height: side, data: out)
}
