import MomentFeatures
import MomentServices
import PhotosUI
import SwiftUI

/// 설정 › 계정 › 프로필. What is saved for good is a row with a lock, everything else is a field.
struct ProfilePage: View {
    let parts: AccountParts
    @State private var editsPhone = false
    @Environment(AppModel.self) private var app

    private var model: ProfileModel { parts.profile }

    var body: some View {
        SettingsBody(L("프로필")) {
            SettingsLoad(model.state, retry: model.load) { profile in
                VStack(alignment: .leading, spacing: Tokens.Space.xl) {
                    ProfilePhoto(parts: parts)
                    if profile.hasLocked { saved(profile) }
                    if isOpen(profile) { form(profile) }
                    notes(profile)
                }
            }
        }
        .task { await model.load() }
    }

    private func isComplete(_ profile: Profile) -> Bool { profile.locked.name && profile.locked.birthday && profile.locked.contactEmail }
    /// There is something to type: fields that were never saved, or a new phone number.
    private func isOpen(_ profile: Profile) -> Bool { editsPhone || !isComplete(profile) }

    private func saved(_ profile: Profile) -> some View {
        SettingsRows {
            if profile.locked.name { ProfileLocked(name: L("이름"), value: model.name) }
            if profile.locked.birthday { ProfileLocked(name: L("생일"), value: model.birthday.map { ProfileModel.longText($0) } ?? "") }
            if profile.locked.contactEmail { ProfileLocked(name: L("이메일"), value: model.contactEmail) }
            if !isOpen(profile) {
                SettingsRow(name: L("전화번호"), value: phone) { withAnimation(Tokens.Motion.spring) { editsPhone = true } }
            }
        }
    }
    private var phone: String {
        model.phone.number.isEmpty ? L("없음") : "+" + DialCode.of(model.phone.country).code + " " + model.phone.number
    }

    @ViewBuilder private func form(_ profile: Profile) -> some View {
        @Bindable var model = parts.profile
        VStack(alignment: .leading, spacing: Tokens.Space.m) {
            if !profile.locked.name { SettingsField(name: L("이름"), text: $model.name, keys: .name) }
            if !profile.locked.birthday { ProfileBirthday(model: model) }
            if !profile.locked.contactEmail { SettingsField(name: L("연락용 이메일"), text: $model.contactEmail, keys: .mail) }
            HStack(spacing: 10) {
                ProfileCountry(country: $model.phone.country, language: app.preferences.language)
                SettingsField(name: L("전화번호"), text: $model.phone.number, keys: .phone)
            }
            if !isComplete(profile) { SettingsNote(L("이름, 생일, 이메일은 한 번만 저장할 수 있어요.")) }
            SettingsNote(isComplete(profile) ? model.phoneHint : model.birthdayHint)
            Button(L("프로필 저장")) { Task { await model.save() } }
                .buttonStyle(.main)
                .disabled(!model.hasChanges || model.isSaving)
            SettingsNote(model.message)
        }
    }

    private func notes(_ profile: Profile) -> some View {
        VStack(alignment: .leading, spacing: Tokens.Space.xs) {
            if isComplete(profile) { SettingsNote(L("이름, 생일, 이메일은 한 번만 저장할 수 있어요. 바꾸려면 고객 지원에 알려 주세요.")) }
            HStack(spacing: Tokens.Space.xl) {
                if profile.hasLocked { Button(L("고객 지원")) { model.askForChange() } }
                Button(L("어떤 정보를 왜 저장하나요?")) { model.openPrivacy() }
            }
            .buttonStyle(.quiet)
        }
    }
}

private struct ProfileLocked: View {
    let name: String
    let value: String
    @Environment(\.place) private var place

    var body: some View {
        Line(name: name) {
            HStack(spacing: Tokens.Space.m) {
                Text(value).multilineTextAlignment(.trailing)
                Image(systemName: "lock").imageScale(.small).accessibilityHidden(true)
            }
            .foregroundStyle(Tokens.Colors.ink2)
        }
        .frame(minHeight: place.row)
        .accessibilityElement(children: .combine)
        .accessibilityHint(L("한 번 저장하면 바꿀 수 없어요."))
    }
}

