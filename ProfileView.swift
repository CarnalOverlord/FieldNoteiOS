import SwiftUI

struct ProfileView: View {
    @EnvironmentObject private var session: AppSession
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var sex = "female"
    @State private var ageMode = "unset"
    @State private var dateOfBirth = Calendar.current.date(byAdding: .year, value: -30, to: .now) ?? .now
    @State private var age = ""
    @State private var height = ""
    @State private var goal = ""
    @State private var busy = false
    @State private var showingDeleteAccount = false
    @State private var message: String?
    @StateObject private var billing = BillingManager()

    var body: some View {
        NavigationStack {
            ZStack {
                FieldNoteBackground()
                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        VStack(alignment: .leading, spacing: 6) {
                            SectionEyebrow(text: "Settings")
                            Text("You").font(.system(size: 29, weight: .semibold, design: .rounded)).foregroundStyle(FieldNoteStyle.ink)
                            Text(session.profile?.display_name ?? "Your FieldNote profile")
                                .font(.system(size: 13, design: .monospaced)).foregroundStyle(FieldNoteStyle.muted)
                        }

                        FieldNotePanel(padding: 17) {
                            VStack(alignment: .leading, spacing: 16) {
                                SectionEyebrow(text: "Body profile")
                                VStack(alignment: .leading, spacing: 7) {
                                    fieldLabel("Display name")
                                    TextField("Name", text: $name)
                                        .textContentType(.name).textInputAutocapitalization(.words)
                                        .profileInputStyle()
                                }
                                if session.isPremium {
                                    VStack(alignment: .leading, spacing: 7) {
                                        fieldLabel("Body profile · for body fat formula")
                                        Picker("Body profile", selection: $sex) {
                                            Text("Female").tag("female")
                                            Text("Male").tag("male")
                                        }
                                        .pickerStyle(.segmented)
                                        .tint(FieldNoteStyle.accent)
                                    }
                                } else {
                                    Text("Body profile settings are included with FieldNote Plus.")
                                        .font(.system(size: 11, design: .monospaced)).foregroundStyle(FieldNoteStyle.muted)
                                }
                                VStack(alignment: .leading, spacing: 9) {
                                    fieldLabel("Age · for BMR estimate")
                                    Picker("Age", selection: $ageMode) {
                                        Text("Not set").tag("unset")
                                        Text("Birth date").tag("birthdate")
                                        Text("Age only").tag("age")
                                    }
                                    .pickerStyle(.segmented)
                                    .tint(FieldNoteStyle.accent)
                                    if ageMode == "birthdate" {
                                        DatePicker("Date of birth", selection: $dateOfBirth, in: earliestAllowedBirthDate...latestAllowedBirthDate, displayedComponents: .date)
                                            .datePickerStyle(.compact)
                                            .tint(FieldNoteStyle.accent)
                                    } else if ageMode == "age" {
                                        HStack {
                                            Text("Age")
                                            Spacer()
                                            TextField("Years", text: $age).keyboardType(.numberPad).multilineTextAlignment(.trailing).frame(width: 90).profileInputStyle()
                                        }
                                    }
                                }
                                if session.isPremium {
                                    HStack(spacing: 10) {
                                        VStack(alignment: .leading, spacing: 7) {
                                            fieldLabel("Height · cm")
                                            TextField("—", text: $height).keyboardType(.decimalPad).profileInputStyle()
                                        }
                                        VStack(alignment: .leading, spacing: 7) {
                                            fieldLabel("Goal · kg")
                                            TextField("—", text: $goal).keyboardType(.decimalPad).profileInputStyle()
                                        }
                                    }
                                } else {
                                    VStack(alignment: .leading, spacing: 10) {
                                        fieldLabel("Goal · kg")
                                        TextField("—", text: $goal).keyboardType(.decimalPad).profileInputStyle()
                                    }
                                }
                                Text("Age, height, sex and your latest weight estimate resting energy use (BMR). This is not a calorie target. Height also supports the US Navy body-fat estimate.")
                                    .font(.system(size: 11, design: .monospaced)).lineSpacing(3).foregroundStyle(FieldNoteStyle.muted)
                                Button(action: save) {
                                    HStack { Spacer(); if busy { ProgressView().tint(FieldNoteStyle.paper) }; Text(busy ? "Saving…" : "Save"); Spacer() }
                                        .font(.system(size: 15, weight: .semibold, design: .rounded))
                                        .foregroundStyle(FieldNoteStyle.paper).padding(.vertical, 13)
                                        .background(FieldNoteStyle.buttonGradient, in: RoundedRectangle(cornerRadius: 15))
                                }
                                .buttonStyle(.plain).disabled(busy)
                                if let message {
                                    Text(message).font(.system(size: 11, design: .monospaced))
                                        .foregroundStyle(message == "Profile saved." ? FieldNoteStyle.sage : FieldNoteStyle.clay)
                                }
                            }
                        }

                        FieldNotePanel(padding: 17) {
                            VStack(alignment: .leading, spacing: 13) {
                                SectionEyebrow(text: "FieldNote Plus")
                                Text(session.isPremium ? "Your subscription is active." : "Build a clearer picture of your progress.")
                                    .font(.system(size: 15, weight: .medium, design: .rounded)).foregroundStyle(FieldNoteStyle.ink)
                                Text("Choose monthly or yearly billing. Subscriptions renew automatically until cancelled in your Apple account settings.")
                                    .font(.system(size: 11, design: .monospaced)).lineSpacing(3).foregroundStyle(FieldNoteStyle.muted)
                                if billing.isLoading && billing.products.isEmpty {
                                    ProgressView("Loading plans…").tint(FieldNoteStyle.accent)
                                } else if billing.products.isEmpty {
                                    Text("Plans are unavailable right now.")
                                        .font(.system(size: 12, design: .monospaced)).foregroundStyle(FieldNoteStyle.muted)
                                } else {
                                    ForEach(billing.products, id: \.id) { product in
                                        Button { Task { await billing.purchase(product) } } label: {
                                            HStack {
                                                VStack(alignment: .leading, spacing: 3) {
                                                    Text(product.id == BillingManager.monthlyProductID ? "Monthly" : "Annual")
                                                        .font(.system(size: 14, weight: .semibold, design: .rounded))
                                                    Text(product.displayPrice + (product.id == BillingManager.monthlyProductID ? " / month" : " / year"))
                                                        .font(.system(size: 11, design: .monospaced)).foregroundStyle(FieldNoteStyle.muted)
                                                }
                                                Spacer()
                                                Text(session.isPremium ? "ACTIVE" : "Choose")
                                                    .font(.system(size: 10, weight: .medium, design: .monospaced)).tracking(1)
                                                    .foregroundStyle(FieldNoteStyle.accent)
                                            }
                                            .padding(13)
                                            .background(FieldNoteStyle.paper, in: RoundedRectangle(cornerRadius: 13))
                                            .overlay(RoundedRectangle(cornerRadius: 13).stroke(FieldNoteStyle.line, lineWidth: 1))
                                        }
                                        .buttonStyle(.plain)
                                        .disabled(session.isPremium)
                                    }
                                }
                                Button("Restore purchases") { Task { await billing.restore() } }
                                    .font(.system(size: 12, weight: .medium, design: .rounded)).foregroundStyle(FieldNoteStyle.accent)
                                if let billingMessage = billing.message {
                                    Text(billingMessage).font(.system(size: 11, design: .monospaced)).foregroundStyle(FieldNoteStyle.muted)
                                }
                                Text("Payment is charged to your Apple Account. Manage or cancel your subscription in Settings.")
                                    .font(.system(size: 10, design: .monospaced)).lineSpacing(2).foregroundStyle(FieldNoteStyle.muted)
                            }
                        }

                        FieldNotePanel(padding: 17) {
                            VStack(alignment: .leading, spacing: 10) {
                                SectionEyebrow(text: "Your data")
                                Text("Your check-ins, measurements, notes and progress photos are private to your account.")
                                    .font(.system(size: 13, design: .rounded)).lineSpacing(4).foregroundStyle(FieldNoteStyle.ink)
                                Divider().overlay(FieldNoteStyle.line)
                                Button(role: .destructive) {
                                    showingDeleteAccount = true
                                } label: {
                                    HStack {
                                        Label("Delete account", systemImage: "trash")
                                        Spacer()
                                        Image(systemName: "chevron.right")
                                    }
                                    .font(.system(size: 15, weight: .semibold, design: .rounded))
                                    .foregroundStyle(FieldNoteStyle.clay)
                                    .padding(.vertical, 12)
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                                .disabled(busy || session.isDeletingAccount)
                            }
                        }

                        Button(role: .destructive) { Task { await session.signOut(); dismiss() } } label: {
                            Text("Sign out")
                                .font(.system(size: 14, weight: .medium, design: .rounded))
                                .foregroundStyle(FieldNoteStyle.muted)
                                .frame(maxWidth: .infinity).padding(.vertical, 14)
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.horizontal, 20).padding(.top, 18).padding(.bottom, 30)
                }
            }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }.foregroundStyle(FieldNoteStyle.accent)
                }
            }
            .toolbarBackground(FieldNoteStyle.paper, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
            .sheet(isPresented: $showingDeleteAccount) {
                DeleteAccountView()
                    .environmentObject(session)
            }
            .onAppear {
                billing.onEntitlementUpdated = { entitlement in
                    guard session.isSignedIn, !session.isDeletingAccount else { return }
                    session.premiumEntitlement = entitlement
                    session.updateWidgetData()
                }
                hydrate()
                Task { await session.refreshPremiumEntitlement() }
            }
            .onDisappear { billing.onEntitlementUpdated = nil }
        }
    }

    private func fieldLabel(_ text: String) -> some View {
        Text(text.uppercased()).font(.system(size: 9, weight: .medium, design: .monospaced)).tracking(1.5).foregroundStyle(FieldNoteStyle.muted)
    }

    private func save() {
        if ageMode == "age", !age.isEmpty, let years = Int(age), !(13...120).contains(years) {
            message = "Enter an age from 13 to 120."
            return
        }
        if ageMode == "age", !age.isEmpty, Int(age) == nil {
            message = "Enter your age as a whole number."
            return
        }
        busy = true
        message = nil
        Task {
            let dob = ageMode == "birthdate" ? dateOfBirth.apiDateString : nil
            let manualAge = ageMode == "age" ? age : ""
            do { try await session.saveProfile(name: name, sex: sex, dateOfBirth: dob, age: manualAge, height: height, goal: goal); message = "Profile saved." }
            catch { message = error.localizedDescription }
            busy = false
        }
    }

    private func hydrate() {
        guard let profile = session.profile else { return }
        name = profile.display_name ?? ""
        sex = profile.sex
        if let dob = profile.date_of_birth, let parsed = entryDate(dob) {
            ageMode = "birthdate"
            dateOfBirth = parsed
        } else if let ageYears = profile.age_years {
            ageMode = "age"
            age = String(ageYears)
        }
        height = profile.height_cm.map { String($0) } ?? ""
        goal = profile.goal_weight_kg.map { String($0) } ?? ""
    }

    private var latestAllowedBirthDate: Date {
        Calendar.current.date(byAdding: .year, value: -13, to: .now) ?? .now
    }

    private var earliestAllowedBirthDate: Date {
        Calendar.current.date(byAdding: .year, value: -120, to: .now) ?? .distantPast
    }
}

