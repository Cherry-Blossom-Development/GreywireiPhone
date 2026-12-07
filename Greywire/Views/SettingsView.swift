import SwiftUI

/// Account settings: notification preferences, alternate email, and account deletion.
struct SettingsView: View {
    @State private var viewModel = SettingsViewModel()
    @State private var showRemoveAltEmailConfirm = false
    let handle: String?
    let onSessionExpired: () -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                Spacer().frame(height: 24)

                if viewModel.isLoading {
                    ProgressView()
                        .tint(Color.greywireCopper)
                        .frame(maxWidth: .infinity, alignment: .center)
                        .padding(.top, 40)
                } else {
                    if let error = viewModel.loadError {
                        Text(error)
                            .font(.greywireBody)
                            .foregroundStyle(Color.greywireError)
                            .accessibilityIdentifier("settings-error")
                        Spacer().frame(height: 16)
                    }

                    if viewModel.notifications != nil {
                        notificationsSection
                        Spacer().frame(height: 32)
                    }

                    alternateEmailSection
                    Spacer().frame(height: 32)

                    accountDeletionSection
                }

                Spacer().frame(height: 24)
            }
            .padding(.horizontal, 16)
            .frame(maxWidth: 520, alignment: .center)
            .frame(maxWidth: .infinity)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.greywireBg)
        .navigationTitle("Settings")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(Color.greywireBg, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .toolbarColorScheme(.dark, for: .navigationBar)
        .accessibilityIdentifier("settings-screen")
        .task {
            viewModel.handle = handle
            await viewModel.load()
        }
        .onChange(of: viewModel.sessionExpired) { _, expired in
            if expired {
                onSessionExpired()
            }
        }
        .confirmationDialog(
            "Remove alternate email?",
            isPresented: $showRemoveAltEmailConfirm,
            titleVisibility: .visible
        ) {
            Button("Remove", role: .destructive) {
                Task { await viewModel.removeAltEmail() }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Account notices will go to your main email only.")
        }
    }

    // MARK: - Notifications Section

    @ViewBuilder
    private var notificationsSection: some View {
        Eyebrow("Notifications")
        GreywireCard {
            VStack(alignment: .leading, spacing: 0) {
                settingSwitch(
                    title: "Allow notifications",
                    isOn: Binding(
                        get: { viewModel.notifications?.notificationsEnabled ?? true },
                        set: { newValue in
                            viewModel.updateNotificationSetting { $0.notificationsEnabled = newValue }
                        }
                    ),
                    testTag: "notifications-enabled-switch"
                )

                settingsDivider

                let enabled = viewModel.notifications?.notificationsEnabled ?? true

                settingSwitch(
                    title: "New messages in chat",
                    isOn: Binding(
                        get: { (viewModel.notifications?.notifyChatMessages ?? true) && enabled },
                        set: { newValue in
                            viewModel.updateNotificationSetting { $0.notifyChatMessages = newValue }
                        }
                    ),
                    enabled: enabled,
                    testTag: "notify-chat-switch"
                )

                Spacer().frame(height: 12)

                settingSwitch(
                    title: "Friend requests",
                    isOn: Binding(
                        get: { (viewModel.notifications?.notifyFriendRequests ?? true) && enabled },
                        set: { newValue in
                            viewModel.updateNotificationSetting { $0.notifyFriendRequests = newValue }
                        }
                    ),
                    enabled: enabled,
                    testTag: "notify-friend-requests-switch"
                )

                Spacer().frame(height: 12)

                settingSwitch(
                    title: "Comments on your content",
                    isOn: Binding(
                        get: { (viewModel.notifications?.notifyComments ?? true) && enabled },
                        set: { newValue in
                            viewModel.updateNotificationSetting { $0.notifyComments = newValue }
                        }
                    ),
                    enabled: enabled,
                    testTag: "notify-comments-switch"
                )

                if let error = viewModel.notificationsError {
                    Spacer().frame(height: 12)
                    Text(error)
                        .font(.greywireCaption)
                        .foregroundStyle(Color.greywireError)
                        .accessibilityIdentifier("notifications-error")
                }
            }
        }
        .accessibilityIdentifier("notification-settings")
    }

    // MARK: - Alternate Email Section

    @ViewBuilder
    private var alternateEmailSection: some View {
        Eyebrow("Alternate email")
        GreywireCard {
            VStack(alignment: .leading, spacing: 0) {
                Text("Add a second address so account notices can also reach you there.")
                    .font(.greywireCaption)
                    .foregroundStyle(Color.greywireMuted)

                Spacer().frame(height: 16)

                if let altEmail = viewModel.altEmail {
                    if viewModel.altEmailEditing || (altEmail.address?.isEmpty ?? true) {
                        // Editing mode
                        altEmailForm
                    } else {
                        // Display mode
                        altEmailDisplay(altEmail)
                    }
                }

                if let message = viewModel.altEmailMessage {
                    Spacer().frame(height: 12)
                    Text(message)
                        .font(.greywireBody)
                        .foregroundStyle(Color.greywireSignal)
                        .accessibilityIdentifier("alt-email-message")
                }

                if let error = viewModel.altEmailError {
                    Spacer().frame(height: 12)
                    Text(error)
                        .font(.greywireCaption)
                        .foregroundStyle(Color.greywireError)
                        .accessibilityIdentifier("alt-email-error")
                }
            }
        }
        .accessibilityIdentifier("alternate-email")
    }

    @ViewBuilder
    private var altEmailForm: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Alternate email address")
                .font(.greywireCaption)
                .foregroundStyle(Color.greywireMuted)

            TextField("", text: $viewModel.altEmailInput)
                .textFieldStyle(GreywireTextFieldStyle())
                .keyboardType(.emailAddress)
                .textContentType(.emailAddress)
                .autocapitalization(.none)
                .disabled(viewModel.altEmailBusy)
                .accessibilityIdentifier("alt-email-input")
        }

        Spacer().frame(height: 12)

        GreywireButton(
            title: viewModel.altEmailBusy ? "Sending..." : "Send confirmation email",
            action: { Task { await viewModel.saveAltEmail() } },
            isLoading: viewModel.altEmailBusy,
            isEnabled: !viewModel.altEmailBusy && !viewModel.altEmailInput.trimmingCharacters(in: .whitespaces).isEmpty
        )
        .accessibilityIdentifier("alt-email-save-button")

        if !(viewModel.altEmail?.address?.isEmpty ?? true) {
            Spacer().frame(height: 8)
            GreywireGhostButton(title: "Cancel") {
                viewModel.cancelEditAltEmail()
            }
            .accessibilityIdentifier("alt-email-cancel-button")
        }
    }

    @ViewBuilder
    private func altEmailDisplay(_ altEmail: AlternateEmail) -> some View {
        HStack {
            StatusPill(
                text: altEmail.verified ? "Confirmed" : "Pending",
                dotColor: altEmail.verified ? .greywireSignal : .greywireCopper
            )

            Spacer().frame(width: 12)

            Text(altEmail.address ?? "")
                .font(.greywireMonoSmall)
                .foregroundStyle(Color.greywireText)
                .accessibilityIdentifier("alt-email-address")

            Spacer()
        }

        Spacer().frame(height: 12)

        if altEmail.verified {
            settingSwitch(
                title: "Also send notices to this address",
                isOn: Binding(
                    get: { altEmail.sendNotices },
                    set: { viewModel.setAltEmailNotify($0) }
                ),
                testTag: "alt-email-notify-switch"
            )
        } else {
            Text("Check that inbox for a confirmation link.")
                .font(.greywireCaption)
                .foregroundStyle(Color.greywireMuted)
        }

        Spacer().frame(height: 16)

        HStack(spacing: 8) {
            if !altEmail.verified {
                GreywireGhostButton(title: "Resend") {
                    Task { await viewModel.resendAltEmail() }
                }
                .disabled(viewModel.altEmailBusy)
                .accessibilityIdentifier("alt-email-resend-button")
            }

            GreywireGhostButton(title: "Change") {
                viewModel.startEditAltEmail()
            }
            .disabled(viewModel.altEmailBusy)
            .accessibilityIdentifier("alt-email-change-button")

            GreywireGhostButton(title: "Remove") {
                showRemoveAltEmailConfirm = true
            }
            .disabled(viewModel.altEmailBusy)
            .accessibilityIdentifier("alt-email-remove-button")
        }
    }

    // MARK: - Account Deletion Section

    @ViewBuilder
    private var accountDeletionSection: some View {
        Eyebrow("Account deletion")
        GreywireCard {
            VStack(alignment: .leading, spacing: 0) {
                Text("Requesting deletion will permanently remove your account and all associated data. This can't be undone. An administrator will process your request.")
                    .font(.greywireBody)
                    .foregroundStyle(Color.greywireMuted)

                Spacer().frame(height: 16)

                if viewModel.deletionRequested {
                    Text("Your deletion request has been submitted. An administrator will process it shortly.")
                        .font(.greywireBody)
                        .foregroundStyle(Color.greywireSignal)
                        .accessibilityIdentifier("deletion-requested-message")
                } else {
                    deletionForm
                }
            }
        }
        .accessibilityIdentifier("account-deletion")
    }

    @ViewBuilder
    private var deletionForm: some View {
        if let handle = viewModel.handle {
            Text("Account: @\(handle)")
                .font(.greywireMonoSmall)
                .foregroundStyle(Color.greywireText)
            Spacer().frame(height: 12)
        }

        // Confirmation checkbox
        Button {
            viewModel.deletionConfirmed.toggle()
        } label: {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: viewModel.deletionConfirmed ? "checkmark.square.fill" : "square")
                    .foregroundStyle(viewModel.deletionConfirmed ? Color.greywireCopper : Color.greywireMuted)
                    .font(.system(size: 22))

                Text("I understand this will permanently delete my account and all associated data")
                    .font(.greywireBody)
                    .foregroundStyle(Color.greywireText)
                    .multilineTextAlignment(.leading)
            }
        }
        .buttonStyle(.plain)
        .disabled(viewModel.isRequestingDeletion)
        .accessibilityIdentifier("deletion-confirm-checkbox")

        Spacer().frame(height: 16)

        // Delete button
        Button {
            Task { await viewModel.requestDeletion() }
        } label: {
            HStack {
                if viewModel.isRequestingDeletion {
                    ProgressView()
                        .tint(Color.white)
                        .scaleEffect(0.8)
                    Spacer().frame(width: 8)
                    Text("Sending...")
                } else {
                    Text("Request account deletion")
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .background(
                viewModel.deletionConfirmed && !viewModel.isRequestingDeletion
                    ? Color.red
                    : Color.greywireSurface2
            )
            .foregroundStyle(
                viewModel.deletionConfirmed && !viewModel.isRequestingDeletion
                    ? Color.white
                    : Color.greywireMuted
            )
            .font(.greywireBody.weight(.medium))
            .clipShape(RoundedRectangle(cornerRadius: 10))
        }
        .disabled(!viewModel.deletionConfirmed || viewModel.isRequestingDeletion)
        .accessibilityIdentifier("request-deletion-button")

        if let error = viewModel.deletionError {
            Spacer().frame(height: 12)
            Text(error)
                .font(.greywireCaption)
                .foregroundStyle(Color.greywireError)
                .accessibilityIdentifier("deletion-error")
        }
    }

    // MARK: - Helpers

    @ViewBuilder
    private func settingSwitch(
        title: String,
        isOn: Binding<Bool>,
        enabled: Bool = true,
        description: String? = nil,
        testTag: String
    ) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.greywireTitle)
                    .foregroundStyle(enabled ? Color.greywireText : Color.greywireMuted)

                if let description = description {
                    Text(description)
                        .font(.greywireCaption)
                        .foregroundStyle(Color.greywireMuted)
                }
            }

            Spacer()

            Toggle("", isOn: isOn)
                .toggleStyle(SwitchToggleStyle(tint: Color.greywireCopper))
                .disabled(!enabled)
                .accessibilityIdentifier(testTag)
        }
    }

    private var settingsDivider: some View {
        Rectangle()
            .fill(Color.greywireLine)
            .frame(height: 1)
            .padding(.vertical, 12)
    }
}
