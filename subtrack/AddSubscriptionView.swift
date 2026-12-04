import SwiftUI
import SwiftData

/// Two steps: pick the service, then type the amount. Most subscriptions are
/// well-known services, so choosing one is faster than filling in a form, and
/// the amount screen takes on that service's colour.
struct AddSubscriptionView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    private enum Step {
        case service
        case amount
    }

    @State private var step: Step = .service
    @State private var query = ""
    @State private var name = ""
    @State private var price = ""
    @State private var currency = "TRY"
    @State private var billingCycle: BillingCycle = .monthly
    @State private var nextPaymentDate = Date()
    // One reminder by default: three per payment quickly becomes noise
    // and gets notifications turned off altogether.
    @State private var notificationDays: Set<Int> = [1]
    @State private var isSaving = false
    @State private var saveTask: Task<Void, Never>?
    @State private var operationError: String?

    @FocusState private var isNameFocused: Bool
    @FocusState private var isSearchFocused: Bool

    @AppStorage("selectedTheme") private var selectedTheme = AppThemeOption.mint.rawValue
    @AppStorage("selectedLanguage") private var selectedLanguage = AppLanguageOption.english.rawValue
    @AppStorage("selectedDisplayCurrency") private var selectedDisplayCurrency = DisplayCurrencyOption.tryCurrency.rawValue

    private var theme: AppThemeOption {
        AppThemeOption(rawValue: selectedTheme) ?? .mint
    }

    private var language: AppLanguageOption {
        AppLanguageOption(rawValue: selectedLanguage) ?? .english
    }

    private var t: AppText {
        AppText(language: language)
    }

    private var decimalSeparator: String {
        language == .turkish ? "," : "."
    }

    var body: some View {
        ZStack {
            switch step {
            case .service:
                serviceStep
                    .transition(.asymmetric(insertion: .move(edge: .leading), removal: .move(edge: .leading)).combined(with: .opacity))
            case .amount:
                amountStep
                    .transition(.asymmetric(insertion: .move(edge: .trailing), removal: .move(edge: .trailing)).combined(with: .opacity))
            }
        }
        .background(theme.background)
        .onAppear {
            currency = DisplayCurrencyOption.validatedCode(selectedDisplayCurrency)
        }
        .onDisappear {
            saveTask?.cancel()
        }
        .interactiveDismissDisabled(isSaving)
        .alert(
            t.errorTitle,
            isPresented: Binding(
                get: { operationError != nil },
                set: { if !$0 { operationError = nil } }
            )
        ) {
            Button(t.ok, role: .cancel) {
                operationError = nil
            }
        } message: {
            Text(operationError ?? "")
        }
    }

    // MARK: - Step 1: service

    private var serviceStep: some View {
        VStack(spacing: 0) {
            SheetHeaderBar(
                title: t.newSubscription,
                theme: theme,
                cancelTitle: t.cancel,
                onCancel: { dismiss() }
            )

            searchField
                .padding(.horizontal, 16)
                .padding(.bottom, 12)

            ScrollView {
                VStack(spacing: 14) {
                    if let custom = customQuery {
                        customRow(custom)
                    }

                    LazyVGrid(
                        columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 4),
                        spacing: 18
                    ) {
                        ForEach(filteredServices, id: \.self) { service in
                            serviceTile(service)
                        }

                        if query.isEmpty {
                            otherTile
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 4)
                .padding(.bottom, 24)
            }
            .scrollDismissesKeyboard(.immediately)
        }
    }

    private var searchField: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(theme.secondaryText)

            TextField(t.searchServices, text: $query)
                .font(.body)
                .foregroundStyle(theme.primaryText)
                .focused($isSearchFocused)
                .submitLabel(.next)
                .autocorrectionDisabled()
                .onSubmit {
                    if let custom = customQuery { choose(custom) }
                }

            if !query.isEmpty {
                Button {
                    query = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(theme.secondaryText)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 12)
        .frame(height: 40)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(theme.subtleFill))
    }

    private var filteredServices: [String] {
        let words = BrandIconService.words(query)
        guard !words.isEmpty else { return BrandCatalog.popularNames }
        let needle = words.joined()
        return BrandCatalog.popularNames.filter {
            BrandIconService.words($0).joined().contains(needle)
        }
    }

    /// What was typed, when it is not exactly one of the listed services.
    private var customQuery: String? {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let typed = BrandIconService.words(trimmed).joined()
        let exact = BrandCatalog.popularNames.contains { BrandIconService.words($0).joined() == typed }
        return exact ? nil : trimmed
    }

    private func serviceTile(_ service: String) -> some View {
        Button {
            choose(service)
        } label: {
            VStack(spacing: 7) {
                BrandMarkView(name: service, size: 56)

                Text(service)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(theme.primaryText)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
            }
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(PressableButtonStyle(pressedScale: 0.92))
    }

    private var otherTile: some View {
        Button {
            choose("")
        } label: {
            VStack(spacing: 7) {
                RoundedRectangle(cornerRadius: 56 * 0.235, style: .continuous)
                    .strokeBorder(theme.hairline, style: StrokeStyle(lineWidth: 1.5, dash: [5, 4]))
                    .frame(width: 56, height: 56)
                    .overlay {
                        Image(systemName: "plus")
                            .font(.system(size: 20, weight: .semibold))
                            .foregroundStyle(theme.secondaryText)
                    }

                Text(t.otherService)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(theme.secondaryText)
            }
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(PressableButtonStyle(pressedScale: 0.92))
    }

    private func customRow(_ custom: String) -> some View {
        Button {
            choose(custom)
        } label: {
            HStack(spacing: 12) {
                BrandMarkView(name: custom, size: 40)

                Text(t.addCustomService(custom))
                    .font(.body.weight(.medium))
                    .foregroundStyle(theme.primaryText)
                    .lineLimit(1)

                Spacer(minLength: 0)

                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(theme.secondaryText)
            }
            .padding(.horizontal, 12)
            .frame(height: 60)
            .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(theme.card))
        }
        .buttonStyle(PressableButtonStyle())
    }

    private func choose(_ service: String) {
        HapticManager.selection()
        isSearchFocused = false
        name = service.isEmpty ? "" : BrandCatalog.displayName(for: service)
        withAnimation(.spring(response: 0.38, dampingFraction: 0.88)) {
            step = .amount
        }
        // A custom subscription has no name yet: start there.
        if service.isEmpty {
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(350))
                isNameFocused = true
            }
        }
    }

    // MARK: - Step 2: amount

    private var amountStep: some View {
        VStack(spacing: 0) {
            SheetHeaderBar(
                title: name.isEmpty ? t.newSubscription : name,
                theme: theme,
                cancelTitle: t.back,
                onCancel: {
                    isNameFocused = false
                    withAnimation(.spring(response: 0.38, dampingFraction: 0.88)) {
                        step = .service
                    }
                },
                showsBackChevron: true
            )
            .disabled(isSaving)

            // Card and options sit centred in whatever height is left
            // above the keypad, instead of leaving a hole under them.
            VStack(spacing: 14) {
                Spacer(minLength: 4)

                heroCard

                SubscriptionOptionChips(
                    billingCycle: $billingCycle,
                    nextPaymentDate: $nextPaymentDate,
                    notificationDays: $notificationDays,
                    theme: theme,
                    t: t
                )

                if !notificationDays.isEmpty {
                    ReminderPermissionNote(language: language, theme: theme)
                }

                Spacer(minLength: 8)
            }
            .padding(.horizontal, 16)

            AmountPad(text: $price, decimalSeparator: decimalSeparator, theme: theme)
                .padding(.horizontal, 12)
                .simultaneousGesture(TapGesture().onEnded { isNameFocused = false })

            addButton
                .padding(.top, 10)
        }
    }

    private var heroCard: some View {
        VStack(spacing: 10) {
            BrandMarkView(name: name, size: 60)

            TextField(t.name, text: $name)
                .font(.system(size: 20, weight: .semibold))
                .multilineTextAlignment(.center)
                .foregroundStyle(theme.primaryText)
                .focused($isNameFocused)
                .submitLabel(.done)

            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Menu {
                    ForEach(DisplayCurrencyOption.allCases) { option in
                        Button(option.label) {
                            HapticManager.selection()
                            currency = option.rawValue
                        }
                    }
                } label: {
                    HStack(spacing: 3) {
                        Text(CurrencyHelper.symbol(for: currency))
                        Image(systemName: "chevron.down")
                            .font(.system(size: 10, weight: .bold))
                    }
                    .font(.system(size: 24, weight: .semibold, design: .rounded))
                    .foregroundStyle(theme.secondaryText)
                }

                Text(price.isEmpty ? "0" : price)
                    .font(.system(size: 46, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(price.isEmpty ? theme.secondaryText.opacity(0.5) : theme.primaryText)
                    .contentTransition(.numericText())
                    .animation(.snappy(duration: 0.18), value: price)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
            }
        }
        .brandHero(name: name, theme: theme)
    }

    private var addButton: some View {
        Button {
            isNameFocused = false
            saveSubscription()
        } label: {
            Group {
                if isSaving {
                    ProgressView()
                        .tint(theme.onAccent)
                } else {
                    Text(t.add)
                        .font(.system(size: 17, weight: .semibold))
                }
            }
            .frame(maxWidth: .infinity)
            .frame(height: 52)
            .background(isFormInvalid && !isSaving ? theme.subtleFill : theme.accent)
            .foregroundStyle(isFormInvalid && !isSaving ? theme.secondaryText : theme.onAccent)
            .clipShape(Capsule())
        }
        .disabled(isFormInvalid || isSaving)
        .buttonStyle(PressableButtonStyle())
        .padding(.horizontal, 16)
        .padding(.bottom, 8)
    }

    private var parsedPrice: Double? {
        // The pad only ever writes digits and the language's own separator.
        PriceParser.parse(price, locale: language.locale)
    }

    private var isFormInvalid: Bool {
        name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || (parsedPrice ?? 0) <= 0
    }

    private func saveSubscription() {
        guard let priceValue = parsedPrice, saveTask == nil else { return }

        saveTask = Task { @MainActor in
            isSaving = true
            let rate = ExchangeRateService.lastKnownRate(for: currency)

            let priceInTRY = (priceValue * rate * 100).rounded() / 100

            let subscription = Subscription(
                name: BrandCatalog.displayName(for: name),
                price: priceValue,
                currency: currency,
                priceInTRY: priceInTRY,
                exchangeRateToTRY: rate,
                billingCycle: billingCycle,
                nextPaymentDate: nextPaymentDate,
                notificationDays: notificationDays.sorted(),
                lastRateUpdateDate: Date(),
                billingAnchorDate: nextPaymentDate
            )

            modelContext.insert(subscription)

            do {
                try modelContext.save()
                HapticManager.success()
                isSaving = false
                saveTask = nil
                // Close first: the permission prompt can take seconds to
                // appear and the button must not spin meanwhile.
                dismiss()

                await NotificationManager.finishSave(
                    remindersRequested: !notificationDays.isEmpty,
                    in: modelContext
                )

                guard currency != "TRY" else { return }

                let refreshedRate = await ExchangeRateService.rateToTRY(from: currency)

                // The user may have deleted it while the rate was loading.
                guard !subscription.isDeleted, subscription.modelContext != nil else { return }

                subscription.exchangeRateToTRY = refreshedRate
                subscription.priceInTRY = (priceValue * refreshedRate * 100).rounded() / 100
                subscription.lastRateUpdateDate = Date()

                do {
                    try modelContext.save()
                    NotificationManager.rescheduleAll(in: modelContext)
                } catch {
                    print("Rate refresh save error: \(error.localizedDescription)")
                }
            } catch {
                modelContext.delete(subscription)
                isSaving = false
                saveTask = nil
                operationError = t.saveError
            }
        }
    }
}
