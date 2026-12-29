import AVFoundation
import MomentFeatures
import MomentServices
import SwiftUI
import Vision

/// QR 비추기 as a window of its own: whatever Moment Cut link it finds is opened.
struct ScannerSheet: View {
    @Environment(AppModel.self) private var app

    var body: some View {
        NavigationStack {
            ScannerPage { text in Task { await app.open(text) } }
                .sheetBar(L("QR 비추기")) { app.closeSheet() }
        }
        .modifier(SheetSize(width: 480, height: 600))
    }
}

/// The camera that looks for a QR code, and a button for a link that was copied.
struct ScannerPage: View {
    let found: (String) -> Void
    @State private var scanner = QRScanner()
    @State private var problem: QRScanner.Problem?
    @Environment(\.openURL) private var openURL
    @Environment(\.place) private var place

    var body: some View {
        VStack(spacing: Tokens.Space.xl) {
            ZStack {
                if let problem { failed(problem) } else { ScannerPicture(session: scanner.session) }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(problem == nil ? Tokens.Colors.filmCell : .clear, in: RoundedRectangle(cornerRadius: Tokens.Radius.picture))
            .clipShape(RoundedRectangle(cornerRadius: Tokens.Radius.picture))
            .accessibilityElement(children: problem == nil ? .ignore : .contain)
            .accessibilityLabel(L("QR을 찾는 카메라"))
            VStack(spacing: Tokens.Space.m) {
                Text(L("Moment Cut의 QR을 비추거나, 복사한 링크를 붙여 넣어요")).type(.body).foregroundStyle(Tokens.Colors.ink2).multilineTextAlignment(.center)
                PasteButton(payloadType: String.self) { texts in
                    if let text = texts.first { found(text) }
                }
                .buttonBorderShape(.capsule)
            }
        }
        .padding(.horizontal, place.margin)
        .padding(.vertical, Tokens.Space.l)
        .task { problem = await scanner.start { found($0) } }
        .onDisappear { scanner.stop() }
    }

    private func failed(_ problem: QRScanner.Problem) -> some View {
        Nothing(head: L("카메라를 켤 수 없어요"), text: problem == .denied ? L("설정에서 카메라를 허용해 주세요.") : L("카메라를 찾지 못했어요. 링크를 붙여 넣어 주세요.")) {
            if problem == .denied { Button(L("설정 열기")) { openURL(Self.settings) }.buttonStyle(.main) }
        }
    }
    private static var settings: URL {
        #if os(macOS)
        URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Camera")!
        #else
        URL(string: UIApplication.openSettingsURLString)!
        #endif
    }
}

/// Reads QR codes from the camera, a few times a second, and reports the first one.
final class QRScanner: NSObject, AVCaptureVideoDataOutputSampleBufferDelegate, @unchecked Sendable {
    enum Problem { case denied, missing }
    let session = AVCaptureSession()
    private let queue = DispatchQueue(label: "scanner")
    // Only touched on `queue`.
    private var last = 0.0
    private var report: (@MainActor (String) -> Void)?

    func start(_ found: @escaping @MainActor (String) -> Void) async -> Problem? {
        guard await AVCaptureDevice.requestAccess(for: .video) else { return .denied }
        return await withCheckedContinuation { answer in
            queue.async { [self] in
                report = found
                if session.inputs.isEmpty {
                    guard let camera = Self.camera, let input = try? AVCaptureDeviceInput(device: camera), session.canAddInput(input) else { return answer.resume(returning: .missing) }
                    let output = AVCaptureVideoDataOutput()
                    output.setSampleBufferDelegate(self, queue: queue)
                    session.beginConfiguration()
                    session.addInput(input)
                    if session.canAddOutput(output) { session.addOutput(output) }
                    session.commitConfiguration()
                }
                session.startRunning()
                answer.resume(returning: nil)
            }
        }
    }
    func stop() { queue.async { [self] in report = nil; if session.isRunning { session.stopRunning() } } }

    private static var camera: AVCaptureDevice? {
        #if os(iOS)
        if let back = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back) { return back }
        #endif
        return AVCaptureDevice.default(for: .video)
    }

    func captureOutput(_ output: AVCaptureOutput, didOutput sample: CMSampleBuffer, from connection: AVCaptureConnection) {
        let now = ProcessInfo.processInfo.systemUptime
        guard now - last > 0.2, let picture = sample.imageBuffer else { return }
        last = now
        let request = VNDetectBarcodesRequest()
        request.symbologies = [.qr]
        try? VNImageRequestHandler(cvPixelBuffer: picture, options: [:]).perform([request])
        guard let text = request.results?.compactMap(\.payloadStringValue).first, let report else { return }
        self.report = nil
        Task { @MainActor in report(text) }
    }
}

/// The running picture of the scanner.
private struct ScannerPicture {
    let session: AVCaptureSession

    #if os(macOS)
    final class Screen: NSView {
        let video = AVCaptureVideoPreviewLayer()
        init(_ session: AVCaptureSession) {
            super.init(frame: .zero)
            wantsLayer = true
            video.session = session
            video.videoGravity = .resizeAspectFill
            layer?.addSublayer(video)
        }
        @available(*, unavailable) required init?(coder: NSCoder) { nil }
        override func layout() { super.layout(); video.frame = bounds }
    }
    #else
    final class Screen: UIView {
        let video = AVCaptureVideoPreviewLayer()
        private var level: AVCaptureDevice.RotationCoordinator?
        init(_ session: AVCaptureSession) {
            super.init(frame: .zero)
            video.session = session
            video.videoGravity = .resizeAspectFill
            layer.addSublayer(video)
        }
        @available(*, unavailable) required init?(coder: NSCoder) { nil }
        override func layoutSubviews() {
            super.layoutSubviews()
            video.frame = bounds
            turn()
        }
        /// Upright on an iPad that lies on its side.
        func turn() {
            if level == nil, let input = video.session?.inputs.first as? AVCaptureDeviceInput { level = AVCaptureDevice.RotationCoordinator(device: input.device, previewLayer: video) }
            guard let angle = level?.videoRotationAngleForHorizonLevelPreview, let connection = video.connection, connection.isVideoRotationAngleSupported(angle) else { return }
            connection.videoRotationAngle = angle
        }
    }
    #endif
}

#if os(macOS)
extension ScannerPicture: NSViewRepresentable {
    func makeNSView(context: Context) -> Screen { Screen(session) }
    func updateNSView(_ view: Screen, context: Context) {}
}
#else
extension ScannerPicture: UIViewRepresentable {
    func makeUIView(context: Context) -> Screen { Screen(session) }
    func updateUIView(_ view: Screen, context: Context) { view.turn() }
}
#endif
