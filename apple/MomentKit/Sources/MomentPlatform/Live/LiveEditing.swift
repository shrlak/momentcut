#if canImport(CoreLocation) && canImport(SwiftUI) && (os(iOS) || os(macOS))
import CoreLocation
import Foundation
import MomentFeatures
#if os(iOS)
import CoreMotion
import UIKit
#else
import AppKit
#endif

/// Where the device is, once and roughly.
@MainActor public final class LiveLocation: NSObject, LocationDevice, CLLocationManagerDelegate {
    private typealias Place = Result<(latitude: Double, longitude: Double), LocationProblem>
    private var manager: CLLocationManager?
    private var waiting: [CheckedContinuation<Place, Never>] = []
    private var limit: Task<Void, Never>?
    public override init() {}

    public func place() async throws(LocationProblem) -> (latitude: Double, longitude: Double) {
        let answer: Place = await withCheckedContinuation { done in
            waiting.append(done)
            if waiting.count == 1 { look() }
        }
        return try answer.get()
    }
    private func look() {
        let manager = self.manager ?? CLLocationManager()
        if self.manager == nil {
            manager.delegate = self
            manager.desiredAccuracy = kCLLocationAccuracyKilometer
            self.manager = manager
        }
        switch manager.authorizationStatus {
        case .notDetermined: manager.requestWhenInUseAuthorization()
        case .denied, .restricted: end(.failure(.denied))
        default:
            if let known = manager.location, found(known) { return }
            limit?.cancel()
            limit = Task { [weak self] in
                try? await Task.sleep(for: .seconds(12))
                if !Task.isCancelled { self?.end(.failure(.notFound)) }
            }
            manager.requestLocation()
        }
    }
    /// At most 10 minutes old is good enough.
    private func found(_ place: CLLocation) -> Bool {
        guard place.horizontalAccuracy >= 0, place.timestamp.timeIntervalSinceNow > -600 else { return false }
        end(.success((latitude: place.coordinate.latitude, longitude: place.coordinate.longitude)))
        return true
    }
    private func end(_ answer: Place) {
        limit?.cancel(); limit = nil
        let all = waiting
        waiting = []
        all.forEach { $0.resume(returning: answer) }
    }

    public nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let isAnswered = manager.authorizationStatus != .notDetermined
        MainActor.assumeIsolated { if isAnswered, !waiting.isEmpty { look() } }
    }
    public nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let place = locations.last else { return }
        MainActor.assumeIsolated { _ = found(place) }
    }
    public nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: any Error) {
        let problem: LocationProblem = (error as? CLError)?.code == .denied ? .denied : .notFound
        MainActor.assumeIsolated { end(.failure(problem)) }
    }
}

/// How the device is held.
@MainActor public final class LiveMotion: MotionSensor {
    public init() {}
    #if os(iOS)
    private let manager = CMMotionManager()
    public var isAvailable: Bool { manager.isDeviceMotionAvailable }
    public func start(_ report: @escaping @MainActor (_ side: Double, _ front: Double) -> Void) {
        guard isAvailable else { return }
        manager.deviceMotionUpdateInterval = 1 / 30
        manager.startDeviceMotionUpdates(to: .main) { motion, _ in
            guard let attitude = motion?.attitude else { return }
            let roll = attitude.roll * 180 / .pi, pitch = attitude.pitch * 180 / .pi
            MainActor.assumeIsolated {
                // The sensor counts from the upright phone, the picture turns with the screen.
                let screen = Front.window?.windowScene?.effectiveGeometry.interfaceOrientation ?? .portrait
                switch screen {
                case .landscapeRight: report(pitch, -roll)
                case .landscapeLeft: report(-pitch, roll)
                case .portraitUpsideDown: report(-roll, -pitch)
                default: report(roll, pitch)
                }
            }
        }
    }
    public func stop() { manager.stopDeviceMotionUpdates() }
    #else
    public let isAvailable = false
    public func start(_ report: @escaping @MainActor (_ side: Double, _ front: Double) -> Void) {}
    public func stop() {}
    #endif
}

@MainActor public final class LivePasteboard: PasteboardDevice {
    public init() {}
    public func copy(png: Data) -> Bool {
        guard !png.isEmpty else { return false }
        #if os(iOS)
        UIPasteboard.general.setData(png, forPasteboardType: "public.png")
        return true
        #else
        NSPasteboard.general.clearContents()
        return NSPasteboard.general.setData(png, forType: .png)
        #endif
    }
}
#endif
