import SwiftUI
import PhotosUI

struct PhotoView: View {
    @Environment(BannerCenter.self) private var banners

    @Binding var photos: [UIImage]
    @Binding var isReviewing: Bool

    @State private var camera = CameraModel.shared
    @State private var zoomStart: CGFloat = 1
    @State private var pickerItems: [PhotosPickerItem] = []
    @State private var selectedIndex = 0
    @State private var result: IdentifyResult?
    @State private var isIdentifying = false

    private let maxPhotos = 5

    private var remaining: Int {
        maxPhotos - photos.count
    }

    private var selectedPhoto: UIImage? {
        photos.indices.contains(selectedIndex) ? photos[selectedIndex] : nil
    }

    var body: some View {
        Group {
            if !isReviewing {
                cameraView
            } else {
                reviewView
            }
        }
        .task {
            await camera.prepare()
            guard !Task.isCancelled else {
                return
            }
            camera.start()
            camera.setZoom(zoomStart)
            await SpeciesClassifier.shared.warmUp()
        }
        .onDisappear {
            camera.stop()
        }
        .onChange(of: pickerItems) {
            Task {
                await loadPicked()
            }
        }
        .navigationDestination(item: $result) {
            result in
            
            IdentifyResultsPage(result: result, photos: photos)
        }
    }

    // MARK: Content

