import MomentEngine
import MomentFeatures
import MomentServices
import SwiftUI

/// 설정 › 사진과 저장 › 날짜·날씨 도장: what is printed on every finished strip.
struct StampPage: View {
    @Bindable var model: StampModel
    @State private var city = ""
    @State private var temperature = ""
    @Environment(\.place) private var place

    var body: some View {
        SettingsBody(L("날짜·날씨 도장")) {
            SettingsRows {
                SettingsToggle(name: L("날짜·날씨 도장"), isOn: $model.isOn)
                if model.isOn {
                    SettingsToggle(name: L("날짜"), isOn: $model.showsDate)
                    spot
                }
            }
            if model.isOn {
                OptionGroup(L("날씨")) {
                    SettingsRows {
                        SettingsToggle(name: L("날씨도 찍기"), isOn: $model.showsWeather)
                        SettingsToggle(name: L("도시도 찍기"), isOn: $model.showsCity)
                    }
                }
                if model.showsWeather || model.showsCity { source }
            }
        }
        .animation(Tokens.Motion.fade, value: model.isOn)
        .animation(Tokens.Motion.fade, value: model.usesPlace)
        .onAppear { city = model.city; temperature = model.temperature.map { String($0) } ?? "" }
        .onChange(of: city) { model.city = city }
        .onChange(of: temperature) { model.setTemperature(temperature) }
    }

    private var spot: some View {
        Line(name: L("위치")) {
            ValueMenu(text: StampModel.name(model.place)) {
                Picker(L("위치"), selection: $model.place) {
                    ForEach(StampModel.places, id: \.self) { Text(StampModel.name($0)).tag($0) }
                }
                .pickerStyle(.inline)
            }
        }
        .frame(minHeight: place.row)
    }

    private var source: some View {
        VStack(alignment: .leading, spacing: Tokens.Space.m) {
            Segments(L("날씨"), [(false, L("직접 입력")), (true, L("내 위치로"))], value: $model.usesPlace, full: true)
            if model.usesPlace { fromPlace } else { typed }
        }
    }

    @ViewBuilder private var typed: some View {
        if model.showsCity { SettingsEntry(name: L("도시"), text: $city) }
        if model.showsWeather {
            Line(name: L("하늘")) {
                ValueMenu(text: StampModel.name(model.sky)) {
                    Picker(L("하늘"), selection: $model.sky) {
                        Text(StampModel.name(nil)).tag(Sky?.none)
                        ForEach(StampModel.skies, id: \.self) { Text(StampModel.name($0)).tag(Sky?.some($0)) }
                    }
                    .pickerStyle(.inline)
                }
            }
            SettingsEntry(name: L("온도 (°C)"), text: $temperature, keys: .number)
        }
        SettingsNote(model.typedText)
    }

    @ViewBuilder private var fromPlace: some View {
        Text(model.searchText).type(.body).contentTransition(.opacity).animation(Tokens.Motion.fade, value: model.searchText)
        HStack(spacing: Tokens.Space.xl) {
            Button(L("위치로 가져오기"), systemImage: "location") { Task { await model.locate() } }.disabled(model.isSearching)
            if case .failed(_, isDenied: true) = model.search { Button(L("설정 열기")) { model.openSettings() } }
        }
        .buttonStyle(.quiet)
        SettingsNote(model.privacyText)
        SettingsNote(model.creditText)
    }
}
