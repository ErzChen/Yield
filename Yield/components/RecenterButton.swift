import SwiftUI

struct RecenterButton: View {
    @Binding var isFollowing: Bool

    var body: some View {
        Button {
            isFollowing = true
        } label: {
            Image(systemName: isFollowing ? "location.fill" : "location")
                .font(.system(size: Size.iconNav))
                .foregroundStyle(Color.accent)
                .frame(width: Size.tapTarget, height: Size.tapTarget)
                .background(Color.surface, in: Circle())
                .appShadow()
        }
    }
}
