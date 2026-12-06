import SwiftUI

/// The Friends tab showing the user's friends list and friend requests.
struct FriendsView: View {
    @State private var viewModel = FriendsViewModel()
    @State private var viewProfileHandle: String?
    let onSessionExpired: () -> Void
    let onOpenChat: (ChatRoom) -> Void

    var body: some View {
        NavigationStack {
        VStack(spacing: 0) {
            // Top bar with title
            FriendsTopBar(title: "Friends")

            // Section picker
            FriendsSectionPicker(
                selected: $viewModel.selectedSection,
                requestCount: viewModel.requestCount,
                blockedCount: viewModel.blocked.count
            )

            // Content
            if viewModel.isLoading && viewModel.friends.isEmpty {
                Spacer()
                ProgressView()
                    .tint(Color.greywireCopper)
                Spacer()
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        Spacer().frame(height: 16)

                        switch viewModel.selectedSection {
                        case .friends:
                            friendsListContent
                        case .requests:
                            requestsContent
                        case .find:
                            findContent
                        case .blocked:
                            blockedContent
                        }

                        Spacer().frame(height: 24)
                    }
                    .padding(.horizontal, 16)
                    .frame(maxWidth: 632, alignment: .center)
                    .frame(maxWidth: .infinity)
                }
                .refreshable {
                    await viewModel.load()
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.greywireBg)
        .accessibilityIdentifier("friends-screen")
        .task {
            await viewModel.load()
        }
        .onChange(of: viewModel.sessionExpired) { _, expired in
            if expired {
                onSessionExpired()
            }
        }
        .onChange(of: viewModel.dmReady) { _, room in
            if let room {
                viewModel.clearDmReady()
                onOpenChat(room)
            }
        }
        .navigationDestination(item: $viewProfileHandle) { handle in
            UserProfileView(
                handle: handle,
                onSessionExpired: onSessionExpired,
                onOpenChat: onOpenChat
            )
        }
        }
    }

    // MARK: - Friends List Content

    @ViewBuilder
    private var friendsListContent: some View {
        if viewModel.friends.isEmpty {
            emptyFriendsCard
        } else {
            Eyebrow("\(viewModel.friends.count) friend\(viewModel.friends.count == 1 ? "" : "s")")
            Spacer().frame(height: 12)

            ForEach(viewModel.friends) { friend in
                FriendRow(
                    friend: friend,
                    isOpeningDm: viewModel.openingDmFor == friend.id,
                    onViewProfile: {
                        viewProfileHandle = friend.handle
                    },
                    onMessage: {
                        Task { await viewModel.messageFriend(friend) }
                    },
                    onRemove: {
                        Task { await viewModel.removeFriend(friend) }
                    }
                )
                .padding(.bottom, 8)
            }
        }
    }

    private var emptyFriendsCard: some View {
        GreywireCard {
            VStack(alignment: .leading, spacing: 8) {
                Text("No friends yet")
                    .font(.greywireTitle)
                    .foregroundStyle(Color.greywireText)

                Text("Other Greywire musicians will show up here once you connect. Check the Requests tab to see who wants to be friends.")
                    .font(.greywireBody)
                    .foregroundStyle(Color.greywireMuted)
            }
        }
    }

    // MARK: - Requests Content

    @ViewBuilder
    private var requestsContent: some View {
        // Incoming requests
        if !viewModel.requests.isEmpty {
            Eyebrow("Incoming")
            Spacer().frame(height: 12)

            ForEach(viewModel.requests) { request in
                IncomingRequestRow(request: request) {
                    Task { await viewModel.acceptRequest(request) }
                } onDecline: {
                    Task { await viewModel.declineRequest(request) }
                }
                .padding(.bottom, 8)
            }

            Spacer().frame(height: 24)
        }

        // Sent requests
        if !viewModel.sentRequests.isEmpty {
            Eyebrow("Sent")
            Spacer().frame(height: 12)

            ForEach(viewModel.sentRequests) { request in
                SentRequestRow(request: request) {
                    Task { await viewModel.cancelSentRequest(request) }
                }
                .padding(.bottom, 8)
            }
        }

        // Empty state
        if viewModel.requests.isEmpty && viewModel.sentRequests.isEmpty {
            GreywireCard {
                VStack(alignment: .leading, spacing: 8) {
                    Text("No pending requests")
                        .font(.greywireTitle)
                        .foregroundStyle(Color.greywireText)

                    Text("When someone sends you a friend request, it will appear here.")
                        .font(.greywireBody)
                        .foregroundStyle(Color.greywireMuted)
                }
            }
        }
    }

