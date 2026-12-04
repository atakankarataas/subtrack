import SwiftUI
import SwiftData

struct AddSubscriptionView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    @State private var name = ""
    @State private var price = ""
    @State private var currency = "TRY"
    @State private var billingCycle: BillingCycle = .monthly
    @State private var nextPaymentDate = Date()
    @State private var notificationDays: Set<Int> = [1, 3, 7]
    @State private var isSaving = false
    @State private var hasAppeared = false
    @State private var saveTask: Task<Void, Never>?
    @State private var operationError: String?

    @FocusState private var focusedField: Field?

    enum Field {
        case name
        case price
    }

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

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 22) {
                    header

                    quickPicks

                    infoCard

                    reminderCard

                    addButton
                }
                .padding(.horizontal, 20)
                .padding(.top, 14)
                .padding(.bottom, 28)
                .opacity(hasAppeared ? 1 : 0)
                .offset(y: hasAppeared ? 0 : 10)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(theme.background)
            .navigationTitle(t.newSubscription)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()

                    Button(t.done) {
                        focusedField = nil
                    }
                }

                ToolbarItem(placement: .topBarTrailing) {
                    Button(t.cancel) {
                        saveTask?.cancel()
                        dismiss()
                    }
                    .disabled(isSaving)
                }
            }
        }
        .onAppear {
            currency = DisplayCurrencyOption.validatedCode(selectedDisplayCurrency)
            withAnimation(.easeOut(duration: 0.28).delay(0.04)) {
                hasAppeared = true
            }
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

    private var header: some View {
        VStack(spacing: 10) {
            BrandMarkView(name: name, size: 62)
                .animation(.easeInOut(duration: 0.25), value: name)

            Text(name.isEmpty ? t.newSubscription : name)
                .font(.title2)
                .fontWeight(.bold)
                .foregroundStyle(name.isEmpty ? theme.secondaryText : theme.primaryText)

            Text(t.addSubscriptionDescription)
                .font(.subheadline)
                .foregroundStyle(theme.secondaryText)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 4)
    }

    /// Tapping a well-known service fills the name in, which is how most
    /// subscriptions get added.
    private var quickPicks: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(t.popular.uppercased())
                .font(.caption2)
                .fontWeight(.bold)
                .tracking(0.8)
                .foregroundStyle(theme.secondaryText)
                .padding(.horizontal, 4)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    ForEach(BrandCatalog.popularNames, id: \.self) { suggestion in
                        Button {
                            HapticManager.selection()
                            focusedField = nil
                            withAnimation(.spring(response: 0.26, dampingFraction: 0.84)) {
                                name = suggestion
                            }
                        } label: {
                            HStack(spacing: 8) {
                                BrandMarkView(name: suggestion, size: 26)

                                Text(suggestion)
                                    .font(.subheadline)
                                    .fontWeight(.semibold)
                                    .foregroundStyle(theme.primaryText)
                            }
                            .padding(.leading, 8)
                            .padding(.trailing, 14)
                            .padding(.vertical, 8)
                            .background(theme.card)
                            .clipShape(Capsule())
                            .overlay {
                                Capsule()
                                    .strokeBorder(
                                        name == suggestion ? theme.summary : .clear,
                                        lineWidth: 2
                                    )
                            }
                            .shadow(color: theme.shadow, radius: 6, y: 3)
                        }
                        .buttonStyle(PressableButtonStyle(pressedScale: 0.95))
                    }
                }
                .padding(.horizontal, 4)
                .padding(.vertical, 4)
            }
        }
    }

    private var infoCard: some View {
        VStack(spacing: 0) {
            fieldRow(title: t.name) {
                TextField("Spotify", text: $name)
                    .multilineTextAlignment(.trailing)
                    .fontWeight(.semibold)
                    .foregroundStyle(theme.primaryText)
                    .focused($focusedField, equals: .name)
                    .submitLabel(.next)
                    .onSubmit {
                        focusedField = .price
                    }
            }

            divider

            fieldRow(title: t.price) {
                TextField("59.99", text: $price)
                    .keyboardType(.decimalPad)
                    .multilineTextAlignment(.trailing)
                    .fontWeight(.semibold)
                    .foregroundStyle(theme.primaryText)
                    .focused($focusedField, equals: .price)
            }

            divider

            fieldRow(title: t.currency) {
                Menu {
                    ForEach(DisplayCurrencyOption.allCases) { option in
                        let code = option.rawValue
                        Button(currencyLabel(for: code)) {
                            HapticManager.selection()
                            focusedField = nil
                            withAnimation(.easeInOut(duration: 0.18)) {
                                currency = code
                            }
                        }
                    }
                } label: {
                    Text(currencyLabel(for: currency))
                        .fontWeight(.semibold)
                        .foregroundStyle(theme.primaryText)
                }
            }

            divider

            fieldRow(title: t.period) {
                Menu {
                    ForEach(BillingCycle.allCases, id: \.self) { cycle in
                        Button(t.billingCycle(cycle)) {
                            HapticManager.selection()
                            focusedField = nil
                            withAnimation(.easeInOut(duration: 0.18)) {
                                billingCycle = cycle
                            }
                        }
                    }
                } label: {
                    Text(t.billingCycle(billingCycle))
                        .fontWeight(.semibold)
                        .foregroundStyle(theme.primaryText)
                }
            }

            divider

            DatePicker(
                t.nextPayment,
                selection: $nextPaymentDate,
                in: Calendar.current.startOfDay(for: Date())...,
                displayedComponents: .date
            )
            .padding(.vertical, 16)
            .padding(.horizontal, 18)
            .onTapGesture {
                focusedField = nil
            }
        }
        .background(theme.card)
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .shadow(color: theme.shadow, radius: 8, y: 4)
    }

    private func currencyLabel(for code: String) -> String {
        "\(code) \(CurrencyHelper.symbol(for: code))"
    }

    private var reminderCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(t.reminder)
                .font(.headline)
                .foregroundStyle(theme.primaryText)

            HStack {
                notificationChip(day: 1)
                notificationChip(day: 3)
                notificationChip(day: 7)
            }

            if !notificationDays.isEmpty {
                ReminderPermissionNote(language: language, theme: theme)
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(theme.card)
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .shadow(color: theme.shadow, radius: 8, y: 4)
        .onTapGesture {
            focusedField = nil
        }
    }

    private var addButton: some View {
        Button {
            focusedField = nil
            saveSubscription()
        } label: {
            Group {
                if isSaving {
                    ProgressView()
                        .tint(.white)
                } else {
                    Text(t.addSubscription)
                        .font(.headline)
                }
            }
            .frame(maxWidth: .infinity)
            .padding()
            .background {
                if isFormInvalid && !isSaving {
                    theme.subtleFill
                } else {
                    theme.summaryGradient
                }
            }
            .foregroundStyle(isFormInvalid && !isSaving ? theme.secondaryText : .white)
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
        .disabled(isFormInvalid || isSaving)
        .buttonStyle(PressableButtonStyle())
    }

    private var parsedPrice: Double? {
        PriceParser.parse(price)
    }

    private var isFormInvalid: Bool {
        name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || parsedPrice == nil
    }

    private func fieldRow<Content: View>(
        title: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        HStack {
            Text(title)
                .foregroundStyle(theme.secondaryText)

            Spacer()

            content()
        }
        .padding(.vertical, 16)
        .padding(.horizontal, 18)
    }

    private var divider: some View {
        Divider()
            .padding(.leading, 18)
    }

    private func notificationChip(day: Int) -> some View {
        let isSelected = notificationDays.contains(day)

        return Button {
            focusedField = nil
            HapticManager.selection()

            withAnimation(.spring(response: 0.24, dampingFraction: 0.8)) {
                if isSelected {
                    notificationDays.remove(day)
                } else {
                    notificationDays.insert(day)
                }
            }
        } label: {
            Text(t.daysBefore(day))
                .font(.caption)
                .fontWeight(.semibold)
                .foregroundStyle(isSelected ? .white : theme.primaryText)
                .padding(.horizontal, 14)
                .padding(.vertical, 9)
                .background {
                    if isSelected {
                        Capsule().fill(theme.summaryGradient)
                    } else {
                        Capsule().fill(theme.subtleFill)
                    }
                }
        }
        .buttonStyle(PressableButtonStyle(pressedScale: 0.94))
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
