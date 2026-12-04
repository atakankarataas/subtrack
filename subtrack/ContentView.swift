import SwiftUI
import SwiftData
import UIKit

struct ContentView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.openURL) private var openURL
    @Query private var subscriptions: [Subscription]

    @AppStorage("selectedTheme") private var selectedTheme = AppThemeOption.mint.rawValue
    @AppStorage("selectedAppearance") private var selectedAppearance = AppAppearanceOption.system.rawValue
    @AppStorage("selectedLanguage") private var selectedLanguage = AppLanguageOption.english.rawValue
    @AppStorage("selectedDisplayCurrency") private var selectedDisplayCurrency = DisplayCurrencyOption.tryCurrency.rawValue

    @State private var showAddSheet = false
    @State private var selectedSubscription: Subscription?
    @State private var searchText = ""
    @State private var rateText = ""
    @State private var usesCachedRates = false
    @State private var showSettingsSheet = false
    @State private var subscriptionPendingDeletion: Subscription?
    @State private var subscriptionToDeleteAfterDismiss: Subscription?
    @State private var operationError: String?
    @FocusState private var isSearchFocused: Bool
    private let notificationRouter = NotificationRouter.shared

    private var theme: AppThemeOption {
        AppThemeOption(rawValue: selectedTheme) ?? .mint
    }

    private var language: AppLanguageOption {
        AppLanguageOption(rawValue: selectedLanguage) ?? .english
    }

    private var t: AppText {
        AppText(language: language)
    }

    private var displayCurrency: String {
        DisplayCurrencyOption.validatedCode(selectedDisplayCurrency)
    }

    var filteredSubscriptions: [Subscription] {
        let sorted = subscriptions.sorted { $0.nextPaymentDate < $1.nextPaymentDate }

        if searchText.isEmpty {
            return sorted
        }

        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()

        return sorted.filter {
            $0.name.lowercased().contains(query)
        }
    }

    var monthlyTotal: Double {
        subscriptions.reduce(0) { total, subscription in
            let displayedPrice = CurrencyHelper.convert(
                subscription.price,
                from: subscription.currency,
                to: displayCurrency
            )

            return total + displayedPrice * subscription.billingCycleEnum.cyclesPerMonth
        }
    }

    var yearlyTotal: Double {
        monthlyTotal * 12
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(spacing: 12) {
                    topHeader

                    summaryCard

                    if subscriptions.isEmpty {
                        emptyStateCard
                    } else {
                        searchBar

                        if filteredSubscriptions.isEmpty {
                            noResultsCard
                        } else {
                            listHeader

                            ForEach(filteredSubscriptions) { subscription in
                                SwipeableSubscriptionCard(
                                    subscription: subscription,
                                    onDelete: {
                                        subscriptionPendingDeletion = subscription
                                    }
                                )
                                .onTapGesture {
                                    isSearchFocused = false
                                    HapticManager.lightImpact()
                                    selectedSubscription = subscription
                                }
                                .transition(
                                    .asymmetric(
                                        insertion: .move(edge: .bottom).combined(with: .opacity),
                                        removal: .scale(scale: 0.96).combined(with: .opacity)
                                    )
                                )
                            }
                        }
                    }
                }
                .padding(.horizontal, 18)
                .padding(.top, 20)
                .padding(.bottom, 120)
                .animation(.easeInOut(duration: 0.2), value: filteredSubscriptions.count)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(theme.background)
            .navigationTitle("")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar(.hidden, for: .navigationBar)
            .toolbar {
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                }
            }
            .safeAreaInset(edge: .bottom) {
                if !isSearchFocused {
                    bottomControls
                }
            }
            .sheet(isPresented: $showAddSheet) {
                AddSubscriptionView()
            }
            .sheet(isPresented: $showSettingsSheet) {
                SettingsView()
                    .presentationDetents([.medium, .large])
                    .presentationDragIndicator(.visible)
            }
            .sheet(item: $selectedSubscription, onDismiss: {
                // Deleting while the detail sheet is still on screen lets it
                // re-render against a deleted model, which crashes SwiftData.
                // The detail view asks for deletion and dismisses; we delete
                // only once the sheet is gone.
                if let subscription = subscriptionToDeleteAfterDismiss {
                    subscriptionToDeleteAfterDismiss = nil
                    deleteSubscription(subscription)
                }
            }) { subscription in
                SubscriptionDetailView(subscription: subscription) {
                    subscriptionToDeleteAfterDismiss = subscription
                }
                    .presentationDetents([.medium, .large])
                    .presentationDragIndicator(.visible)
            }
            .confirmationDialog(
                t.deleteSubscriptionTitle,
                isPresented: Binding(
                    get: { subscriptionPendingDeletion != nil },
                    set: { if !$0 { subscriptionPendingDeletion = nil } }
                ),
                titleVisibility: .visible
            ) {
                Button(t.delete, role: .destructive) {
                    if let subscription = subscriptionPendingDeletion {
                        deleteSubscription(subscription)
                    }
                    subscriptionPendingDeletion = nil
                }

                Button(t.cancel, role: .cancel) {
                    subscriptionPendingDeletion = nil
                }
            } message: {
                if let subscription = subscriptionPendingDeletion {
                    Text(t.deleteSubscriptionMessage(subscription.name))
                }
            }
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
            .alert(
                t.remindersOffTitle,
                isPresented: Binding(
                    get: { notificationRouter.isRemindersOffAlertPresented },
                    set: { notificationRouter.isRemindersOffAlertPresented = $0 }
                )
            ) {
                Button(t.openSettings) {
                    if let url = URL(string: UIApplication.openSettingsURLString) {
                        openURL(url)
                    }
                }
                Button(t.notNow, role: .cancel) {}
            } message: {
                Text(t.remindersOffMessage)
            }
            .task(id: displayCurrency) {
                renewExpiredSubscriptions()
                rescheduleAllNotifications()
                let display = await ExchangeRateService.formattedRateText(baseCurrency: displayCurrency)
                rateText = display.text
                usesCachedRates = display.usesCachedRates
                await updateExchangeRatesIfNeeded()
            }
            .onChange(of: notificationRouter.pendingSubscriptionKey, initial: true) { _, key in
                openSubscription(forNotificationKey: key)
            }
            .onChange(of: subscriptions.count) {
                // A cold start can deliver the tap before @Query has loaded.
                openSubscription(forNotificationKey: notificationRouter.pendingSubscriptionKey)
            }
            .onChange(of: scenePhase) { _, phase in
                // A subscription can fall due while the app sits in the background.
                if phase == .active {
                    renewExpiredSubscriptions()
                    // Pending reminders are a rolling window capped at 60;
                    // refill it every time the user comes back.
                    rescheduleAllNotifications()

                    Task {
                        let display = await ExchangeRateService.formattedRateText(baseCurrency: displayCurrency)
                        rateText = display.text
                        usesCachedRates = display.usesCachedRates
                        await updateExchangeRatesIfNeeded(force: true)
                    }
                }
            }
        }
    }

    private var topHeader: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                HStack(alignment: .firstTextBaseline, spacing: 0) {
                    Text("Sub")
                        .foregroundStyle(theme.primaryText)

                    Text("track")
                        .foregroundStyle(theme.summaryGradient)
                }
                .font(.system(size: 29, weight: .black, design: .rounded))
                .kerning(-1.2)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Subtrack")

                Spacer()

                Button {
                    isSearchFocused = false
                    HapticManager.lightImpact()
                    showSettingsSheet = true
                } label: {
                    Image(systemName: "gearshape.fill")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(theme.primaryText)
                        .frame(width: 36, height: 36)
                        .background(theme.subtleFill)
                        .clipShape(Circle())
                }
                .accessibilityLabel(t.settings)
                .buttonStyle(PressableButtonStyle(pressedScale: 0.92))
            }

            HStack(spacing: 6) {
                Text(rateText.isEmpty ? t.loadingRates : rateText)
                    .contentTransition(.numericText())

                if !rateText.isEmpty && usesCachedRates {
                    Text("• \(t.cachedRates)")
                        .foregroundStyle(.orange)
                }
            }
            .font(.caption)
            .fontWeight(.medium)
            .foregroundStyle(theme.secondaryText)
            .lineLimit(1)
            .minimumScaleFactor(0.72)
            .animation(.easeInOut(duration: 0.22), value: rateText)
        }
        .padding(.horizontal, 4)
    }

    private var summaryCard: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(t.thisMonth)
                        .font(.headline)
                        .foregroundStyle(.white.opacity(0.65))

                    Text(CurrencyHelper.format(monthlyTotal, currency: displayCurrency))
                        .font(.system(size: 40, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                        .minimumScaleFactor(0.6)
                        .lineLimit(1)
                        .contentTransition(.numericText())
                }

                Spacer()

                Image(systemName: "wallet.bifold.fill")
                    .font(.title2)
                    .foregroundStyle(.white)
                    .padding(14)
                    .background(.white.opacity(0.14))
                    .clipShape(Circle())
            }

            HStack(spacing: 12) {
                statBox(title: t.active, value: "\(subscriptions.count)")
                statBox(
                    title: t.yearly,
                    value: CurrencyHelper.formatRounded(yearlyTotal, currency: displayCurrency)
                )
            }
        }
        .padding(24)
        .background(theme.summaryGradient)
        .clipShape(RoundedRectangle(cornerRadius: 30, style: .continuous))
        .shadow(color: theme.summary.opacity(0.35), radius: 18, y: 10)
        .animation(.easeInOut(duration: 0.24), value: displayCurrency)
    }

    private var searchBar: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(theme.secondaryText)

            TextField(t.searchSubscriptions, text: $searchText)
                .foregroundStyle(theme.primaryText)
                .focused($isSearchFocused)
                .submitLabel(.done)
                .autocorrectionDisabled()
                .onSubmit {
                    isSearchFocused = false
                }

            if !searchText.isEmpty {
                Button {
                    HapticManager.selection()
                    withAnimation(.easeOut(duration: 0.18)) {
                        searchText = ""
                    }
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(theme.secondaryText)
                }
                .accessibilityLabel(t.cancel)
                .buttonStyle(PressableButtonStyle(pressedScale: 0.9))
            }
        }
        .padding()
        .background(theme.card)
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .shadow(color: theme.shadow, radius: 8, y: 4)
    }

    private var listHeader: some View {
        HStack {
            Text(t.upcoming.uppercased())
                .font(.caption2)
                .fontWeight(.bold)
                .tracking(0.8)
                .foregroundStyle(theme.secondaryText)

            Spacer()

            Text("\(filteredSubscriptions.count)")
                .font(.caption2)
                .fontWeight(.bold)
                .foregroundStyle(theme.secondaryText)
        }
        .padding(.horizontal, 6)
        .padding(.top, 6)
    }

    private var noResultsCard: some View {
        VStack(spacing: 10) {
            Image(systemName: "magnifyingglass")
                .font(.title2)
                .foregroundStyle(theme.secondaryText)

            Text(t.noResults)
                .font(.headline)
                .foregroundStyle(theme.primaryText)

            Text(t.noResultsDescription(searchText))
                .font(.subheadline)
                .foregroundStyle(theme.secondaryText)
                .multilineTextAlignment(.center)
        }
        .padding(28)
        .frame(maxWidth: .infinity)
        .background(theme.card)
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .shadow(color: theme.shadow, radius: 8, y: 4)
    }

    private var emptyStateCard: some View {
        VStack(spacing: 18) {
            HStack(spacing: 14) {
                BrandMarkView(name: "Spotify", size: 52)
                BrandMarkView(name: "Netflix", size: 52)
                BrandMarkView(name: "ChatGPT", size: 52)
            }

            VStack(spacing: 8) {
                Text(t.noSubscriptions)
                    .font(.title3)
                    .fontWeight(.bold)
                    .foregroundStyle(theme.primaryText)

                Text(t.emptyDescription)
                    .font(.subheadline)
                    .foregroundStyle(theme.secondaryText)
                    .multilineTextAlignment(.center)
                    .lineLimit(3)
            }

            Button {
                HapticManager.lightImpact()
                showAddSheet = true
            } label: {
                Text(t.addFirstSubscription)
                    .font(.headline)
                    .foregroundStyle(.white)
                    .padding(.horizontal, 22)
                    .padding(.vertical, 12)
                    .background(theme.summaryGradient)
                    .clipShape(Capsule())
            }
            .buttonStyle(PressableButtonStyle())
        }
        .padding(28)
        .frame(maxWidth: .infinity)
        .background(theme.card)
        .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
        .shadow(color: theme.shadow, radius: 12, y: 6)
    }

    private var bottomControls: some View {
        HStack {
            Spacer()

            Button {
                isSearchFocused = false
                HapticManager.lightImpact()
                showAddSheet = true
            } label: {
                HStack(spacing: 10) {
                    Image(systemName: "plus")
                        .font(.system(size: 18, weight: .bold))

                    Text(t.addSubscription)
                        .font(.headline)
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 22)
                .frame(height: 56)
                .background(theme.summaryGradient)
                .clipShape(Capsule())
                .shadow(color: theme.summary.opacity(0.4), radius: 14, y: 8)
            }
            .accessibilityLabel(t.addSubscription)
            .buttonStyle(PressableButtonStyle(pressedScale: 0.96))
        }
        .padding(.horizontal, 24)
        .padding(.bottom, 22)
    }

    private func statBox(title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.caption)
                .foregroundStyle(.white.opacity(0.55))

            Text(value)
                .font(.headline)
                .foregroundStyle(.white)
                .minimumScaleFactor(0.7)
                .lineLimit(1)
        }
        .padding(.vertical, 10)
        .padding(.horizontal, 14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.white.opacity(0.10))
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    /// Rolls anything whose payment date has passed on to its next cycle.
    private func renewExpiredSubscriptions() {
        RenewalService.renewAll(subscriptions, in: modelContext)
    }

    private func updateExchangeRatesIfNeeded(force: Bool = false) async {
        let calendar = Calendar.current
        var didUpdate = false

        for subscription in subscriptions {
            if subscription.currency == "TRY" {
                if subscription.priceInTRY != subscription.price
                    || subscription.exchangeRateToTRY != 1 {
                    subscription.priceInTRY = subscription.price
                    subscription.exchangeRateToTRY = 1
                    subscription.lastRateUpdateDate = Date()
                    didUpdate = true
                }
                continue
            }

            if !force,
               let lastUpdate = subscription.lastRateUpdateDate,
               calendar.isDateInToday(lastUpdate) {
                continue
            }

            let rate = await ExchangeRateService.rateToTRY(from: subscription.currency)

            subscription.exchangeRateToTRY = rate
            subscription.priceInTRY = (subscription.price * rate * 100).rounded() / 100
            subscription.lastRateUpdateDate = Date()

            didUpdate = true
        }

        if didUpdate {
            do {
                try modelContext.save()
            } catch {
                operationError = t.updateError
            }
        }
    }

    /// Opens the subscription a tapped reminder was about.
    private func openSubscription(forNotificationKey key: String?) {
        guard let key,
              let subscription = subscriptions.first(where: { NotificationManager.stableKey(for: $0) == key }) else {
            return
        }

        notificationRouter.pendingSubscriptionKey = nil
        showAddSheet = false
        showSettingsSheet = false
        isSearchFocused = false
        selectedSubscription = subscription
    }

    private func rescheduleAllNotifications() {
        NotificationManager.rescheduleNotifications(for: subscriptions)
    }

    private func deleteSubscription(_ subscription: Subscription) {
        HapticManager.warning()
        modelContext.delete(subscription)

        do {
            try modelContext.save()
            // Never touch `subscription` after this point: it is deleted.
            NotificationManager.rescheduleAll(in: modelContext)
        } catch {
            modelContext.rollback()
            operationError = t.deleteError
        }
    }
}
