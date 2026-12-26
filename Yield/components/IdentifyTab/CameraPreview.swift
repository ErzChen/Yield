import SwiftUI
import AVFoundation

struct CameraPreview: UIViewRepresentable {
    let view: PreviewView

    func makeUIView(context: Context) -> PreviewView {
        view.removeFromSuperview()
        return view
    }

    func updateUIView(_ uiView: PreviewView, context: Context) {}
}

final class PreviewView: UIView {
    override class var layerClass: AnyClass {
        AVCaptureVideoPreviewLayer.self
    }

    var previewLayer: AVCaptureVideoPreviewLayer {
        layer as! AVCaptureVideoPreviewLayer
    }
}
