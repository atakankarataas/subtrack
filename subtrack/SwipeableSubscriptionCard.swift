import SwiftUI

struct SwipeableSubscriptionCard: View {
    let subscription: Subscription
    let onDelete: () -> Void

    @State private var offsetX: CGFloat = 0

    private let revealWidth: CGFloat = 60

    var body: some View {
        ZStack(alignment: .trailing) {
            deleteButton
                .padding(.trailing, 4)
                .accessibilityHidden(offsetX == 0)

            swipeable(SubscriptionCard(subscription: subscription).offset(x: offsetX))
                // Swiping is out of reach with VoiceOver; offer delete as an action.
                .accessibilityAction(named: deleteLabel) { onDelete() }
        }
        .animation(.interactiveSpring(response: 0.28, dampingFraction: 0.82), value: offsetX)
    }

    /// Since iOS 18 a SwiftUI DragGesture on a row claims vertical drags too,
    /// so the list could not be scrolled by grabbing a card. There a UIKit pan
    /// that only begins on a mostly horizontal drag is used instead.
    @ViewBuilder
    private func swipeable<Content: View>(_ content: Content) -> some View {
        if #available(iOS 18.0, *) {
            content.gesture(
                HorizontalPanGesture(onChange: dragChanged, onEnd: dragEnded)
            )
        } else {
            content.simultaneousGesture(
                DragGesture(minimumDistance: 20)
                    .onChanged { dragChanged($0.translation.width) }
                    .onEnded { dragEnded($0.translation.width) }
            )
        }
    }

    private func dragChanged(_ translation: CGFloat) {
        if translation < 0 {
            offsetX = max(translation, -revealWidth)
        } else if offsetX < 0 {
            offsetX = min(0, -revealWidth + translation)
        }
    }

    private func dragEnded(_ translation: CGFloat) {
        withAnimation(.interactiveSpring(response: 0.28, dampingFraction: 0.82)) {
            offsetX = translation < -35 ? -revealWidth : 0
        }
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
                .font(.body)
                .foregroundStyle(.white)
                .frame(width: 44, height: 44)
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


/// A pan that starts only when the finger moves more sideways than up or
/// down, leaving vertical drags to the enclosing ScrollView.
@available(iOS 18.0, *)
private struct HorizontalPanGesture: UIGestureRecognizerRepresentable {
    let onChange: (CGFloat) -> Void
    let onEnd: (CGFloat) -> Void

    func makeCoordinator(converter: CoordinateSpaceConverter) -> Coordinator {
        Coordinator()
    }

    func makeUIGestureRecognizer(context: Context) -> UIPanGestureRecognizer {
        let pan = UIPanGestureRecognizer()
        pan.delegate = context.coordinator
        return pan
    }

    func handleUIGestureRecognizerAction(_ recognizer: UIPanGestureRecognizer, context: Context) {
        let translation = recognizer.translation(in: recognizer.view).x
        switch recognizer.state {
        case .changed:
            onChange(translation)
        case .ended, .cancelled, .failed:
            onEnd(translation)
        default:
            break
        }
    }

    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        func gestureRecognizerShouldBegin(_ recognizer: UIGestureRecognizer) -> Bool {
            guard let pan = recognizer as? UIPanGestureRecognizer else { return false }
            let velocity = pan.velocity(in: pan.view)
            return abs(velocity.x) > abs(velocity.y) * 1.2
        }
    }
}