    // MARK: - Find Content

    @ViewBuilder
    private var findContent: some View {
        // Search field
        TextField("Search by username or name", text: Binding(
            get: { viewModel.findQuery },
            set: { viewModel.setFindQuery($0) }
        ))
        .textFieldStyle(GreywireTextFieldStyle())
        .textInputAutocapitalization(.never)
        .autocorrectionDisabled()
        .accessibilityIdentifier("find-search-input")

        Spacer().frame(height: 16)

        // Results or empty state
        if viewModel.findQuery.trimmingCharacters(in: .whitespaces).count < 2 {
            // Not enough characters
            GreywireCard {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Find musicians")
                        .font(.greywireTitle)
                        .foregroundStyle(Color.greywireText)

                    Text("Search for other Greywire musicians by username or name, then send them a friend request.")
                        .font(.greywireBody)
                        .foregroundStyle(Color.greywireMuted)
                }
            }
        } else if viewModel.isSearching {
            // Searching
            HStack {
                Spacer()
                ProgressView()
                    .tint(Color.greywireCopper)
                Spacer()
            }
            .padding(.vertical, 24)
        } else if viewModel.found.isEmpty {
            // No results
            GreywireCard {
                VStack(alignment: .leading, spacing: 8) {
                    Text("No one found")
                        .font(.greywireTitle)
                        .foregroundStyle(Color.greywireText)

                    if let query = viewModel.foundQuery {
                        Text("No Greywire musicians you aren't already connected to match \"\(query)\".")
                            .font(.greywireBody)
                            .foregroundStyle(Color.greywireMuted)
                    }
                }
            }
        } else {
            // Results
            Eyebrow("\(viewModel.found.count) result\(viewModel.found.count == 1 ? "" : "s")")
            Spacer().frame(height: 12)

            ForEach(viewModel.found) { person in
                FoundPersonRow(
                    person: person,
                    isSending: viewModel.sending.contains(person.id),
                    onViewProfile: {
                        viewProfileHandle = person.handle
                    },
                    onAdd: {
                        Task { await viewModel.sendRequest(to: person) }
                    }
                )
                .padding(.bottom, 8)
            }
        }
    }

    // MARK: - Blocked Content

    @ViewBuilder
    private var blockedContent: some View {
        if viewModel.blocked.isEmpty {
            GreywireCard {
                VStack(alignment: .leading, spacing: 8) {
                    Text("No one blocked")
                        .font(.greywireTitle)
                        .foregroundStyle(Color.greywireText)

                    Text("To block someone, open their profile and tap Block. They won't be able to message you or send you friend requests.")
                        .font(.greywireBody)
                        .foregroundStyle(Color.greywireMuted)
                }
            }
        } else {
            Eyebrow("\(viewModel.blocked.count) blocked \(viewModel.blocked.count == 1 ? "person" : "people")")
            Spacer().frame(height: 12)

            ForEach(viewModel.blocked) { person in
                BlockedPersonRow(
                    person: person,
                    onViewProfile: {
                        viewProfileHandle = person.handle
                    },
                    onUnblock: {
                        Task { await viewModel.unblock(person) }
                    }
                )
                .padding(.bottom, 8)
            }
        }
    }
}

// MARK: - Top Bar

private struct FriendsTopBar: View {
    let title: String

    var body: some View {
        VStack(spacing: 0) {
            Text(title)
                .font(.greywireTitle)
                .foregroundStyle(Color.greywireText)
                .frame(maxWidth: .infinity, alignment: .center)
                .padding(.vertical, 12)

            Rectangle()
                .fill(Color.greywireLine)
                .frame(height: 1)
        }
    }
}

// MARK: - Section Picker

private struct FriendsSectionPicker: View {
    @Binding var selected: FriendsSection
    let requestCount: Int
    let blockedCount: Int

