import SwiftUI

struct DomainSection: View {
    let onClick: (_ domain: Domain) -> Void
    
    var body: some View {
        Text("Browse by domain")
            .font(.besleyMedium(Font.heading))
            .foregroundStyle(Color.textPrimary)
            .frame(maxWidth: .infinity, alignment: .leading)
        
        LazyVGrid(
            columns: [
                GridItem(.flexible(), spacing: Size.small),
                GridItem(.flexible(), spacing: Size.small)
            ],
            spacing: Size.small
        ) {
            ForEach(domains) {
                domain in
                
                domainCard(domain)
            }
        }
        
        Text("All species")
            .font(.besleyMedium(Font.heading))
            .foregroundStyle(Color.textPrimary)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
    
    // MARK: Content
    
    private func domainCard(_ domain: Domain) -> some View {
        return Button {
            onClick(domain)
        } label: {
            Color.clear
                .frame(maxWidth: .infinity)
                .frame(height: Size.domainHeight)
                .background {
                    Image(domain.image)
                        .resizable()
                        .scaledToFill()
                }
                .overlay {
                    LinearGradient(
                        colors: [.clear, Color.overlayStrong],
                        startPoint: .center,
                        endPoint: .bottom
                    )
                }
                .overlay(alignment: .bottomLeading) {
                    VStack(alignment: .leading) {
                        Text(domain.title)
                            .font(.besleyBold(Font.title))
                        HStack(spacing: Size.extraSmall) {
                            Text("Browse")
                                .font(.manropeBold(Font.label))
                            Image(systemName: "arrow.right")
                                .font(.system(size: Font.label, weight: .bold))
                        }
                    }
                    .foregroundStyle(Color.background)
                    .padding(Size.medium)
                }
                .bordered(.clear, Radius.card)
        }
    }
}
