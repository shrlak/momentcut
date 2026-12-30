#if DEBUG
import Foundation
import MomentFeatures
import MomentServices

extension ShowRoom {
    @MainActor static var settings: [Scene] {
        [
            Scene("settings") { app in
                await runs(app, plan: .pro)
                app.select(.settings)
                try? await Task.sleep(for: .seconds(0.3))
                if app.settings.isBesideList { app.settings.page = .shooting }
            },
            Scene("settings-shoot") { await page($0, .shooting) },
            Scene("settings-saving") { await page($0, .saving) },
            Scene("settings-stamp") { app in
                app.stamp.isOn = true; app.stamp.showsWeather = true; app.stamp.showsCity = true
                app.stamp.city = "서울"; app.stamp.sky = .clear; app.stamp.temperature = 3
                await page(app, .saving)
            },
            Scene("settings-sound") { await page($0, .sound) },
            Scene("settings-language") { await page($0, .language) },
            Scene("settings-storage") { await page($0, .storage) },
            Scene("settings-storage-clear") { app in
                await page(app, .storage)
                Task { await app.settings.clearGallery() }
            },
            Scene("settings-about") { await page($0, .info) },
            Scene("settings-licences") { await page($0, .info) },
        ]
    }

    @MainActor private static func page(_ app: AppModel, _ page: SettingsPage) async {
        await runs(app, plan: .pro)
        app.show(.setting(page))
    }

    /// The plan of the drawn person: 프로, which renews in two weeks, or none.
    @MainActor static func runs(_ app: AppModel, plan: Plan) async {
        PreviewServer.changed = ["promo-status": #"{"signedIn":true,"lifetimePro":false}"#]
        if plan == .pro, let shop = app.devices.appStore as? PreviewStoreDevice {
            shop.listed = [StoreTransaction(id: "1", productID: ProductID.pro.rawValue, purchasedAt: Date().addingTimeInterval(-16 * 86_400), expiresAt: Date().addingTimeInterval(14 * 86_400), renews: true, proof: "proof")]
        }
        await app.account.plans.refresh(force: true)
    }
}
#endif
