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
    @State private var showCalendar = false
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

    /// The list split by how soon each payment is: next 3 days, the rest
    /// of the week, later. Empty groups are left out.
    var groupedSubscriptions: [(group: UpcomingGroup, items: [Subscription])] {
        let today = Calendar.current.startOfDay(for: Date())
        let buckets = Dictionary(grouping: filteredSubscriptions) { subscription in
            let days = Calendar.current.dateComponents(
                [.day],
                from: today,
                to: Calendar.current.startOfDay(for: subscription.nextPaymentDate)
            ).day ?? 0
            return UpcomingGroup(daysUntil: days)
        }
        return UpcomingGroup.allCases.compactMap { group in
            guard let items = buckets[group], !items.isEmpty else { return nil }
            return (group, items)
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
                LazyVStack(spacing: 8) {
                    topHeader

                    summaryCard

                    if !subscriptions.isEmpty {
                        ratesLine
                    }

                    if subscriptions.isEmpty {
                        emptyStateCard
                    } else {
                        searchBar

                        if filteredSubscriptions.isEmpty {
                            noResultsCard
                        } else {
                            ForEach(groupedSubscriptions, id: \.group) { section in
                                sectionHeader(section.group, count: section.items.count)

                                ForEach(section.items) { subscription in
                                    SwipeableSubscriptionCard(
                                        subscription: subscription,
                                        onDelete: {
                                            subscriptionPendingDeletion = subscription
                                        }
                                    )
                                    // Not a Button: the swipe's delete button sits
                                    // inside the card and must stay tappable. The
                                    // trait and action make it a button to VoiceOver.
                                    .onTapGesture { open(subscription) }
                                    .accessibilityAddTraits(.isButton)
                                    .accessibilityAction { open(subscription) }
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
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 24)
                .animation(.easeInOut(duration: 0.2), value: filteredSubscriptions.count)
            }
            .scrollDismissesKeyboard(.interactively)
            .background { theme.tintedBackground }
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
            .navigationDestination(isPresented: $showSettingsSheet) {
                SettingsView()
            }
            .navigationDestination(isPresented: $showCalendar) {
                CalendarView()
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
        HStack {
            Text("Subtrack")
                .font(.system(size: 22, weight: .bold, design: .rounded))
                .foregroundStyle(theme.primaryText)

            Spacer()

            Button {
                isSearchFocused = false
                HapticManager.lightImpact()
                showCalendar = true
            } label: {
                Image(systemName: "calendar")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(theme.primaryText)
                    .frame(width: 32, height: 32)
                    .background(theme.subtleFill)
                    .clipShape(Circle())
            }
            .accessibilityLabel(t.calendar)
            .buttonStyle(PressableButtonStyle(pressedScale: 0.92))

            Button {
                isSearchFocused = false
                HapticManager.lightImpact()
                showSettingsSheet = true
            } label: {
                Image(systemName: "gearshape")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(theme.primaryText)
                    .frame(width: 32, height: 32)
                    .background(theme.subtleFill)
                    .clipShape(Circle())
            }
            .accessibilityLabel(t.settings)
            .buttonStyle(PressableButtonStyle(pressedScale: 0.92))
        }
        .padding(.horizontal, 2)
    }

    private var summaryCard: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(t.thisMonth)
                .font(.footnote)
                .foregroundStyle(theme.secondaryText)

            Text(CurrencyHelper.format(monthlyTotal, currency: displayCurrency))
                .font(.system(size: 38, weight: .semibold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(theme.primaryText)
                .minimumScaleFactor(0.6)
                .lineLimit(1)
                .contentTransition(.numericText())

            HStack(spacing: 6) {
                Text("\(CurrencyHelper.formatRounded(yearlyTotal, currency: displayCurrency)) \(t.yearly.lowercased())")
                Text("·")
                Text("\(subscriptions.count) \(t.active.lowercased())")
            }
            .font(.footnote)
            .monospacedDigit()
            .foregroundStyle(theme.secondaryText)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 2)
        .padding(.top, 8)
        .padding(.bottom, 6)
        .animation(.easeInOut(duration: 0.24), value: displayCurrency)
    }

    private var searchBar: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .font(.subheadline)
                .foregroundStyle(theme.secondaryText)

            TextField(t.searchSubscriptions, text: $searchText)
                .font(.subheadline)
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
        .padding(.horizontal, 12)
        .frame(height: 38)
        .background(theme.subtleFill)
        .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
    }

    private func open(_ subscription: Subscription) {
        isSearchFocused = false
        HapticManager.lightImpact()
        selectedSubscription = subscription
    }

    private func sectionHeader(_ group: UpcomingGroup, count: Int) -> some View {
        HStack {
            Text(t.upcomingGroup(group))
                .font(.footnote.weight(.medium))
                .foregroundStyle(theme.secondaryText)

            Spacer()

            Text("\(count)")
                .font(.footnote)
                .monospacedDigit()
                .foregroundStyle(theme.secondaryText)
        }
        .padding(.horizontal, 4)
        .padding(.top, 10)
    }

    /// Today's rates right under the totals they are used for, so a long
    /// list never pushes them out of sight.
    private var ratesLine: some View {
        HStack(spacing: 4) {
            Text(rateText.isEmpty ? t.loadingRates : rateText)
            if !rateText.isEmpty && usesCachedRates {
                Text("· \(t.cachedRates)")
            }
        }
        .font(.caption2)
        .monospacedDigit()
        .foregroundStyle(theme.secondaryText.opacity(0.8))
        .lineLimit(1)
        .minimumScaleFactor(0.7)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 2)
        .padding(.bottom, 8)
    }

    private var noResultsCard: some View {
        VStack(spacing: 6) {
            Text(t.noResults)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(theme.primaryText)

            Text(t.noResultsDescription(searchText))
                .font(.footnote)
                .foregroundStyle(theme.secondaryText)
                .multilineTextAlignment(.center)
        }
        .padding(24)
        .frame(maxWidth: .infinity)
    }

    private var emptyStateCard: some View {
        VStack(spacing: 14) {
            HStack(spacing: 10) {
                BrandMarkView(name: "Spotify", size: 40)
                BrandMarkView(name: "Netflix", size: 40)
                BrandMarkView(name: "ChatGPT", size: 40)
            }

            VStack(spacing: 4) {
                Text(t.noSubscriptions)
                    .font(.headline)
                    .foregroundStyle(theme.primaryText)

                Text(t.emptyDescription)
                    .font(.footnote)
                    .foregroundStyle(theme.secondaryText)
                    .multilineTextAlignment(.center)
                    .lineLimit(3)
            }
        }
        .padding(.vertical, 28)
        .padding(.horizontal, 20)
        .frame(maxWidth: .infinity)
        .background(theme.card)
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    private var bottomControls: some View {
        Button {
            isSearchFocused = false
            HapticManager.lightImpact()
            showAddSheet = true
        } label: {
            HStack(spacing: 6) {
                Image(systemName: "plus")
                    .font(.system(size: 15, weight: .semibold))

                Text(t.add)
                    .font(.system(size: 16, weight: .semibold))
            }
            .foregroundStyle(theme.onAccent)
            .padding(.horizontal, 26)
            .frame(height: 48)
            .background(theme.accent)
            .clipShape(Capsule())
            .shadow(color: .black.opacity(0.18), radius: 12, y: 6)
        }
        .accessibilityLabel(t.addSubscription)
        .buttonStyle(PressableButtonStyle(pressedScale: 0.96))
        .frame(maxWidth: .infinity)
        .padding(.top, 28)
        .padding(.bottom, 10)
        // Cards scrolling under the button fade out instead of showing
        // through around it.
        .background(
            LinearGradient(
                colors: [theme.background.opacity(0), theme.background.opacity(0.92), theme.background],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea(edges: .bottom)
            .allowsHitTesting(false)
        )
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
        showCalendar = false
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

/// How soon a payment is, for the sections of the list.
enum UpcomingGroup: CaseIterable {
    case withinThreeDays
    case withinWeek
    case later

    init(daysUntil days: Int) {
        if days <= 3 {
            self = .withinThreeDays
        } else if days <= 7 {
            self = .withinWeek
        } else {
            self = .later
        }
    }
}
