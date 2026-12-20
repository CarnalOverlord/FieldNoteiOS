import Foundation
import Combine

@MainActor
final class AppSession: ObservableObject {
    @Published var isLoading = true
    @Published var isSignedIn = false
    @Published var dashboardData: Dashboard?
    @Published var entries: [Entry] = []
    @Published var profile: Profile?
    @Published var errorMessage: String?
    @Published var shouldLogToday = false
    @Published var premiumEntitlement: PremiumEntitlement?
    @Published var isPremiumStatusLoading = false
    @Published private(set) var isDeletingAccount = false
    @Published private(set) var accountDeletionMessage: String?
    private var sessionRevision = UUID()

    var isPremium: Bool { premiumEntitlement?.is_premium == true }

    init() {
        isSignedIn = KeychainStore.read() != nil
        isLoading = false
    }

    func signIn(email: String, password: String, register: Bool) async {
        errorMessage = nil
        accountDeletionMessage = nil
        do {
            let result = try await APIClient.shared.authenticate(email: email, password: password, register: register)
            try KeychainStore.save(result.access_token)
            sessionRevision = UUID()
            isSignedIn = true
            await loadDashboard()
        } catch { errorMessage = error.localizedDescription }
    }

    func loadDashboard() async {
        guard isSignedIn, !isDeletingAccount else { return }
        let revision = sessionRevision
        isPremiumStatusLoading = true
        do {
            async let dashboard = APIClient.shared.dashboard()
            async let history = APIClient.shared.entries()
            async let entitlement = APIClient.shared.billingEntitlement()
            let (summary, list) = try await (dashboard, history)
            let premium = try? await entitlement
            guard isSignedIn, revision == sessionRevision, !isDeletingAccount else { return }
            dashboardData = summary
            profile = summary.profile
            entries = list.items.sorted { $0.entry_date > $1.entry_date }
            premiumEntitlement = premium
            isPremiumStatusLoading = false
            updateWidgetData()
            errorMessage = nil
        } catch {
            guard revision == sessionRevision, !isDeletingAccount else { return }
            isPremiumStatusLoading = false
            if KeychainStore.read() == nil {
                clearSession()
            } else { errorMessage = error.localizedDescription }
        }
    }

    func refreshPremiumEntitlement() async {
        guard isSignedIn, !isDeletingAccount else { return }
        let revision = sessionRevision
        isPremiumStatusLoading = true
        do {
            let entitlement = try await APIClient.shared.billingEntitlement()
            guard isSignedIn, revision == sessionRevision, !isDeletingAccount else { return }
            premiumEntitlement = entitlement
        } catch {
            guard isSignedIn, revision == sessionRevision, !isDeletingAccount else { return }
            premiumEntitlement = nil
            errorMessage = error.localizedDescription
        }
        isPremiumStatusLoading = false
        updateWidgetData()
    }

    func save(date: Date, weight: String, neck: String, waist: String, hip: String, chest: String, arm: String, thigh: String, photoPath: String?, notes: String) async throws {
        let parts = Calendar.current.dateComponents([.year, .month, .day], from: date)
        let dateString = String(format: "%04d-%02d-%02d", parts.year ?? 2000, parts.month ?? 1, parts.day ?? 1)
        let payload = EntryPayload(weight_kg: parseMeasurement(weight), neck_cm: parseMeasurement(neck), waist_cm: parseMeasurement(waist), hip_cm: parseMeasurement(hip), chest_cm: parseMeasurement(chest), arm_cm: parseMeasurement(arm), thigh_cm: parseMeasurement(thigh), body_fat_pct: nil, photo_path: photoPath, notes: notes.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : notes)
        guard payload.weight_kg != nil || payload.neck_cm != nil || payload.waist_cm != nil || payload.hip_cm != nil || payload.chest_cm != nil || payload.arm_cm != nil || payload.thigh_cm != nil || photoPath != nil else {
            throw APIError(message: "Add a weight, measurement, or progress photo before saving.")
        }
        _ = try await APIClient.shared.saveEntry(date: dateString, payload: payload)
        await loadDashboard()
    }

    func signOut() async {
        guard !isDeletingAccount else { return }
        await APIClient.shared.logout()
        clearSession()
    }

    func deleteAccount(password: String) async throws {
        guard isSignedIn, !isDeletingAccount else {
            throw APIError(message: "You must be signed in to delete your account.")
        }
        isDeletingAccount = true
        isPremiumStatusLoading = false
        defer { isDeletingAccount = false }
        try await APIClient.shared.deleteAccount(password: password)
        clearSession()
        accountDeletionMessage = "Your FieldNote account has been deleted."
    }

    private func clearSession() {
        sessionRevision = UUID()
        KeychainStore.clear()
        dashboardData = nil
        entries = []
        profile = nil
        premiumEntitlement = nil
        isPremiumStatusLoading = false
        shouldLogToday = false
        errorMessage = nil
        isSignedIn = false
        URLCache.shared.removeAllCachedResponses()
        updateWidgetData()
    }

    func updateWidgetData() {
        guard isSignedIn else {
            WidgetShared.save(weight: nil, heightCm: nil, date: nil, bodyFatPct: nil, bodyFatIsEstimate: false, isPremium: false, weightHistory: [])
            return
        }

        let latestWeight = entries.first { ($0.weight_kg ?? 0) > 0 }
        let history = entries.reversed().compactMap { entry -> WidgetWeightPoint? in
            guard let weight = entry.weight_kg, weight > 0, let date = entryDate(entry.entry_date) else { return nil }
            return WidgetWeightPoint(date: date, weightKg: weight)
        }
        let tapeEntry = dashboardData?.latest_measurement_entry ?? latestWeight
        let bodyFat = isPremium ? bodyFatOf(tapeEntry, profile: profile) : nil
        let bodyFatIsEstimate = isPremium && tapeEntry?.body_fat_pct == nil && bodyFat != nil

        WidgetShared.save(
            weight: latestWeight?.weight_kg,
            heightCm: isPremium ? profile?.height_cm : nil,
            date: latestWeight?.entry_date,
            bodyFatPct: bodyFat,
            bodyFatIsEstimate: bodyFatIsEstimate,
            isPremium: isPremium,
            weightHistory: Array(history.suffix(8))
        )
    }

    func saveProfile(name: String, sex: String, dateOfBirth: String?, age: String, height: String, goal: String) async throws {
        let payload = ProfilePayload(display_name: name.isEmpty ? nil : name, sex: sex, date_of_birth: dateOfBirth, age_years: Int(age), height_cm: parseMeasurement(height), goal_weight_kg: parseMeasurement(goal))
        let revision = sessionRevision
        let updatedProfile = try await APIClient.shared.updateProfile(payload, includePremiumFields: isPremium)
        guard isSignedIn, revision == sessionRevision, !isDeletingAccount else { return }
        profile = updatedProfile
        await loadDashboard()
    }

    func generateInsight() async throws {
        _ = try await APIClient.shared.generateInsight()
        await loadDashboard()
    }

    func generateEntryInsight(id: String) async throws {
        _ = try await APIClient.shared.generateEntryInsight(id: id)
        await loadDashboard()
    }

    func deleteEntry(id: String) async throws {
        try await APIClient.shared.deleteEntry(id: id)
        await loadDashboard()
    }
}
