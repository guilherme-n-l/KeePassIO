import KPAppState
import KPPlatform
import KPSession
import SwiftUI
import UniformTypeIdentifiers

/// The list of databases the user has added.
struct LibraryView: View {
    @Environment(AppModel.self) private var model
    @State private var isImporting = false
    @State private var isCreating = false
    @State private var isShowingSettings = false
    @State private var path = NavigationPath()
    @State private var renaming: DatabaseReference?
    @State private var aliasText = ""
    @State private var removing: DatabaseReference?
    @State private var sharing: SharedFile?

    var body: some View {
        NavigationStack(path: $path) {
            SwiftUI.Group {
                if model.databases.isEmpty {
                    ContentUnavailableView {
                        Label {
                            Text("No Databases")
                        } icon: {
                            Image("Logo")
                                .resizable()
                                .scaledToFit()
                                .foregroundStyle(.tint)
                        }
                    } description: {
                        Text("Open a KeePass database (.kdbx) from the Files app to get started.")
                    } actions: {
                        Button("Open Database") { isImporting = true }
                            .buttonStyle(.borderedProminent)
                            .accessibilityIdentifier("library.open")
                        Button("New Database") { isCreating = true }
                            .accessibilityIdentifier("library.new")
                    }
                } else {
                    List {
                        AutoFillPromptCard()
                        ForEach(model.databases) { reference in
                            NavigationLink(value: reference.id) {
                                DatabaseRow(
                                    reference: reference,
                                    isUnlocked: model.isUnlocked(reference.id),
                                    isQuickCreateTarget: model.settings.quickCreateDatabaseID == reference.id
                                )
                            }
                            .contextMenu { quickActions(for: reference) }
                            // Removing only forgets the database, so it's
                            // called Remove, not Delete, and asks first like
                            // the long-press menu. No full swipe, which
                            // would skip the question.
                            .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                                Button("Remove", systemImage: "minus.circle") { removing = reference }
                                    .tint(.red)
                                    .accessibilityIdentifier("library.remove")
                            }
                            .accessibilityIdentifier("library.database.\(reference.name)")
                        }
                    }
                }
            }
            .navigationTitle("KeePassIO")
            .navigationDestination(for: UUID.self) { id in
                if let reference = model.databases.first(where: { $0.id == id }) {
                    DatabaseContainerView(reference: reference)
                }
            }
            .navigationDestination(for: DatabaseRoute.self) { route in
                destination(for: route)
            }
            .onChange(of: path) { oldPath, newPath in
                // Opening a database from the library is a fresh visit:
                // Face ID may be offered again.
                if oldPath.isEmpty, !newPath.isEmpty {
                    model.lockedByUser.removeAll()
                }
                // Going back to the library closes the database, as in
                // KeePassium; opening it again asks for Face ID or the
                // password.
                if newPath.isEmpty {
                    model.closeAll()
                }
            }
            .onChange(of: model.lockCount) {
                // Screens inside a database can't show anything once it's
                // locked: go back to its unlock screen.
                if path.count > 1 {
                    path.removeLast(path.count - 1)
                }
            }
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        isShowingSettings = true
                    } label: {
                        Label("Settings", systemImage: "gear")
                    }
                    .accessibilityIdentifier("library.settings")
                }
                ToolbarItem(placement: .primaryAction) {
                    Menu {
                        Button("Open Database", systemImage: "folder") { isImporting = true }
                        Button("New Database", systemImage: "plus.rectangle.on.folder") { isCreating = true }
                    } label: {
                        Label("Add Database", systemImage: "plus")
                    }
                    .accessibilityIdentifier("library.add")
                }
            }
            .fileImporter(isPresented: $isImporting, allowedContentTypes: [.keepassDatabase, .data]) { result in
                if case .success(let url) = result {
                    Task { await model.addDatabase(at: url) }
                }
            }
            .sheet(isPresented: $isCreating) {
                NewDatabaseView { id in
                    path.append(id)
                }
            }
            .sheet(isPresented: $isShowingSettings) {
                SettingsView()
            }
            .sheet(item: $sharing) { file in
                ShareSheet(items: [file.url])
                    .presentationDetents([.medium, .large])
                    .onDisappear {
                        // The copy was only for sharing.
                        try? FileManager.default.removeItem(at: file.url.deletingLastPathComponent())
                    }
            }
            .alert(
                "Rename",
                isPresented: Binding(get: { renaming != nil }, set: { if !$0 { renaming = nil } }),
                presenting: renaming
            ) { reference in
                TextField(reference.displayName, text: $aliasText)
                    .accessibilityIdentifier("library.rename.field")
                Button("Cancel", role: .cancel) {}
                Button("Rename") {
                    Task { await model.rename(reference.id, to: aliasText) }
                }
                .accessibilityIdentifier("library.rename.confirm")
            } message: { reference in
                Text(
                    "Shown in the library instead of the file name, \(reference.displayName). Leave empty to use the file name."
                )
            }
            .confirmationDialog(
                "Remove from Library?",
                isPresented: Binding(get: { removing != nil }, set: { if !$0 { removing = nil } }),
                titleVisibility: .visible,
                presenting: removing
            ) { reference in
                Button("Remove \(reference.name)", role: .destructive) {
                    Task { await model.removeDatabase(reference.id) }
                }
            } message: { _ in
                Text("The file itself stays where it is in the Files app.")
            }
            .onChange(of: model.quickCreateRequested) { _, requested in
                guard requested else { return }
                let target = model.settings.quickCreateDatabaseID ?? model.databases.first?.id
                if let target, path.isEmpty {
                    path.append(target)
                }
            }
        }
        // On the stack itself, so screens pushed onto it see it too; set on
        // the library's root content, pushed group screens didn't.
        .environment(
            \.goToDatabaseLevel,
            GoToDatabaseLevelAction { level in
                // The path is [database, group, group, ...] while a group is
                // on screen, so level n is n + 1 items deep.
                let extra = path.count - 1 - level
                if extra > 0 {
                    path.removeLast(extra)
                }
            }
        )
        // On the stack, not its root content, so errors from a database on
        // screen, such as a failed save, show there too.
        .alert(
            "Something Went Wrong",
            isPresented: Binding(
                get: { model.errorMessage != nil },
                set: { if !$0 { model.errorMessage = nil } }
            )
        ) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(model.errorMessage ?? "")
        }
    }
}