    private var cameraView: some View {
        VStack(spacing: Size.large) {
            ZStack {
                Color.surface
                if camera.isAuthorized == true && camera.isReady {
                    CameraPreview(view: camera.previewView)
                } else if camera.isAuthorized == false {
                    Text("Camera access is off. Enable it in Settings, or pick photos from your library")
                        .font(.manropeMedium(Font.body))
                        .foregroundStyle(Color.textSecondary)
                        .multilineTextAlignment(.center)
                        .padding(Size.large)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .clipShape(RoundedRectangle(cornerRadius: Radius.card))
            .gesture(
                MagnifyGesture()
                    .onChanged {
                        value in
                        
                        camera.setZoom(zoomStart * value.magnification)
                    }
                    .onEnded {
                        _ in
                        
                        zoomStart = camera.zoom
                    }
            )
            .overlay(alignment: .bottom) {
                if camera.isAuthorized == true && camera.zoom > 1 {
                    Text(String(format: "%.1fx", camera.zoom))
                        .font(.manropeBold(Font.caption))
                        .foregroundStyle(Color.onImage)
                        .padding(.horizontal, Size.medium)
                        .padding(.vertical, Size.extraSmall)
                        .background(Capsule().fill(Color.overlay))
                        .padding(Size.medium)
                }
            }
            .overlay(alignment: .topTrailing) {
                if camera.isAuthorized == true {
                    flashButton
                }
            }
            
            controls
            
            if Demo.isOn {
                HStack(spacing: Size.small) {
                    CustomButton("Example 1", isOutlined: true) {
                        tryExample("example-photo-1")
                    }
                    CustomButton("Example 2", isOutlined: true) {
                        tryExample("example-photo-2")
                    }
                }
            }
        }
    }

    private var flashButton: some View {
        Button {
            camera.isFlashOn.toggle()
        } label: {
            Image(systemName: camera.isFlashOn ? "bolt.fill" : "bolt.slash.fill")
                .font(.system(size: Size.iconInline, weight: .semibold))
                .foregroundStyle(Color.onImage)
                .frame(width: Size.tapTarget, height: Size.tapTarget)
                .background(Circle().fill(Color.overlay))
        }
        .padding(Size.medium)
    }

    private var controls: some View {
        HStack {
            libraryButton
            Spacer()
            shutterButton
            Spacer()
            Color.clear
                .frame(width: Size.tapTarget, height: Size.tapTarget)
        }
    }

    private var libraryButton: some View {
        PhotosPicker(
            selection: $pickerItems,
            maxSelectionCount: max(remaining, 1),
            matching: .images
        ) {
            Image(systemName: "photo.on.rectangle")
                .font(.system(size: Size.iconFeature))
                .foregroundStyle(Color.textPrimary)
                .frame(width: Size.tapTarget, height: Size.tapTarget)
        }
        .disabled(remaining == 0)
    }

    private var shutterButton: some View {
        Button(action: takePhoto) {
            Circle()
                .fill(Color.accent)
                .frame(width: Size.shutter, height: Size.shutter)
                .overlay {
                    Circle().strokeBorder(Color.surface, lineWidth: 4)
                }
                .padding(Size.extraSmall)
                .overlay {
                    Circle().strokeBorder(Color.accent, lineWidth: 2)
                }
        }
        .disabled(camera.isAuthorized != true || camera.isCapturing || remaining == 0)
        .opacity(camera.isAuthorized != true || remaining == 0 ? 0.4 : 1)
    }

    private var reviewView: some View {
        VStack(spacing: Size.medium) {
            Color.surface
                .overlay {
                    if let photo = selectedPhoto {
                        Image(uiImage: photo)
                            .resizable()
                            .scaledToFill()
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .clipShape(RoundedRectangle(cornerRadius: Radius.card))

            thumbnailStrip

            Text("\(photos.count) of \(maxPhotos) photos")
                .font(.manropeRegular(Font.bodySmall))
                .monospacedDigit()
                .foregroundStyle(Color.textSecondary)
                .frame(maxWidth: .infinity, alignment: .leading)

            CustomButton(isIdentifying ? "Identifying" : "Identify", action: identify)
                .disabled(isIdentifying)
                .opacity(isIdentifying ? 0.4 : 1)

            HStack(spacing: Size.small) {
                CustomButton("Retake", color: Color.textPrimary, action: retake)
                if remaining > 0 {
                    CustomButton("Add another") {
                        isReviewing = false
                    }
                }
            }
        }
    }

    private var thumbnailStrip: some View {
        ScrollView(.horizontal) {
            HStack(spacing: Size.small) {
                ForEach(photos.indices, id: \.self) {
                    index in
                    
                    thumbnail(index)
                }
            }
            .padding(Size.small)
        }
        .scrollIndicators(.hidden)
    }

    private func thumbnail(_ index: Int) -> some View {
        let isSelected = index == selectedIndex

        return Button {
            selectedIndex = index
        } label: {
            Image(uiImage: photos[index])
                .resizable()
                .scaledToFill()
                .frame(width: Size.photoThumb, height: Size.photoThumb)
                .clipShape(RoundedRectangle(cornerRadius: Radius.tile))
                .overlay {
                    RoundedRectangle(cornerRadius: Radius.tile)
                        .strokeBorder(isSelected ? Color.accent : Color.border, lineWidth: isSelected ? 3 : 1)
                }
        }
        .overlay(alignment: .topTrailing) {
            Button {
                removePhoto(at: index)
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: Font.caption, weight: .bold))
                    .foregroundStyle(Color.onImage)
                    .frame(width: Size.extraExtraLarge, height: Size.extraExtraLarge)
                    .background(Circle().fill(Color.overlayStrong))
            }
            .offset(x: Size.small, y: -Size.small)
        }
    }

    // MARK: Helpers
    
    private func tryExample(_ name: String) {
        guard
            remaining > 0,
            let url = Bundle.main.url(forResource: name, withExtension: "avif"),
            let image = UIImage(contentsOfFile: url.path)
        else {
            return
        }
        photos.append(image)
        selectedIndex = photos.count - 1
        isReviewing = true
    }

    private func identify() {
        guard !isIdentifying else {
            return
        }
        isIdentifying = true

        Task {
            defer {
                isIdentifying = false
            }

            do {
                result = try await SpeciesClassifier.shared.identify(photos)
            } catch {
                print("Identify error:", error)
                banners.show("Couldn't identify", style: .failure)
            }
        }
    }

    private func takePhoto() {
        Task {
            guard let image = await camera.capture() else {
                return
            }
            photos.append(image)
            selectedIndex = photos.count - 1
            isReviewing = true
        }
    }

    private func loadPicked() async {
        for item in pickerItems {
            guard photos.count < maxPhotos else {
                break
            }
            guard
                let data = try? await item.loadTransferable(type: Data.self),
                let image = UIImage(data: data)
            else {
                continue
            }
            photos.append(image)
        }

        if !photos.isEmpty {
            selectedIndex = photos.count - 1
            isReviewing = true
        }
        pickerItems = []
    }

    private func removePhoto(at index: Int) {
        photos.remove(at: index)
        if index < selectedIndex {
            selectedIndex -= 1
        }
        selectedIndex = max(0, min(selectedIndex, photos.count - 1))
        if photos.isEmpty {
            isReviewing = false
        }
    }

    private func retake() {
        guard photos.indices.contains(selectedIndex) else {
            return
        }
        removePhoto(at: selectedIndex)
        isReviewing = false
    }
}
