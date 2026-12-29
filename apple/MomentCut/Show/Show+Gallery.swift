#if DEBUG
import MomentFeatures
import MomentServices

extension ShowRoom {
    /// Three albums with the photos of the gallery. They go straight into the store, because making one needs a plan.
    @MainActor private static func makeAlbums(_ app: AppModel) {
        let photos = app.gallery.photos
        for (name, cover, places) in [("우리 가족", 0, [0, 1, 3, 4, 5]), ("친구들", 1, [4, 5]), ("여행", 2, [3, 2, 1])] {
            let chosen = Set(places.filter(photos.indices.contains).map { photos[$0].id })
            _ = app.albums.store.create(name: name, cover: Album.covers[cover], photos: chosen)
        }
    }
    @MainActor private static func openPhoto(_ app: AppModel) {
        app.select(.gallery)
        if let photo = app.gallery.photos.first { app.gallery.open(photo.id) }
    }

    @MainActor static var gallery: [Scene] {
        [
            Scene("gallery") { $0.select(.gallery) },
            Scene("gallery-empty", hasContent: false) { $0.select(.gallery) },
            Scene("photo") { openPhoto($0) },
            Scene("photo-delete") { app in
                app.select(.gallery)
                // It waits for the answer.
                if let photo = app.gallery.photos.first { Task { await app.gallery.delete(photo.id) } }
            },
            Scene("albums") { app in makeAlbums(app); app.select(.gallery) },
            Scene("album", rest: 0.5) { app in
                makeAlbums(app)
                app.select(.gallery)
                if let album = app.albums.items.last { app.show(.album(album.id)) }
            },
            Scene("album-add", rest: 0.5) { app in makeAlbums(app); app.select(.gallery) },
            Scene("gifts") { $0.select(.gallery) },
        ]
    }
}
#endif