extension LibraryView {
    @ViewBuilder
    private func destination(for route: DatabaseRoute) -> some View {
        switch route {
        case .group(let databaseID, let groupID):
            if let session = unlockedSession(databaseID) {
                GroupView(session: session, databaseID: databaseID, groupID: groupID)
            }
        case .entry(let databaseID, let entryID):
            if let session = unlockedSession(databaseID) {
                EntryDetailView(session: session, databaseID: databaseID, entryID: entryID)
            }
        case .history(let databaseID, let entryID):
            if let session = unlockedSession(databaseID) {
                EntryHistoryView(session: session, entryID: entryID)
            }
        }
    }

    private func unlockedSession(_ databaseID: UUID) -> DatabaseSession? {
        guard let reference = model.databases.first(where: { $0.id == databaseID }) else { return nil }
        let session = model.session(for: reference)
        return session.state == .unlocked ? session : nil
    }

    /// The long-press menu of a database.
    @ViewBuilder
    private func quickActions(for reference: DatabaseReference) -> some View {
        Button("Open", systemImage: "arrow.forward.circle") { path.append(reference.id) }
        if model.isUnlocked(reference.id) {
            Button("Lock", systemImage: "lock") {
                model.lock(model.session(for: reference))
            }
        }
        Button("Quick Create Entry", systemImage: "plus.circle") {
            path = NavigationPath()
            path.append(reference.id)
            model.quickCreateRequested = true
        }
        Button("Share Database…", systemImage: "square.and.arrow.up") {
            Task {
                if let url = await model.shareableCopy(of: reference) {
                    sharing = SharedFile(url: url)
                }
            }
        }
        Button("Rename", systemImage: "pencil") {
            aliasText = reference.alias ?? ""
            renaming = reference
        }
        .accessibilityIdentifier("library.rename")
        if model.settings.quickCreateDatabaseID == reference.id {
            Button("Stop Using for Quick Create", systemImage: "star.slash") {
                Task { await model.setQuickCreateDatabase(nil) }
            }
        } else {
            Button("Use for Quick Create", systemImage: "star") {
                Task { await model.setQuickCreateDatabase(reference.id) }
            }
        }
        if reference.quickUnlockEnabled {
            Button("Forget \(QuickUnlock.biometryName)", systemImage: "faceid") {
                Task { await model.forgetQuickUnlock(for: reference.id) }
            }
        }
        Divider()
        Button("Remove from Library", systemImage: "minus.circle", role: .destructive) {
            removing = reference
        }
    }
}

private struct DatabaseRow: View {
    let reference: DatabaseReference
    let isUnlocked: Bool
    let isQuickCreateTarget: Bool

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: isUnlocked ? "lock.open.fill" : "lock.fill")
                .font(.title2)
                .foregroundStyle(.tint)
                .frame(width: 32)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 4) {
                    Text(reference.name)
                        .font(.headline)
                    if isQuickCreateTarget {
                        Image(systemName: "star.fill")
                            .font(.caption)
                            .foregroundStyle(.yellow)
                            .accessibilityLabel("Quick Create database")
                    }
                }
                if reference.name != reference.displayName {
                    Text(reference.displayName)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                if let lastOpened = reference.lastOpened {
                    Text("Opened \(lastOpened, format: .relative(presentation: .named))")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }
}

extension UTType {
    /// KeePass 2 database files, declared as an imported type in
    /// Config/keepassios-Info.plist.
    static let keepassDatabase = UTType(importedAs: "org.keepass.kdbx", conformingTo: .data)
}
