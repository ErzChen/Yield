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
    var isAuthorized: Bool? = nil
    var isFlashOn = false
    var isCapturing = false
    var zoom: CGFloat = 1
    
    @ObservationIgnored let session = AVCaptureSession()
    @ObservationIgnored private let output = AVCapturePhotoOutput()
    @ObservationIgnored private let sessionQueue = DispatchQueue(label: "yield.camera.session")
    @ObservationIgnored private var activeDelegate: PhotoCaptureDelegate?
    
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
        
        configureSession()
    }
    
    private func configureSession() {
        guard session.inputs.isEmpty else {
            return
        }
        
        session.beginConfiguration()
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
            session.commitConfiguration()
            return
        }
        
        session.addInput(input)
        session.addOutput(output)
        session.commitConfiguration()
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
        guard isAuthorized == true, !isCapturing else {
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
        guard let device = (session.inputs.first as? AVCaptureDeviceInput)?.device else {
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
