import SwiftUI
import AVFoundation

/// SwiftUI wrapper around `AVCaptureMetadataOutput`.
/// `.capture` returns the first code scanned (setup). `.match` only fires when the
/// scanned code equals the saved payload (ringing mission).
struct BarcodeScannerView: UIViewControllerRepresentable {

    enum Mode: Equatable {
        case capture
        case match(String)
    }

    var mode: Mode
    var onResult: (String) -> Void

    func makeUIViewController(context: Context) -> ScannerViewController {
        let vc = ScannerViewController()
        vc.handler = context.coordinator
        return vc
    }

    func updateUIViewController(_ vc: ScannerViewController, context: Context) {}

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    final class Coordinator: ScannerDelegate {
        private let parent: BarcodeScannerView
        private var finished = false

        init(_ parent: BarcodeScannerView) { self.parent = parent }

        func scanner(didFind code: String) {
            guard !finished else { return }
            switch parent.mode {
            case .capture:
                finished = true
                Haptics.notify(.success)
                parent.onResult(code)
            case .match(let target):
                if code == target {
                    finished = true
                    Haptics.notify(.success)
                    parent.onResult(code)
                } else {
                    Haptics.impact(.rigid, intensity: 0.6)
                }
            }
        }
    }
}

// MARK: - UIKit controller

protocol ScannerDelegate: AnyObject {
    func scanner(didFind code: String)
}

final class ScannerViewController: UIViewController, AVCaptureMetadataOutputObjectsDelegate {

    weak var handler: ScannerDelegate?

    private let session = AVCaptureSession()
    private var previewLayer: AVCaptureVideoPreviewLayer?
    private let sessionQueue = DispatchQueue(label: "com.scanwake.camera")

    private let supportedTypes: [AVMetadataObject.ObjectType] = [
        .ean8, .ean13, .upce, .code39, .code93, .code128,
        .itf14, .interleaved2of5, .qr, .pdf417, .aztec, .dataMatrix
    ]

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black
        requestAccessAndConfigure()
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        previewLayer?.frame = view.layer.bounds
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        sessionQueue.async { [session] in
            if session.isRunning { session.stopRunning() }
        }
    }

    private func requestAccessAndConfigure() {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            configure()
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { [weak self] granted in
                DispatchQueue.main.async {
                    granted ? self?.configure() : self?.showDenied()
                }
            }
        default:
            showDenied()
        }
    }

    private func configure() {
        guard
            let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back)
                ?? AVCaptureDevice.default(for: .video),
            let input = try? AVCaptureDeviceInput(device: device),
            session.canAddInput(input)
        else {
            showDenied()
            return
        }
        session.addInput(input)

        let output = AVCaptureMetadataOutput()
        guard session.canAddOutput(output) else { showDenied(); return }
        session.addOutput(output)
        output.setMetadataObjectsDelegate(self, queue: .main)
        // Only request types the hardware actually offers to avoid a runtime trap.
        output.metadataObjectTypes = supportedTypes.filter { output.availableMetadataObjectTypes.contains($0) }

        let preview = AVCaptureVideoPreviewLayer(session: session)
        preview.videoGravity = .resizeAspectFill
        preview.frame = view.layer.bounds
        view.layer.addSublayer(preview)
        previewLayer = preview

        sessionQueue.async { [session] in
            if !session.isRunning { session.startRunning() }
        }
    }

    private func showDenied() {
        let label = UILabel()
        label.numberOfLines = 0
        label.textAlignment = .center
        label.textColor = .white
        label.text = "CAMERA ACCESS REQUIRED\n\nEnable the camera in Settings to use the Barcode mission."
        label.font = .monospacedSystemFont(ofSize: 15, weight: .bold)
        label.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(label)
        NSLayoutConstraint.activate([
            label.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            label.centerYAnchor.constraint(equalTo: view.centerYAnchor),
            label.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 32),
            label.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -32)
        ])
    }

    func metadataOutput(
        _ output: AVCaptureMetadataOutput,
        didOutput metadataObjects: [AVMetadataObject],
        from connection: AVCaptureConnection
    ) {
        guard
            let object = metadataObjects.first as? AVMetadataMachineReadableCodeObject,
            let value = object.stringValue
        else { return }
        handler?.scanner(didFind: value)
    }
}

// MARK: - Reusable scanner overlay (reticle)

struct ScannerReticle: View {
    var tint: Color = Theme.hazard
    var body: some View {
        GeometryReader { geo in
            let side = min(geo.size.width, geo.size.height) * 0.68
            ZStack {
                Color.black.opacity(0.45)
                    .mask {
                        Rectangle()
                            .overlay {
                                RoundedRectangle(cornerRadius: 20)
                                    .frame(width: side, height: side)
                                    .blendMode(.destinationOut)
                            }
                            .compositingGroup()
                    }
                RoundedRectangle(cornerRadius: 20)
                    .stroke(tint, lineWidth: 3)
                    .frame(width: side, height: side)
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }
}
