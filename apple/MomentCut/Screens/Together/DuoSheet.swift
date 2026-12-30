import MomentFeatures
import MomentServices
import SwiftUI

/// 멀리 있는 친구와 찍기: make a room, wait in it, or go into a friend's.
struct DuoSheet: View {
    let model: DuoModel
    @State private var joins = Show.is("duo-join")
    @State private var scans = false
    @FocusState private var isTyping: Bool
    @Environment(AppModel.self) private var app

    var body: some View {
        NavigationStack {
            Group {
                if model.role == .host { waiting } else if entersCode { join } else { start }
            }
            .sheetBar(title, back: joins && model.role == nil ? { joins = false } : nil) { app.closeSheet() }
            .navigationDestination(isPresented: $scans) { ScannerPage(found: scanned).navigationTitle(L("QR 비추기")) }
            .animation(Tokens.Motion.fade, value: model.state)
            .animation(Tokens.Motion.fade, value: joins)
            // The friend is there: the camera shows both.
            .onChange(of: model.isConnected) { if model.isConnected { app.closeSheet() } }
        }
        .modifier(SheetSize(width: 480, height: 640))
    }

    private var title: String { model.role == .host ? L("친구를 기다려요") : entersCode ? L("코드로 들어가기") : L("친구와 찍기") }
    private var entersCode: Bool { joins || model.cameWithLink || model.role == .guest }

    // MARK: start

    private var start: some View {
        StepPage(title: L("친구와 찍기"), isSheet: true) {
            TogetherPicture()
        } tray: {
            VStack(alignment: .leading, spacing: Tokens.Space.s) {
                Text(L("방을 만들고 링크를 보내면 친구가 바로 들어와요. 친구는 앱이 없어도 돼요."))
                problem
            }
            .type(.body)
            .frame(maxWidth: .infinity, alignment: .leading)
        } action: {
            Button(L("방 만들기"), action: create).buttonStyle(.main)
            Button(L("받은 코드로 들어가기")) { joins = true }.buttonStyle(.main(.plain))
        }
    }
    /// The plans open in a window of their own, so this one makes room for them.
    private func create() {
        if app.together.needsPlan(.duo) { app.closeSheet() }
        Task { await app.open(TogetherCard.duo) }
    }
    @ViewBuilder private var problem: some View {
        if let text = model.problem { Text(text).foregroundStyle(Tokens.Colors.danger) }
    }

    // MARK: waiting

    private var waiting: some View {
        StepPage(title: L("친구를 기다려요"), isSheet: true) {
            VStack(spacing: Tokens.Space.l) {
                if let link = model.inviteLink {
                    QRPicture(text: link.absoluteString).frame(maxWidth: 260)
                    Text(model.spacedCode)
                        .font(.custom(Tokens.Fonts.family, size: 36, relativeTo: .largeTitle).weight(.semibold)).tracking(4).monospacedDigit()
                        .textSelection(.enabled)
                        .accessibilityLabel(L("코드 {0}", model.code.map { String($0) }.joined(separator: " ")))
                } else {
                    ProgressView().controlSize(.large).frame(maxHeight: .infinity)
                }
                Text(model.inviteLink == nil ? model.status : L("친구가 이 코드를 쓰거나 QR을 비추면 시작해요"))
                    .type(.body).foregroundStyle(Tokens.Colors.ink2).multilineTextAlignment(.center)
            }
        } tray: {
            if model.frameLosesPicture { Text(L("이 프레임에 넣은 그림은 친구 화면에 나오지 않아요.")).type(.small).foregroundStyle(Tokens.Colors.ink2) }
        } action: {
            if let link = model.inviteLink {
                ShareLink(item: link, message: Text(model.inviteText)) { Text(L("링크 보내기")) }.buttonStyle(.main)
                    .contextMenu { Button(L("링크 복사"), systemImage: "doc.on.doc") { model.copyInvite() } }
            }
            Button(L("방 닫기")) {
                model.leave()
                app.closeSheet()
                Task { await app.goHome() }
            }
            .buttonStyle(.main(.plain))
        }
    }

    // MARK: join

    private var join: some View {
        StepPage(title: L("코드로 들어가기"), isSheet: true) {
            VStack(spacing: 18) {
                code
                Text(model.status.isEmpty ? L("친구에게 받은 여섯 자리 숫자예요") : model.status)
                    .type(.body).multilineTextAlignment(.center)
                    .foregroundStyle(model.problem == nil ? Tokens.Colors.ink2 : Tokens.Colors.danger)
                if model.role == .guest { ProgressView() }
            }
            .frame(maxHeight: .infinity, alignment: .top)
            .padding(.top, Tokens.Space.xxl)
        } tray: { EmptyView() } action: {
            Button(L("들어가기")) { Task { await model.join() } }.buttonStyle(.main).disabled(!TogetherLink.isCode(model.typedCode) || model.role != nil)
            Button(L("QR 비추기"), systemImage: "qrcode") { scans = true }.buttonStyle(.quiet).disabled(model.role != nil)
        }
        .onAppear { isTyping = !model.cameWithLink }
        .onChange(of: isTyping) { app.isTyping = isTyping }
        .onDisappear { app.isTyping = false }
    }

    /// Six places; the field over them is invisible but real, so pasting, the number keyboard and VoiceOver work.
    private var code: some View {
        let digits = model.typedCode.map { String($0) }
        return HStack(spacing: Tokens.Space.s) {
            ForEach(0..<6, id: \.self) { place in
                Text(digits.indices.contains(place) ? digits[place] : " ")
                    .font(.custom(Tokens.Fonts.family, size: 26, relativeTo: .title).weight(.semibold)).monospacedDigit()
                    .frame(maxWidth: 46, minHeight: 58)
                    .background(Tokens.Colors.fill, in: RoundedRectangle(cornerRadius: 14))
                    .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(isTyping && place == digits.count ? Tokens.Colors.accent : .clear, lineWidth: 2))
            }
        }
        .accessibilityHidden(true)
        .overlay {
            TextField(L("여섯 자리 코드"), text: Bindable(model).typedCode)
                .textFieldStyle(.plain)
                .foregroundStyle(.clear)
                .tint(.clear)
                // A marked text would still be seen. Below 0.01 the field takes no touches any more.
                .opacity(0.02)
                .focused($isTyping)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .contentShape(Rectangle())
                .disabled(model.role != nil)
                .onSubmit { Task { await model.join() } }
            #if os(iOS)
                .keyboardType(.numberPad)
                .textContentType(.oneTimeCode)
            #endif
        }
    }

    /// The code of a room is filled in; every other link of Moment Cut opens what it is for.
    private func scanned(_ text: String) {
        scans = false
        if case .duo(let code) = TogetherModel.destination(text) { model.open(code: code) } else { Task { await app.open(text) } }
    }
}
