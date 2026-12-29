import MomentEngine
import MomentPlatform
import SwiftUI

/// The drawn couple that stands in frames without photos.
enum Samples {
    static let couple: [MomentEngine.Picture] = {
        let photos = (1...8).compactMap { Bundle.main.url(forResource: "sample-\($0)", withExtension: "jpg").flatMap { try? Data(contentsOf: $0) }.flatMap { MomentEngine.Picture(data: $0) } }
        return photos.isEmpty ? [] : photos + photos.prefix(1)
    }()
}
