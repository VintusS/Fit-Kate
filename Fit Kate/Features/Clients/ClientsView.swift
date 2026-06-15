import SwiftUI

struct ClientsView: View {
    @Environment(AppContainer.self) private var container
    @State private var searchText = ""
    @State private var showNewClient = false

    private var clients: [TrainerClient] {
        container.store.clients.filter {
            searchText.isEmpty ||
            $0.name.localizedCaseInsensitiveContains(searchText) ||
            $0.tagsText.localizedCaseInsensitiveContains(searchText)
        }
    }

    var body: some View {
        ZStack {
            FitKateTheme.background.ignoresSafeArea()
            if clients.isEmpty && searchText.isEmpty {
                ContentUnavailableView {
                    Label("No clients yet", systemImage: "person.2")
                } description: {
                    Text("Add a client to track attendance, goals, and coaching notes.")
                } actions: {
                    Button("Add client") { showNewClient = true }
                        .buttonStyle(.borderedProminent)
                        .tint(FitKateTheme.accent)
                }
                .foregroundStyle(.white)
            } else {
                ScrollView {
                    LazyVStack(spacing: 12) {
                        ForEach(clients) { client in
                            NavigationLink {
                                ClientDetailView(client: client)
                            } label: {
                                clientRow(client)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(18)
                }
            }
        }
        .navigationTitle("Clients")
        .searchable(text: $searchText, prompt: "Search clients")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { showNewClient = true } label: { Image(systemName: "person.badge.plus") }
            }
        }
        .sheet(isPresented: $showNewClient) {
            NavigationStack { ClientEditorView(client: nil) }
        }
    }

    private func clientRow(_ client: TrainerClient) -> some View {
        HStack(spacing: 14) {
            Text(initials(client.name))
                .font(.headline)
                .frame(width: 50, height: 50)
                .background(FitKateTheme.heroGradient, in: Circle())
            VStack(alignment: .leading, spacing: 4) {
                Text(client.name)
                    .font(.headline)
                    .foregroundStyle(.white)
                let count = container.store.sessions(for: client.id).count
                Text("\(count) sessions\(client.tags.isEmpty ? "" : " • \(client.tags.joined(separator: ", "))")")
                    .font(.caption)
                    .foregroundStyle(FitKateTheme.textSecondary)
                    .lineLimit(1)
            }
            Spacer()
            Image(systemName: "chevron.right")
                .font(.caption)
                .foregroundStyle(FitKateTheme.textSecondary)
        }
        .fitKateCard()
    }

    private func initials(_ name: String) -> String {
        name.split(separator: " ").prefix(2).compactMap(\.first).map(String.init).joined().uppercased()
    }
}

struct ClientEditorView: View {
    @Environment(AppContainer.self) private var container
    @Environment(\.dismiss) private var dismiss
    let client: TrainerClient?

    @State private var name: String
    @State private var contact: String
    @State private var tags: String
    @State private var goals: String
    @State private var summary: String

    init(client: TrainerClient?) {
        self.client = client
        _name = State(initialValue: client?.name ?? "")
        _contact = State(initialValue: client?.contact ?? "")
        _tags = State(initialValue: client?.tagsText ?? "")
        _goals = State(initialValue: client?.goals ?? "")
        _summary = State(initialValue: client?.coachingSummary ?? "")
    }

    var body: some View {
        Form {
            Section("Profile") {
                TextField("Name", text: $name)
                TextField("Contact (optional)", text: $contact)
                    .textContentType(.telephoneNumber)
                TextField("Tags, separated by commas", text: $tags)
            }
            Section("Goals") {
                TextEditor(text: $goals).frame(minHeight: 100)
            }
            Section("Coaching summary") {
                TextEditor(text: $summary).frame(minHeight: 120)
            }
        }
        .navigationTitle(
            client == nil
                ? container.settings.language.localized("New client")
                : container.settings.language.localized("Edit client")
        )
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
            ToolbarItem(placement: .confirmationAction) {
                Button("Save") {
                    container.store.upsertClient(
                        existing: client,
                        name: name,
                        contact: contact,
                        tags: tags,
                        goals: goals,
                        summary: summary
                    )
                    dismiss()
                }
                .fontWeight(.bold)
                .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
    }
}

struct ClientDetailView: View {
    @Environment(AppContainer.self) private var container
    @Environment(\.dismiss) private var dismiss
    let client: TrainerClient

    @State private var showEdit = false
    @State private var showDelete = false
    @State private var noteText = ""

    private var sessions: [TrainingSession] {
        container.store.sessions(for: client.id)
    }

