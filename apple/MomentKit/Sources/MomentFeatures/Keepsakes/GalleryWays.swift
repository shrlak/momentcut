import Foundation
import MomentServices

/// The ways out of 갤러리 that need more than the gallery itself: paper, and the connection to another phone.
extension AppModel {
    /// 인쇄
    public func print(_ photo: GalleryPhoto) async {
        _ = await stripPrint.print(layout: photo.layout, picture: { library.data(photo).flatMap { devices.images.decode($0) } })
    }
    /// QR로 보내기. The window with the code calls `open()`, and `end()` when it closes.
    public func qrSend(_ photo: GalleryPhoto) -> QRSendModel {
        QRSendModel(rooms: rooms, network: devices.network, system: devices.system, edition: { photo.edition.isEmpty ? "basic" : photo.edition }, files: { [library] in
            guard let data = library.data(photo) else { return [] }
            return [SendFile(name: "momentcut-\(AppText.stamp(photo.date))." + (photo.type == "image/png" ? "png" : "jpg"), type: photo.type, data: data)]
        })
    }
}
