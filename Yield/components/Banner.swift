import SwiftUI

enum BannerStyle {
    case success
    case failure
    case info
    
    var symbol: String {
        switch self {
        case .success: return "checkmark.circle.fill"
        case .failure: return "exclamationmark.triangle.fill"
        case .info: return "info.circle.fill"
        }
    }
    
    var color: Color {
        switch self {
        case .success: return Color.success
        case .failure: return Color.failure
        case .info: return Color.textPrimary
        }
    }
}

struct Banner: Identifiable {
    let id = UUID()
    let message: String
    let style: BannerStyle
}

struct BannerView: View {
    @Environment(BannerCenter.self) private var banners

    let banner: Banner
    
    var body: some View {
        HStack(spacing: Size.small) {
            Image(systemName: banner.style.symbol)
                .foregroundStyle(banner.style.color)
            Text(banner.message)
                .foregroundStyle(Color.textPrimary)
        }
        .font(.manropeBold(Font.body))
        .padding(Size.medium)
        .frame(maxWidth: .infinity, alignment: .leading)
        .bordered(.surface, Radius.tile)
        .appShadow()
        .contentShape(Rectangle())
        .onTapGesture { banners.dismiss() }
    }
}

@MainActor
@Observable
final class BannerCenter {
    var current: Banner?
    @ObservationIgnored private var hideTask: Task<Void, Never>?

    func show(_ message: String, style: BannerStyle = .success) {
        hideTask?.cancel()
        current = Banner(message: message, style: style)
        hideTask = Task {
            try? await Task.sleep(for: .seconds(2))
            guard !Task.isCancelled else {
                return
            }
            current = nil
        }
    }

    func dismiss() {
        hideTask?.cancel()
        current = nil
    }
}
