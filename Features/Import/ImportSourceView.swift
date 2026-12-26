//
//  ImportSourceView.swift
//  SmartBrief
//
//  The import sheet: pick a file or a Photos video, then name it and
//  choose its language. Starting the import is the coordinator's job.
//

import AtlasDesign
import PhotosUI
import SwiftUI
import UniformTypeIdentifiers

struct ImportSourceView: View {
    @Environment(\.adTheme) private var theme
    @State private var picked: PickedMedia?
    @State private var title = ""
    @State private var language = SpeechLanguage.deviceDefault
    @State private var isFileImporterPresented = false
    @State private var photosItem: PhotosPickerItem?
    @State private var isLoadingVideo = false
    @State private var errorMessage: String?
    @State private var didStart = false

    let onStart: (ImportRequest) -> Void
    let onCancel: () -> Void

    var body: some View {
        NavigationStack {
            List {
                if let errorMessage {
                    Section {
                        ADBanner("\(errorMessage)", tone: .destructive, systemImage: "exclamationmark.triangle.fill") {
                            self.errorMessage = nil
                        }
                    }
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
                }
                sourceSection
                if let picked {
                    detailsSection(for: picked)
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle("Import")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel", action: onCancel)
                }
            }
            .fileImporter(
                isPresented: $isFileImporterPresented,
                allowedContentTypes: [.audio, .movie],
                onCompletion: handleFile
            )
            .onChange(of: photosItem) { _, item in
                guard let item else { return }
                Task { await loadVideo(item) }
            }
            // Cancel, swipe down, or a new pick: a Photos copy nobody will import is deleted.
            .onDisappear {
                if !didStart {
                    picked?.discardTemporaryCopy()
                }
            }
        }
    }

    private var sourceSection: some View {
        Section {
            ADListRow(
                "Choose a file",
                subtitle: "m4a, mp3, wav, mp4 or mov",
                systemImage: "doc.fill",
                tileColor: BriefSource.file.tileColor,
                action: { isFileImporterPresented = true }
            )
            PhotosPicker(selection: $photosItem, matching: .videos, photoLibrary: .shared()) {
                ADListRow(
                    "Choose a video from Photos",
                    subtitle: isLoadingVideo ? "Loading video…" : nil,
                    systemImage: "photo.on.rectangle",
                    tileColor: BriefSource.photos.tileColor
                )
            }
            .disabled(isLoadingVideo)
        } header: {
            Text("Source")
        }
    }

    private func detailsSection(for picked: PickedMedia) -> some View {
        Section {
            ADListRow("\(picked.url.lastPathComponent)", systemImage: picked.source.systemImage, tileColor: picked.source.tileColor)
            ADTextField("Title", text: $title, variant: .plain)
            Picker("Language", selection: $language) {
                ForEach(SpeechLanguage.allCases) { language in
                    Text(language.title).tag(language)
                }
            }
            .pickerStyle(.segmented)
        } header: {
            Text("Details")
        } footer: {
            startFooter(for: picked)
        }
    }

    /// Sits in the footer because the list clips its rows to the section's corner radius, which cuts the button's corners.
    private func startFooter(for picked: PickedMedia) -> some View {
        VStack(alignment: .leading, spacing: theme.spacing.small) {
            ADButton("Start", systemImage: "waveform", isFullWidth: true) {
                start(picked)
            }
            .disabled(trimmedTitle.isEmpty)
            Text("The audio stays on this iPhone. Keep SmartBrief open while it transcribes.")
                .padding(.horizontal)
        }
        .padding(.top)
        .listRowInsets(EdgeInsets())
    }

    private var trimmedTitle: String {
        title.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func handleFile(_ result: Result<URL, any Error>) {
        switch result {
        case .success(let url):
            select(PickedMedia(url: url, source: .file))
        case .failure(let error):
            errorMessage = error.localizedDescription
        }
    }

    private func loadVideo(_ item: PhotosPickerItem) async {
        isLoadingVideo = true
        defer {
            isLoadingVideo = false
            photosItem = nil
        }
        do {
            guard let movie = try await item.loadTransferable(type: PickedMovie.self) else {
                errorMessage = String(localized: "This video could not be loaded")
                return
            }
            select(PickedMedia(url: movie.url, source: .photos))
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func select(_ media: PickedMedia) {
        errorMessage = nil
        if picked != media {
            picked?.discardTemporaryCopy()
        }
        picked = media
        title = media.source == .photos ? String(localized: "Video \(Date.now.formatted(date: .abbreviated, time: .shortened))") : media.suggestedTitle
    }

    private func start(_ picked: PickedMedia) {
        didStart = true
        onStart(ImportRequest(
            url: picked.url,
            title: trimmedTitle,
            source: picked.source,
            locale: language.locale,
            deletesFileWhenDone: picked.isTemporaryCopy
        ))
    }
}

#Preview {
    ImportSourceView(onStart: { _ in }, onCancel: {})
        .adTheme(.smartBrief)
}