    var body: some View {
        HStack(spacing: 0) {
            ForEach(FriendsSection.allCases, id: \.self) { section in
                Button {
                    selected = section
                } label: {
                    HStack(spacing: 4) {
                        Text(section.label)
                            .font(.greywireBody)

                        // Badge for requests (copper) or blocked (muted)
                        if let badge = badgeCount(for: section), badge > 0 {
                            Text("\(badge)")
                                .font(.plexMono(10, weight: .medium))
                                .foregroundStyle(section == .requests ? Color.greywireOnCopper : Color.greywireBg)
                                .padding(.horizontal, 5)
                                .padding(.vertical, 1)
                                .background(section == .requests ? Color.greywireCopper : Color.greywireMuted)
                                .clipShape(Capsule())
                        }
                    }
                    .foregroundStyle(section == selected ? Color.greywireCopper : Color.greywireMuted)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                }
            }
        }
        .background(Color.greywireSurface)
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(Color.greywireLine)
                .frame(height: 1)
        }
    }

    private func badgeCount(for section: FriendsSection) -> Int? {
        switch section {
        case .requests: return requestCount > 0 ? requestCount : nil
        case .blocked: return blockedCount > 0 ? blockedCount : nil
        default: return nil
        }
    }
}

// MARK: - Friend Row

private struct FriendRow: View {
    let friend: Friend
    let isOpeningDm: Bool
    let onViewProfile: () -> Void
    let onMessage: () -> Void
    let onRemove: () -> Void

    @State private var showRemoveConfirm = false

    var body: some View {
        GreywireCard {
            HStack(spacing: 12) {
                // Avatar (tappable to view profile)
                Button(action: onViewProfile) {
                    ProfileAvatar(photoPath: friend.photoPath, name: friend.displayName, size: 44)
                        .overlay(alignment: .bottomTrailing) {
                            // Online indicator
                            if friend.isOnline == true {
                                Circle()
                                    .fill(Color.greywireSignal)
                                    .frame(width: 12, height: 12)
                                    .overlay {
                                        Circle()
                                            .strokeBorder(Color.greywireSurface, lineWidth: 2)
                                    }
                            }
                        }
                }

                // Name (tappable to view profile)
                Button(action: onViewProfile) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(friend.displayName)
                            .font(.greywireTitle)
                            .foregroundStyle(Color.greywireText)

                        Text("@\(friend.handle)")
                            .font(.greywireMonoSmall)
                            .foregroundStyle(Color.greywireMuted)
                    }
                }
                .buttonStyle(.plain)

                Spacer()

                // Message button
                Button(action: onMessage) {
                    if isOpeningDm {
                        ProgressView()
                            .tint(Color.greywireMuted)
                            .scaleEffect(0.8)
                            .frame(width: 32, height: 32)
                    } else {
                        Image(systemName: "bubble.left")
                            .font(.system(size: 16))
                            .foregroundStyle(Color.greywireMuted)
                            .frame(width: 32, height: 32)
                    }
                }
                .disabled(isOpeningDm)
                .accessibilityIdentifier("message-friend-\(friend.id)")

                // Remove button
                Button {
                    showRemoveConfirm = true
                } label: {
                    Image(systemName: "xmark")
                        .font(.caption)
                        .foregroundStyle(Color.greywireMuted)
                        .padding(8)
                }
            }
        }
        .confirmationDialog("Remove friend?", isPresented: $showRemoveConfirm) {
            Button("Remove \(friend.handle)", role: .destructive) {
                onRemove()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("You can send them a friend request again later.")
        }
    }
}

// MARK: - Incoming Request Row

private struct IncomingRequestRow: View {
    let request: FriendRequest
    let onAccept: () -> Void
    let onDecline: () -> Void

    var body: some View {
        GreywireCard {
            HStack(spacing: 12) {
                // Avatar placeholder
                Circle()
                    .fill(Color.greywireSurface2)
                    .frame(width: 44, height: 44)
                    .overlay {
                        Text(request.handle.prefix(1).uppercased())
                            .font(.greywireTitle)
                            .foregroundStyle(Color.greywireMuted)
                    }

                VStack(alignment: .leading, spacing: 2) {
                    Text(request.displayName)
                        .font(.greywireTitle)
                        .foregroundStyle(Color.greywireText)

                    Text("@\(request.handle)")
                        .font(.greywireMonoSmall)
                        .foregroundStyle(Color.greywireMuted)
                }

                Spacer()

                // Accept/Decline buttons
                HStack(spacing: 8) {
                    Button {
                        onDecline()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(Color.greywireMuted)
                            .frame(width: 32, height: 32)
                            .background(Color.greywireSurface2)
                            .clipShape(Circle())
                    }

                    Button {
                        onAccept()
                    } label: {
                        Image(systemName: "checkmark")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(Color.greywireBg)
                            .frame(width: 32, height: 32)
                            .background(Color.greywireCopper)
                            .clipShape(Circle())
                    }
                }
            }
        }
        .accessibilityIdentifier("friend-request-\(request.id)")
    }
}