/// The photo and 사진 바꾸기.
private struct ProfilePhoto: View {
    let parts: AccountParts
    @State private var isPicking = false
    @State private var picked: PhotosPickerItem?

    var body: some View {
        HStack(spacing: 18) {
            AccountFace(parts: parts, size: 84)
            VStack(alignment: .leading, spacing: 0) {
                change.buttonStyle(.quiet).disabled(parts.profile.isSavingPhoto)
                SettingsNote(parts.profile.photoMessage)
            }
        }
        .photosPicker(isPresented: $isPicking, selection: $picked, matching: .images)
        .onChange(of: picked) {
            guard let item = picked else { return }
            picked = nil
            Task { if let data = try? await item.loadTransferable(type: Data.self) { await parts.profile.setPhoto(data) } }
        }
    }

    @ViewBuilder private var change: some View {
        if parts.photo == nil {
            Button(L("사진 바꾸기")) { isPicking = true }
        } else {
            Menu(L("사진 바꾸기")) {
                Button(L("사진 고르기"), systemImage: "photo") { isPicking = true }
                Button(L("사진 지우기"), systemImage: "trash", role: .destructive) { Task { await parts.profile.removePhoto() } }
            }
            .menuStyle(.button)
        }
    }
}

/// 생일: nothing is chosen until the person says so, because it is saved for good.
private struct ProfileBirthday: View {
    let model: ProfileModel
    @State private var isOpen = false
    @State private var day = Day.calendar.date(from: DateComponents(year: 2000, month: 1, day: 1)) ?? Date()

    var body: some View {
        Button {
            if let birthday = model.birthday { day = birthday }
            isOpen = true
        } label: {
            HStack(spacing: Tokens.Space.m) {
                Image(systemName: "calendar").accessibilityHidden(true)
                Text(model.birthday.map { ProfileModel.longText($0) } ?? L("생일")).foregroundStyle(model.birthday == nil ? Tokens.Colors.ink2 : Tokens.Colors.ink)
            }
            .modifier(SettingsBox())
            .contentShape(Rectangle())
        }
        .buttonStyle(SettingsPress())
        .accessibilityLabel(L("생일"))
        .accessibilityValue(model.birthday.map { ProfileModel.longText($0) } ?? "")
        .popover(isPresented: $isOpen) { chooser.presentationCompactAdaptation(.popover) }
    }

    private var chooser: some View {
        VStack(spacing: Tokens.Space.m) {
            picker.labelsHidden().environment(\.calendar, Day.calendar)
            Button(L("선택")) { model.birthday = day; isOpen = false }.buttonStyle(.main)
        }
        .padding(Tokens.Space.l)
        .modifier(PlaceReader())
    }

    private var picker: some View {
        DatePicker(L("생일"), selection: $day, in: model.birthdays, displayedComponents: .date)
            #if os(iOS)
            .datePickerStyle(.wheel)
            #else
            .datePickerStyle(.stepperField)
            #endif
    }
}

/// "+82", and every country in a menu.
private struct ProfileCountry: View {
    @Binding var country: String
    let language: AppLanguage
    @State private var codes: [DialCode] = []
    @Environment(\.place) private var place

    var body: some View {
        Menu {
            Picker(L("국가 번호"), selection: $country) {
                ForEach(codes) { Text(verbatim: "\($0.flag) \($0.name(language)) +\($0.code)").tag($0.id) }
            }
            .pickerStyle(.inline)
        } label: {
            Text(verbatim: "+" + DialCode.of(country).code).modifier(SettingsBox()).contentShape(Rectangle())
        }
        .menuStyle(.button)
        .buttonStyle(.plain)
        .menuIndicator(.hidden)
        .frame(width: place == .mac ? 90 : 104)
        .task(id: language) { codes = DialCode.sorted(language) }
        .accessibilityLabel(L("국가 번호"))
        .accessibilityValue("+" + DialCode.of(country).code)
    }
}
