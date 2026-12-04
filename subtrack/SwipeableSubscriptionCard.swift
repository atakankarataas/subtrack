import SwiftUI

struct SwipeableSubscriptionCard: View {
    let subscription: Subscription
    let onDelete: () -> Void

    @State private var offsetX: CGFloat = 0

    private let revealWidth: CGFloat = 72

    var body: some View {
        ZStack(alignment: .trailing) {
            deleteButton
                .padding(.trailing, 4)

            SubscriptionCard(subscription: subscription)
                .offset(x: offsetX)
                .simultaneousGesture(
                    DragGesture(minimumDistance: 20)
                        .onChanged { value in
                            let translation = value.translation.width

                            if translation < 0 {
                                offsetX = max(translation, -revealWidth)
                            } else if offsetX < 0 {
                                offsetX = min(0, -revealWidth + translation)
                            }
                        }
                        .onEnded { value in
                            withAnimation(.interactiveSpring(response: 0.28, dampingFraction: 0.82)) {
                                if value.translation.width < -35 {
                                    offsetX = -revealWidth
                                } else {
                                    offsetX = 0
                                }
                            }
                        }
                )
        }
        .animation(.interactiveSpring(response: 0.28, dampingFraction: 0.82), value: offsetX)
    }

    private var deleteButton: some View {
        Button {
            withAnimation(.spring(response: 0.25, dampingFraction: 0.85)) {
                offsetX = 0
            }

            // Let the card slide back before the row disappears.
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) {
                onDelete()
            }
        } label: {
            Image(systemName: "trash.fill")
                .font(.title3)
                .foregroundStyle(.white)
                .frame(width: 52, height: 52)
                .background(.red)
                .clipShape(Circle())
                .shadow(color: .black.opacity(0.2), radius: 4, y: 2)
        }
        .accessibilityLabel(deleteLabel)
    }

    private var deleteLabel: String {
        let language = AppLanguageOption(
            rawValue: UserDefaults.standard.string(forKey: "selectedLanguage") ?? AppLanguageOption.english.rawValue
        ) ?? .english

        return AppText(language: language).delete
    }
}