private struct DeleteAccountView: View {
    @EnvironmentObject private var session: AppSession
    @Environment(\.dismiss) private var dismiss
    @State private var password = ""
    @State private var deleting = false
    @State private var deletionError: String?

    var body: some View {
        NavigationStack {
            ZStack {
                FieldNoteBackground()
                ScrollView {
                    VStack(alignment: .leading, spacing: 20) {
                        Label("Delete your account", systemImage: "exclamationmark.triangle")
                            .font(.system(size: 25, weight: .bold, design: .rounded))
                            .foregroundStyle(FieldNoteStyle.clay)
                        Text("This permanently deletes your FieldNote account, profile, check-ins, measurements, notes, progress photos and insights. You will be signed out. This cannot be undone.")
                            .font(.system(size: 15, design: .rounded))
                            .foregroundStyle(FieldNoteStyle.ink)

                        FieldNotePanel(padding: 16) {
                            VStack(alignment: .leading, spacing: 12) {
                                Text("Apple subscriptions")
                                    .font(.system(size: 16, weight: .semibold, design: .rounded))
                                    .foregroundStyle(FieldNoteStyle.ink)
                                Text("If you subscribe to FieldNote Plus through Apple, deleting your FieldNote account does not cancel your subscription. Apple may continue charging you until you cancel it. You can manage or cancel it before or after deleting your account.")
                                    .font(.system(size: 13, design: .rounded))
                                    .foregroundStyle(FieldNoteStyle.muted)
                                Link("Manage Apple subscriptions", destination: URL(string: "https://apps.apple.com/account/subscriptions/")!)
                                    .font(.system(size: 14, weight: .semibold, design: .rounded))
                                    .foregroundStyle(FieldNoteStyle.accent)
                            }
                        }

                        VStack(alignment: .leading, spacing: 9) {
                            Text("Confirm your current password")
                                .font(.system(size: 15, weight: .semibold, design: .rounded))
                                .foregroundStyle(FieldNoteStyle.ink)
                            SecureField("Password", text: $password)
                                .textContentType(.password)
                                .profileInputStyle()
                                .disabled(deleting)
                        }

                        if let deletionError {
                            Text(deletionError)
                                .font(.system(size: 13, design: .rounded))
                                .foregroundStyle(FieldNoteStyle.clay)
                                .accessibilityLabel("Account deletion error: \(deletionError)")
                        }

                        Button(role: .destructive, action: delete) {
                            HStack {
                                Spacer()
                                if deleting { ProgressView().tint(.white) }
                                Text(deleting ? "Deleting account…" : "Permanently delete account")
                                    .font(.system(size: 15, weight: .bold, design: .rounded))
                                Spacer()
                            }
                            .padding(.vertical, 15)
                            .foregroundStyle(.white)
                            .background(Color.red.opacity(0.9), in: RoundedRectangle(cornerRadius: 15))
                        }
                        .buttonStyle(.plain)
                        .disabled(deleting || password.isEmpty)
                        .opacity(deleting || password.isEmpty ? 0.6 : 1)
                    }
                    .padding(22)
                }
                .scrollDismissesKeyboard(.interactively)
            }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Cancel") { dismiss() }
                        .disabled(deleting)
                        .foregroundStyle(FieldNoteStyle.accent)
                }
            }
            .toolbarBackground(FieldNoteStyle.paper, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
            .interactiveDismissDisabled(deleting)
        }
    }

    private func delete() {
        guard !deleting, !password.isEmpty else { return }
        let suppliedPassword = password
        password = ""
        deletionError = nil
        deleting = true
        Task {
            defer { deleting = false }
            do {
                try await session.deleteAccount(password: suppliedPassword)
                dismiss()
            } catch {
                deletionError = error.localizedDescription
            }
        }
    }
}

private extension Date {
    var apiDateString: String {
        let parts = Calendar.current.dateComponents([.year, .month, .day], from: self)
        return String(format: "%04d-%02d-%02d", parts.year ?? 2000, parts.month ?? 1, parts.day ?? 1)
    }
}

private extension View {
    func profileInputStyle() -> some View {
        self.font(.system(size: 15, weight: .regular, design: .rounded))
            .foregroundStyle(FieldNoteStyle.ink)
            .padding(.horizontal, 13).padding(.vertical, 11)
            .background(FieldNoteStyle.paper, in: RoundedRectangle(cornerRadius: 13))
            .overlay(RoundedRectangle(cornerRadius: 13).stroke(FieldNoteStyle.line, lineWidth: 1))
    }
}
