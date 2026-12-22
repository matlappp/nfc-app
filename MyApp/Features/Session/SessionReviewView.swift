import PhotosUI
import SwiftData
import SwiftUI

/// After a session, Strava style: what you did, a category and a photo, then post it to the feed
/// or keep it to yourself. Also opens from Stats and the feed to edit a past session.
struct SessionReviewView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    let session: FocusSession
    /// True right after the session ends. Changes the title and the way out.
    let isJustFinished: Bool

    @State private var title: String
    @State private var note: String
    @State private var category: SessionCategory?
    @State private var photo: Data?
    @State private var pickerItem: PhotosPickerItem?
    @State private var showsCamera = false
    @State private var isLoadingPhoto = false

    init(session: FocusSession, isJustFinished: Bool = true) {
        self.session = session
        self.isJustFinished = isJustFinished
        _title = State(initialValue: session.title ?? "")
        _note = State(initialValue: session.note ?? "")
        _category = State(initialValue: session.category)
        _photo = State(initialValue: session.photo)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Spacing.xl) {
                    summary
                    details
                    VStack(alignment: .leading, spacing: Spacing.s) {
                        SectionLabel("Category")
                        CategoryGrid(selection: $category)
                    }
                    photoSection
                }
                .padding(.horizontal, Spacing.l)
                .padding(.bottom, Spacing.l)
            }
            .scrollDismissesKeyboard(.interactively)
            .safeAreaInset(edge: .bottom) {
                buttons
            }
            .navigationTitle(isJustFinished ? Text("Session complete") : Text("Session"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(isJustFinished ? "Skip" : "Cancel") { dismiss() }
                }
            }
            .onChange(of: pickerItem) { _, item in
                guard let item else { return }
                Task { await loadPhoto(from: item) }
            }
            .fullScreenCover(isPresented: $showsCamera) {
                CameraPicker { data in
                    Task { await setPhoto(from: data) }
                }
                .ignoresSafeArea()
            }
        }
        .interactiveDismissDisabled(hasChanges)
    }

    // MARK: - Sections

    private var summary: some View {
        let end = session.endedAt ?? .now
        return VStack(spacing: Spacing.s) {
            ClaspGlyph(isClosed: true)
                .frame(width: 32, height: 32)
            Text(DurationFormat.short(session.duration()))
                .appText(.heroMetric)
                .accessibilityLabel(DurationFormat.spoken(session.duration()))
            Text(session.startedAt..<max(end, session.startedAt), format: .interval.hour().minute())
                .appText(.callout)
                .foregroundStyle(Color.textSecondary)
            if let friend = session.joinedFriendName {
                Label("Locked in with \(friend)", systemImage: "person.2")
                    .appText(.caption)
                    .foregroundStyle(Color.textSecondary)
            }
            if session.endedWithEmergency {
                Text("Ended with an emergency unlock")
                    .appText(.caption)
                    .foregroundStyle(Color.textSecondary)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.top, Spacing.m)
        .accessibilityElement(children: .combine)
    }

    private var details: some View {
        VStack(alignment: .leading, spacing: Spacing.s) {
            SectionLabel("What did you do?")
            TextField(defaultTitle, text: $title)
                .appText(.headline)
                .submitLabel(.done)
                .fieldBackground()
                .accessibilityIdentifier("review.title")
            TextField("Details, like pages read or problems solved", text: $note, axis: .vertical)
                .appText(.body)
                .lineLimit(2...6)
                .fieldBackground()
        }
    }

    private var photoSection: some View {
        VStack(alignment: .leading, spacing: Spacing.s) {
            SectionLabel("Photo")
            if let photo {
                PostPhoto(data: photo)
                    .overlay(alignment: .topTrailing) {
                        Button {
                            self.photo = nil
                            pickerItem = nil
                        } label: {
                            Image(systemName: "xmark")
                                .font(.footnote.weight(.bold))
                                .frame(width: 32, height: 32)
                                .background(.regularMaterial, in: .circle)
                        }
                        .buttonStyle(.plain)
                        .padding(Spacing.s)
                        .accessibilityLabel("Remove photo")
                    }
            } else {
                HStack(spacing: Spacing.s) {
                    PhotosPicker(selection: $pickerItem, matching: .images) {
                        Label("Add photo", systemImage: "photo")
                            .photoButtonLabel()
                    }
                    if CameraPicker.isAvailable {
                        Button {
                            showsCamera = true
                        } label: {
                            Label("Take photo", systemImage: "camera")
                                .photoButtonLabel()
                        }
                    }
                }
                .buttonStyle(.plain)
                .disabled(isLoadingPhoto)
                .overlay {
                    if isLoadingPhoto {
                        ProgressView()
                    }
                }
                Text("Your desk, your notes, the view. Whatever shows what you did.")
                    .appText(.caption)
                    .foregroundStyle(Color.textSecondary)
            }
        }
    }

    private var buttons: some View {
        VStack(spacing: Spacing.xxs) {
            Button(session.isPosted ? "Update post" : "Post") {
                save(posting: true)
            }
            .buttonStyle(.claspPrimary)
            .accessibilityIdentifier("review.post")
            Button(session.isPosted ? "Remove from feed" : "Keep it private") {
                save(posting: false)
            }
            .buttonStyle(.claspSecondary)
        }
        .padding(.horizontal, Spacing.l)
        .padding(.top, Spacing.s)
        .background(Color.surfaceBase)
    }

    // MARK: - Data

    private var defaultTitle: String {
        session.isScheduled ? session.modeName : FocusSession.defaultTitle(startingAt: session.startedAt)
    }

    private var hasChanges: Bool {
        title != (session.title ?? "") || note != (session.note ?? "") || category != session.category || photo != session.photo
    }

    private func loadPhoto(from item: PhotosPickerItem) async {
        isLoadingPhoto = true
        defer { isLoadingPhoto = false }
        guard let data = try? await item.loadTransferable(type: Data.self) else { return }
        await setPhoto(from: data)
    }

    private func setPhoto(from data: Data) async {
        if let prepared = await PhotoProcessing.preparedJPEG(from: data) {
            photo = prepared
        }
    }

    private func save(posting: Bool) {
        let title = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let note = note.trimmingCharacters(in: .whitespacesAndNewlines)
        session.title = title.isEmpty ? nil : title
        session.note = note.isEmpty ? nil : note
        session.category = category
        session.photo = photo
        session.postedAt = posting ? (session.postedAt ?? .now) : nil
        try? context.save()
        dismiss()
    }
}

private extension View {
    /// The soft rounded field used on this screen.
    func fieldBackground() -> some View {
        padding(Spacing.m)
            .background(Color.fillSubtle, in: .rect(cornerRadius: Radius.s, style: .continuous))
    }

    func photoButtonLabel() -> some View {
        appText(.callout)
            .frame(maxWidth: .infinity, minHeight: 54)
            .background(Color.fillSubtle, in: .rect(cornerRadius: Radius.s, style: .continuous))
            .contentShape(.rect)
    }
}

#Preview {
    Text(verbatim: "")
        .sheet(isPresented: .constant(true)) {
            SessionReviewView(session: FocusSession(
                startedAt: .now.addingTimeInterval(-8_040),
                endedAt: .now,
                modeName: "Focus"
            ))
        }
        .previewEnvironment()
}