// MARK: - Sent Request Row

private struct SentRequestRow: View {
    let request: SentFriendRequest
    let onCancel: () -> Void

    @State private var showCancelConfirm = false

    var body: some View {
        GreywireCard {
            HStack(spacing: 12) {
                // Avatar placeholder
                Circle()
                    .fill(Color.greywireSurface2)
                    .frame(width: 44, height: 44)
                    .overlay {
                        Text(request.handle.prefix(1).uppercased())
                            .font(.greywireTitle)
                            .foregroundStyle(Color.greywireMuted)
                    }

                VStack(alignment: .leading, spacing: 2) {
                    Text(request.displayName)
                        .font(.greywireTitle)
                        .foregroundStyle(Color.greywireText)

                    Text("@\(request.handle)")
                        .font(.greywireMonoSmall)
                        .foregroundStyle(Color.greywireMuted)
                }

                Spacer()

                // Pending indicator + cancel
                HStack(spacing: 8) {
                    StatusPill(text: "Pending")

                    Button {
                        showCancelConfirm = true
                    } label: {
                        Image(systemName: "xmark")
                            .font(.caption)
                            .foregroundStyle(Color.greywireMuted)
                            .padding(8)
                    }
                }
            }
        }
        .confirmationDialog("Cancel request?", isPresented: $showCancelConfirm) {
            Button("Cancel request", role: .destructive) {
                onCancel()
            }
            Button("Keep", role: .cancel) {}
        }
    }
}

// MARK: - Found Person Row

private struct FoundPersonRow: View {
    let person: FoundUser
    let isSending: Bool
    let onViewProfile: () -> Void
    let onAdd: () -> Void

    var body: some View {
        GreywireCard {
            HStack(spacing: 12) {
                // Avatar (tappable to view profile)
                Button(action: onViewProfile) {
                    ProfileAvatar(photoPath: person.photoPath, name: person.displayName, size: 44)
                }

                // Name (tappable to view profile)
                Button(action: onViewProfile) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(person.displayName)
                            .font(.greywireTitle)
                            .foregroundStyle(Color.greywireText)

                        Text("@\(person.handle)")
                            .font(.greywireMonoSmall)
                            .foregroundStyle(Color.greywireMuted)
                    }
                }
                .buttonStyle(.plain)

                Spacer()

                // Add button
                Button(action: onAdd) {
                    HStack(spacing: 4) {
                        if isSending {
                            ProgressView()
                                .tint(Color.greywireOnCopper)
                                .scaleEffect(0.8)
                        } else {
                            Image(systemName: "plus")
                                .font(.caption.weight(.semibold))
                        }
                        Text(isSending ? "Sending" : "Add")
                            .font(.spaceGrotesk(13, weight: .medium))
                    }
                    .foregroundStyle(Color.greywireOnCopper)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(Capsule().fill(Color.greywireCopper))
                }
                .disabled(isSending)
                .accessibilityIdentifier("add-friend-\(person.id)")
            }
        }
        .accessibilityIdentifier("found-person-\(person.id)")
    }
}

// MARK: - Blocked Person Row

private struct BlockedPersonRow: View {
    let person: FoundUser
    let onViewProfile: () -> Void
    let onUnblock: () -> Void

    var body: some View {
        GreywireCard {
            HStack(spacing: 12) {
                // Avatar (tappable to view profile)
                Button(action: onViewProfile) {
                    ProfileAvatar(photoPath: person.photoPath, name: person.displayName, size: 44)
                }

                // Name (tappable to view profile)
                Button(action: onViewProfile) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(person.displayName)
                            .font(.greywireTitle)
                            .foregroundStyle(Color.greywireText)

                        Text("@\(person.handle)")
                            .font(.greywireMonoSmall)
                            .foregroundStyle(Color.greywireMuted)
                    }
                }
                .buttonStyle(.plain)

                Spacer()

                // Unblock button
                GreywireGhostButton(title: "Unblock", action: onUnblock)
                    .accessibilityIdentifier("unblock-\(person.id)")
            }
        }
        .accessibilityIdentifier("blocked-person-\(person.id)")
    }
}
