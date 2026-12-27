import Foundation

@MainActor
@Observable
final class SettingsViewModel {
    // MARK: - State

    var notifications: NotificationSettings?
    var altEmail: AlternateEmail?
    var isLoading = true
    var loadError: String?
    var notificationsError: String?
    var sessionExpired = false

    // Alternate email editing state
    var altEmailEditing = false
    var altEmailInput = ""
    var altEmailBusy = false
    var altEmailMessage: String?
    var altEmailError: String?

    // Account deletion state
    var deletionConfirmed = false
    var isRequestingDeletion = false
    var deletionRequested = false
    var deletionError: String?

    /// The signed-in user's handle, shown in the deletion section.
    var handle: String?

    // MARK: - Loading

    func load() async {
        isLoading = true
        loadError = nil

        // Load notification settings
        let notifResult = await APIClient.shared.getNotificationSettings()
        switch notifResult {
        case .success(let settings):
            notifications = settings
        case .error(let message, let unauthorized, _, _):
            if unauthorized {
                sessionExpired = true
                isLoading = false
                return
            }
            loadError = message
        }

        // Load alternate email
        await loadAlternateEmail()

        isLoading = false
    }

    private func loadAlternateEmail() async {
        let result = await APIClient.shared.getAlternateEmail()
        switch result {
        case .success(let email):
            altEmail = email
            altEmailEditing = email.address?.isEmpty ?? true
        case .error(let message, let unauthorized, _, _):
            if unauthorized {
                sessionExpired = true
            } else {
                altEmailError = message
            }
        }
    }

    // MARK: - Notifications

    func updateNotificationSetting(_ update: (inout NotificationSettings) -> Void) {
        guard var settings = notifications else { return }
        let before = settings
        update(&settings)
        notifications = settings
        notificationsError = nil

        Task {
            let result = await APIClient.shared.updateNotificationSettings(settings)
            if case .error(let message, let unauthorized, _, _) = result {
                // Roll back if nothing newer has changed
                if notifications == settings {
                    notifications = before
                }
                if unauthorized {
                    sessionExpired = true
                } else {
                    notificationsError = message
                }
            }
        }
    }

    // MARK: - Alternate Email

    func startEditAltEmail() {
        altEmailEditing = true
        altEmailInput = altEmail?.address ?? ""
        altEmailMessage = nil
        altEmailError = nil
    }

    func cancelEditAltEmail() {
        altEmailEditing = false
        altEmailError = nil
    }

    func saveAltEmail() async {
        let address = altEmailInput.trimmingCharacters(in: .whitespaces)
        guard !address.isEmpty else { return }
        guard !altEmailBusy else { return }

        altEmailBusy = true
        altEmailMessage = nil
        altEmailError = nil

        let result = await APIClient.shared.setAlternateEmail(address)

        switch result {
        case .success(let response):
            await loadAlternateEmail()
            altEmailBusy = false
            altEmailMessage = response.message
        case .error(let message, let unauthorized, _, _):
            altEmailBusy = false
            if unauthorized {
                sessionExpired = true
            } else {
                altEmailError = message
            }
        }
    }

    func resendAltEmail() async {
        guard !altEmailBusy else { return }

        altEmailBusy = true
        altEmailMessage = nil
        altEmailError = nil

        let result = await APIClient.shared.resendAlternateEmailConfirmation()

        switch result {
        case .success(let response):
            altEmailBusy = false
            altEmailMessage = response.message
        case .error(let message, let unauthorized, _, _):
            altEmailBusy = false
            if unauthorized {
                sessionExpired = true
            } else {
                altEmailError = message
            }
        }
    }

    func removeAltEmail() async {
        guard !altEmailBusy else { return }

        altEmailBusy = true
        altEmailMessage = nil
        altEmailError = nil

        let result = await APIClient.shared.setAlternateEmail("")

        switch result {
        case .success:
            await loadAlternateEmail()
            altEmailBusy = false
        case .error(let message, let unauthorized, _, _):
            altEmailBusy = false
            if unauthorized {
                sessionExpired = true
            } else {
                altEmailError = message
            }
        }
    }

    func setAltEmailNotify(_ enabled: Bool) {
        guard let email = altEmail else { return }
        let before = email.sendNotices
        altEmail = AlternateEmail(address: email.address, verified: email.verified, sendNotices: enabled)
        altEmailError = nil

        Task {
            let result = await APIClient.shared.setAlternateEmailNotify(enabled)
            if case .error(let message, let unauthorized, _, _) = result {
                // Roll back
                altEmail = AlternateEmail(address: email.address, verified: email.verified, sendNotices: before)
                if unauthorized {
                    sessionExpired = true
                } else {
                    altEmailError = message
                }
            }
        }
    }

    // MARK: - Account Deletion

    func requestDeletion() async {
        guard deletionConfirmed, !isRequestingDeletion else { return }

        isRequestingDeletion = true
        deletionError = nil

        let result = await APIClient.shared.requestAccountDeletion()

        switch result {
        case .success:
            isRequestingDeletion = false
            deletionRequested = true
        case .error(let message, let unauthorized, _, _):
            isRequestingDeletion = false
            if unauthorized {
                sessionExpired = true
            } else {
                deletionError = message
            }
        }
    }
}
