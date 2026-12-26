@preconcurrency import AVFoundation
import UIKit
import Observation

final class PhotoCaptureDelegate: NSObject, AVCapturePhotoCaptureDelegate {
    private let onFinish: (UIImage?) -> Void

    init(onFinish: @escaping (UIImage?) -> Void) {
        self.onFinish = onFinish
    }

    func photoOutput(
        _ output: AVCapturePhotoOutput,
        didFinishProcessingPhoto photo: AVCapturePhoto,
        error: Error?
    ) {
        guard
            error == nil,
            let data = photo.fileDataRepresentation(),
            let image = UIImage(data: data)
        else {
            onFinish(nil)
            return
        }
        onFinish(image)
    }
}

@MainActor
@Observable
final class CameraModel {
    static let shared = CameraModel()

    var isAuthorized: Bool? = nil
    var isReady = false
    var isFlashOn = false
    var isCapturing = false
    var zoom: CGFloat = 1
    
    @ObservationIgnored let session = AVCaptureSession()
    @ObservationIgnored private let output = AVCapturePhotoOutput()
    @ObservationIgnored private let sessionQueue = DispatchQueue(label: "yield.camera.session")
    @ObservationIgnored private var activeDelegate: PhotoCaptureDelegate?
    @ObservationIgnored let previewView = PreviewView()
    @ObservationIgnored private var device: AVCaptureDevice?
    
    func prepare() async {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            isAuthorized = true
        case .notDetermined:
            isAuthorized = await AVCaptureDevice.requestAccess(for: .video)
        default:
            isAuthorized = false
        }
        
        guard isAuthorized == true else {
            return
        }
        
        await configureSession()
        isReady = true
    }
    
    private func configureSession() async {
        let session = session
        let output = output

        device = await withCheckedContinuation {
            (continuation: CheckedContinuation<AVCaptureDevice?, Never>) in

            sessionQueue.async {
                continuation.resume(returning: Self.configure(session, output))
            }
        }

        if previewView.previewLayer.session == nil {
            previewView.previewLayer.videoGravity = .resizeAspectFill
            previewView.previewLayer.session = session
        }
    }

    nonisolated private static func configure(
        _ session: AVCaptureSession,
        _ output: AVCapturePhotoOutput
    ) -> AVCaptureDevice? {
        if let input = session.inputs.first as? AVCaptureDeviceInput {
            return input.device
        }

        session.beginConfiguration()
        defer {
            session.commitConfiguration()
        }
        session.sessionPreset = .photo

        guard
            let device = AVCaptureDevice.default(
                .builtInWideAngleCamera,
                for: .video,
                position: .back
            ),
            let input = try? AVCaptureDeviceInput(device: device),
            session.canAddInput(input),
            session.canAddOutput(output)
        else {
            return nil
        }

        session.addInput(input)
        session.addOutput(output)
        return device
    }
    
    func start() {
        let session = session
        
        sessionQueue.async {
            if !session.isRunning {
                session.startRunning()
            }
        }
    }
    
    func stop() {
        let session = session
        
        sessionQueue.async {
            if session.isRunning {
                session.stopRunning()
            }
        }
    }
    
    func capture() async -> UIImage? {
        guard
            isAuthorized == true,
            !isCapturing,
            let connection = output.connection(with: .video),
            connection.isActive,
            connection.isEnabled
        else {
            return nil
        }
        isCapturing = true
        defer {
            isCapturing = false
        }

        let settings = AVCapturePhotoSettings()

        if isFlashOn, output.supportedFlashModes.contains(.on) {
            settings.flashMode = .on
        } else {
            settings.flashMode = .off
        }

        let image: UIImage? = await withCheckedContinuation {
            continuation in

            let delegate = PhotoCaptureDelegate {
                image in

                continuation.resume(returning: image)
            }
            activeDelegate = delegate
            output.capturePhoto(with: settings, delegate: delegate)
        }

        activeDelegate = nil
        return image
    }
    
    func setZoom(_ factor: CGFloat) {
        guard let device else {
            return
        }
        
        let limit = min(device.maxAvailableVideoZoomFactor, 5)
        let clamped = min(max(factor, 1), limit)
        zoom = clamped
        
        sessionQueue.async {
            guard (try? device.lockForConfiguration()) != nil else {
                return
            }
            device.videoZoomFactor = clamped
            device.unlockForConfiguration()
        }
    }
}