    var body: some View {
        ZStack {
            FitKateTheme.background.ignoresSafeArea()
            ScrollView {
                VStack(spacing: 18) {
                    profileHeader
                    if !client.goals.isEmpty {
                        detailCard("Goals", text: client.goals, icon: "target")
                    }
                    if !client.coachingSummary.isEmpty {
                        detailCard("Coaching summary", text: client.coachingSummary, icon: "text.bubble.fill")
                    }
                    attendanceCard
                    notesCard
                    historyCard
                }
                .padding(18)
                .padding(.bottom, 30)
            }
        }
        .navigationTitle(client.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button("Edit", systemImage: "pencil") { showEdit = true }
                    Button("Delete client", systemImage: "trash", role: .destructive) { showDelete = true }
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
            }
        }
        .sheet(isPresented: $showEdit) {
            NavigationStack { ClientEditorView(client: client) }
        }
        .confirmationDialog("Delete \(client.name)?", isPresented: $showDelete, titleVisibility: .visible) {
            Button("Delete client", role: .destructive) {
                container.store.delete(client)
                dismiss()
            }
        } message: {
            Text("Historical sessions will keep an anonymized participant record.")
        }
    }

    private var profileHeader: some View {
        VStack(spacing: 12) {
            Text(client.name.split(separator: " ").prefix(2).compactMap(\.first).map(String.init).joined().uppercased())
                .font(.system(size: 30, weight: .black, design: .rounded))
                .frame(width: 92, height: 92)
                .background(FitKateTheme.heroGradient, in: Circle())
            if !client.contact.isEmpty {
                Text(client.contact).foregroundStyle(FitKateTheme.textSecondary)
            }
            if !client.tags.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack {
                        ForEach(client.tags, id: \.self) {
                            Text($0).font(.caption.weight(.semibold))
                                .padding(.horizontal, 10).padding(.vertical, 6)
                                .background(FitKateTheme.raisedSurface, in: Capsule())
                        }
                    }
                }
            }
        }
        .frame(maxWidth: .infinity)
        .fitKateCard()
    }

    private var attendanceCard: some View {
        HStack {
            metric("\(sessions.count)", "Sessions")
            Divider().overlay(Color.white.opacity(0.2))
            metric(
                DurationFormatter.compact(
                    sessions.reduce(0) { $0 + $1.elapsedSeconds },
                    locale: container.settings.locale
                ),
                "Time"
            )
            Divider().overlay(Color.white.opacity(0.2))
            let completed = sessions.flatMap { $0.participants }
                .flatMap(\.stationResults)
                .filter { $0.completion == .completed }.count
            metric("\(completed)", "Stations")
        }
        .frame(height: 66)
        .fitKateCard()
    }

    private func metric(_ value: String, _ label: LocalizedStringKey) -> some View {
        VStack {
            Text(value).font(.headline.monospacedDigit()).lineLimit(1).minimumScaleFactor(0.6)
            Text(label).font(.caption2).foregroundStyle(FitKateTheme.textSecondary)
        }
        .frame(maxWidth: .infinity)
    }

    private var notesCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("Coaching notes", systemImage: "note.text").font(.headline)
            HStack {
                TextField("Add a dated note", text: $noteText, axis: .vertical)
                Button {
                    let trimmed = noteText.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !trimmed.isEmpty else { return }
                    container.store.addNote(trimmed, to: client)
                    noteText = ""
                } label: {
                    Image(systemName: "arrow.up.circle.fill").font(.title2)
                }
                .disabled(noteText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
            ForEach(client.notes) { note in
                VStack(alignment: .leading, spacing: 4) {
                    Text(note.text)
                    Text(note.date, format: .dateTime.day().month().year())
                        .font(.caption2)
                        .foregroundStyle(FitKateTheme.textSecondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.top, 8)
                .overlay(alignment: .top) { Divider().opacity(0.3) }
            }
        }
        .fitKateCard()
    }

    private var historyCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("Session history", systemImage: "clock.arrow.circlepath").font(.headline)
            if sessions.isEmpty {
                Text("No sessions recorded yet.").foregroundStyle(FitKateTheme.textSecondary)
            }
            ForEach(sessions.prefix(10)) { session in
                NavigationLink {
                    SessionDetailView(session: session)
                } label: {
                    HStack {
                        VStack(alignment: .leading) {
                            Text(session.planSnapshot.title)
                                .font(.subheadline.bold())
                                .foregroundStyle(.primary)
                            Text(session.startedAt, format: .dateTime.day().month().year())
                                .font(.caption).foregroundStyle(FitKateTheme.textSecondary)
                        }
                        Spacer()
                        Text(DurationFormatter.compact(
                            session.elapsedSeconds,
                            locale: container.settings.locale
                        ))
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.primary)
                        Image(systemName: "chevron.right")
                            .font(.caption2)
                            .foregroundStyle(.tertiary)
                    }
                }
                .buttonStyle(.plain)
                .padding(.top, 8)
                .overlay(alignment: .top) { Divider().opacity(0.3) }
            }
        }
        .fitKateCard()
    }

    private func detailCard(
        _ title: LocalizedStringKey,
        text: String,
        icon: String
    ) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Label(title, systemImage: icon).font(.headline)
            Text(text).foregroundStyle(FitKateTheme.textSecondary)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .fitKateCard()
    }
}
