import AVFoundation
import ImageIO
import PhotosUI
import SwiftUI
import UniformTypeIdentifiers

struct ExercisesView: View {
    @Environment(AppContainer.self) private var container
    @State private var searchText = ""
    @State private var category: ExerciseCategory?
    @State private var showNewExercise = false

    private var catalogExercises: [CatalogExercise] {
        container.exerciseCatalog.exercises.filter {
            (category == nil || $0.category == category) &&
            (searchText.isEmpty ||
             $0.name(in: container.settings.language).localizedCaseInsensitiveContains(searchText) ||
             $0.muscles(in: container.settings.language).localizedCaseInsensitiveContains(searchText))
        }
    }

    private var customExercises: [CustomExercise] {
        container.store.customExercises.filter {
            (category == nil || $0.category == category) &&
            (searchText.isEmpty ||
             $0.name.localizedCaseInsensitiveContains(searchText) ||
             $0.muscleGroupsText.localizedCaseInsensitiveContains(searchText))
        }
    }

    var body: some View {
        ZStack {
            FitKateTheme.background.ignoresSafeArea()
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 12) {
                    categoryPicker
                    if !customExercises.isEmpty {
                        Text("CUSTOM").sectionLabel()
                        ForEach(customExercises) { exercise in
                            NavigationLink {
                                CustomExerciseDetailView(exercise: exercise)
                            } label: {
                                customRow(exercise)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    Text("FIT KATE LIBRARY").sectionLabel()
                    ForEach(catalogExercises) { exercise in
                        NavigationLink {
                            CatalogExerciseDetailView(exercise: exercise)
                        } label: {
                            catalogRow(exercise)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(18)
            }
        }
        .navigationTitle("Exercises")
        .searchable(text: $searchText, prompt: "Search exercises")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { showNewExercise = true } label: { Image(systemName: "plus") }
            }
        }
        .sheet(isPresented: $showNewExercise) {
            NavigationStack { CustomExerciseEditorView(exercise: nil) }
        }
    }

    private var categoryPicker: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                categoryButton(
                    container.settings.language.localized("All"),
                    selected: category == nil
                ) { category = nil }
                ForEach(ExerciseCategory.allCases) { item in
                    categoryButton(
                        item.title(in: container.settings.language),
                        selected: category == item
                    ) { category = item }
                }
            }
        }
    }

    private func categoryButton(_ title: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title).font(.subheadline.weight(.semibold))
                .padding(.horizontal, 13).padding(.vertical, 8)
                .background(selected ? FitKateTheme.accent : FitKateTheme.surface, in: Capsule())
        }
        .buttonStyle(.plain)
    }

    private func catalogRow(_ exercise: CatalogExercise) -> some View {
        HStack(spacing: 14) {
            exerciseIcon(exercise.symbol, color: color(exercise.category))
            VStack(alignment: .leading, spacing: 4) {
                Text(exercise.name(in: container.settings.language)).font(.headline).foregroundStyle(.white)
                Text(
                    "\(exercise.muscles(in: container.settings.language)) • \(exercise.equipment(in: container.settings.language))"
                )
                    .font(.caption).foregroundStyle(FitKateTheme.textSecondary).lineLimit(1)
            }
            Spacer()
            Image(systemName: "chevron.right").font(.caption).foregroundStyle(FitKateTheme.textSecondary)
        }
        .fitKateCard()
    }

    private func customRow(_ exercise: CustomExercise) -> some View {
        HStack(spacing: 14) {
            exerciseIcon(exercise.mediaType == .video ? "video.fill" : "photo.fill", color: color(exercise.category))
            VStack(alignment: .leading, spacing: 4) {
                Text(exercise.name).font(.headline).foregroundStyle(.white)
                Text(
                    "\(exercise.muscleGroupsText.isEmpty ? exercise.category.title(in: container.settings.language) : exercise.muscleGroupsText) • \(container.settings.language.localized("Custom"))"
                )
                    .font(.caption).foregroundStyle(FitKateTheme.textSecondary).lineLimit(1)
            }
            Spacer()
            Image(systemName: "chevron.right").font(.caption).foregroundStyle(FitKateTheme.textSecondary)
        }
        .fitKateCard()
    }

    private func exerciseIcon(_ symbol: String, color: Color) -> some View {
        Image(systemName: symbol)
            .font(.title2)
            .foregroundStyle(color)
            .frame(width: 52, height: 52)
            .background(color.opacity(0.14), in: RoundedRectangle(cornerRadius: 14))
    }

    private func color(_ category: ExerciseCategory) -> Color {
        switch category {
        case .bodyweight: FitKateTheme.accent
        case .dumbbell: FitKateTheme.transition
        case .mobility: FitKateTheme.rest
        case .stretching: FitKateTheme.success
        }
    }
}

private extension View {
    func sectionLabel() -> some View {
        self
            .font(.caption.weight(.bold))
            .tracking(1.2)
            .foregroundStyle(FitKateTheme.textSecondary)
            .padding(.top, 10)
    }
}

struct CatalogExerciseDetailView: View {
    @Environment(AppContainer.self) private var container
    let exercise: CatalogExercise

    var body: some View {
        ZStack {
            FitKateTheme.background.ignoresSafeArea()
            ScrollView {
                VStack(spacing: 20) {
                    Image(systemName: exercise.symbol)
                        .font(.system(size: 74, weight: .bold))
                        .foregroundStyle(FitKateTheme.accent)
                        .frame(maxWidth: .infinity)
                        .frame(height: 210)
                        .background(FitKateTheme.accent.opacity(0.1), in: RoundedRectangle(cornerRadius: 28))
                    VStack(alignment: .leading, spacing: 12) {
                        Text(exercise.name(in: container.settings.language))
                            .font(.system(.largeTitle, design: .rounded, weight: .black))
                        Label(
                            exercise.muscles(in: container.settings.language),
                            systemImage: "figure.strengthtraining.traditional"
                        )
                        Label(
                            exercise.equipment(in: container.settings.language),
                            systemImage: "shippingbox.fill"
                        )
                        Divider().overlay(Color.white.opacity(0.2))
                        Text("Instructions").font(.headline)
                        Text(exercise.instruction(in: container.settings.language))
                            .foregroundStyle(FitKateTheme.textSecondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .fitKateCard()
                }
                .padding(18)
            }
        }
        .navigationTitle("Exercise")
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct CustomExerciseDetailView: View {
    @Environment(AppContainer.self) private var container
    @Environment(\.dismiss) private var dismiss
    let exercise: CustomExercise
    @State private var showEdit = false
    @State private var showDelete = false

    var body: some View {
        ZStack {
            FitKateTheme.background.ignoresSafeArea()
            ScrollView {
                VStack(spacing: 18) {
                    mediaView
                    VStack(alignment: .leading, spacing: 12) {
                        Text(exercise.name)
                            .font(.system(.largeTitle, design: .rounded, weight: .black))
                        Label(
                            exercise.muscleGroupsText.isEmpty
                                ? container.settings.language.localized("Not specified")
                                : exercise.muscleGroupsText,
                            systemImage: "figure.strengthtraining.traditional"
                        )
                        Label(
                            exercise.equipmentText.isEmpty
                                ? container.settings.language.localized("No equipment")
                                : exercise.equipmentText,
                            systemImage: "shippingbox.fill"
                        )
                        if !exercise.instructionsText.isEmpty {
                            Divider().overlay(Color.white.opacity(0.2))
                            Text("Instructions").font(.headline)
                            Text(exercise.instructionsText).foregroundStyle(FitKateTheme.textSecondary)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .fitKateCard()
                }
                .padding(18)
            }
        }
        .navigationTitle("Custom exercise")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button("Edit", systemImage: "pencil") { showEdit = true }
                    Button("Delete", systemImage: "trash", role: .destructive) { showDelete = true }
                } label: { Image(systemName: "ellipsis.circle") }
            }
        }
        .sheet(isPresented: $showEdit) {
            NavigationStack { CustomExerciseEditorView(exercise: exercise) }
        }
        .confirmationDialog("Delete this exercise?", isPresented: $showDelete) {
            Button("Delete", role: .destructive) {
                let path = exercise.mediaPath
                container.store.delete(exercise)
                Task { await container.mediaStorage.remove(relativePath: path) }
                dismiss()
            }
        } message: {
            Text("Existing workouts keep the exercise name in their saved snapshots.")
        }
    }

    @ViewBuilder
    private var mediaView: some View {
        if let path = exercise.mediaPath {
            ExerciseMediaView(url: container.mediaStorageURL(path), type: exercise.mediaType)
                .frame(height: 240)
                .clipShape(RoundedRectangle(cornerRadius: 26))
        } else {
            Image(systemName: "figure.strengthtraining.functional")
                .font(.system(size: 70))
                .foregroundStyle(FitKateTheme.accent)
                .frame(maxWidth: .infinity)
                .frame(height: 220)
                .background(FitKateTheme.accent.opacity(0.1), in: RoundedRectangle(cornerRadius: 26))
        }
    }
}

struct CustomExerciseEditorView: View {
    @Environment(AppContainer.self) private var container
    @Environment(\.dismiss) private var dismiss
    let exercise: CustomExercise?

    @State private var name: String
    @State private var instructions: String
    @State private var muscles: String
    @State private var equipment: String
    @State private var category: ExerciseCategory
    @State private var selectedItem: PhotosPickerItem?
    @State private var mediaPath: String?
    @State private var mediaType: ExerciseMediaType?
    @State private var importStatus: String?
    @State private var isImporting = false
    @State private var importedPathDuringEditing: String?
    @State private var didSave = false

    init(exercise: CustomExercise?) {
        self.exercise = exercise
        _name = State(initialValue: exercise?.name ?? "")
        _instructions = State(initialValue: exercise?.instructionsText ?? "")
        _muscles = State(initialValue: exercise?.muscleGroupsText ?? "")
        _equipment = State(initialValue: exercise?.equipmentText ?? "")
        _category = State(initialValue: exercise?.category ?? .bodyweight)
        _mediaPath = State(initialValue: exercise?.mediaPath)
        _mediaType = State(initialValue: exercise?.mediaType)
    }

    var body: some View {
        Form {
            Section("Exercise") {
                TextField("Name", text: $name)
                Picker("Category", selection: $category) {
                    ForEach(ExerciseCategory.allCases) {
                        Text($0.title(in: container.settings.language)).tag($0)
                    }
                }
                TextField("Muscle groups", text: $muscles)
                TextField("Equipment", text: $equipment)
            }
            Section("Instructions") {
                TextEditor(text: $instructions).frame(minHeight: 120)
            }
            Section {
                PhotosPicker(
                    mediaPath == nil ? "Choose photo, GIF, or video" : "Replace media",
                    selection: $selectedItem,
                    matching: .any(of: [.images, .videos])
                )
                if isImporting { ProgressView("Processing media") }
                if let importStatus {
                    Text(importStatus).font(.caption).foregroundStyle(.red)
                }
                if mediaPath != nil {
                    Button("Remove media", role: .destructive) {
                        if let importedPathDuringEditing {
                            Task { await container.mediaStorage.remove(relativePath: importedPathDuringEditing) }
                            self.importedPathDuringEditing = nil
                        }
                        mediaPath = nil
                        mediaType = nil
                    }
                }
            } footer: {
                Text("Images are resized to 2048 px. GIFs are limited to 25 MB; videos to 60 seconds and 100 MB.")
            }
        }
        .navigationTitle(
            exercise == nil
                ? container.settings.language.localized("New exercise")
                : container.settings.language.localized("Edit exercise")
        )
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel") { dismiss() }
                    .disabled(isImporting)
            }
            ToolbarItem(placement: .confirmationAction) {
                Button("Save") { save() }
                    .fontWeight(.bold)
                    .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || isImporting)
            }
        }
        .onChange(of: selectedItem) { _, item in
            guard let item else { return }
            Task { await importItem(item) }
        }
        .interactiveDismissDisabled(isImporting)
        .onDisappear {
            guard !didSave, let importedPathDuringEditing else { return }
            Task { await container.mediaStorage.remove(relativePath: importedPathDuringEditing) }
        }
    }

    private func importItem(_ item: PhotosPickerItem) async {
        isImporting = true
        importStatus = nil
        do {
            guard let data = try await item.loadTransferable(type: Data.self),
                  let contentType = item.supportedContentTypes.first else {
                throw MediaStorageError.unsupported
            }
            let result = try await container.mediaStorage.importMedia(data: data, contentType: contentType)
            if let oldImported = importedPathDuringEditing {
                await container.mediaStorage.remove(relativePath: oldImported)
            }
            importedPathDuringEditing = result.relativePath
            mediaPath = result.relativePath
            mediaType = result.type
        } catch let error as MediaStorageError {
            importStatus = error.localizedDescription(locale: container.settings.locale)
        } catch {
            importStatus = error.localizedDescription
        }
        isImporting = false
    }

    private func save() {
        if exercise?.mediaPath != mediaPath {
            let oldPath = exercise?.mediaPath
            Task { await container.mediaStorage.remove(relativePath: oldPath) }
        }
        didSave = true
        if importedPathDuringEditing != mediaPath {
            let orphanPath = importedPathDuringEditing
            Task { await container.mediaStorage.remove(relativePath: orphanPath) }
        }
        importedPathDuringEditing = nil
        container.store.upsertExercise(
            existing: exercise,
            name: name.trimmingCharacters(in: .whitespacesAndNewlines),
            instructions: instructions,
            muscles: muscles,
            equipment: equipment,
            category: category,
            mediaPath: mediaPath,
            mediaType: mediaType
        )
        dismiss()
    }
}

struct ExerciseMediaView: View {
    let url: URL
    let type: ExerciseMediaType?

    var body: some View {
        switch type {
        case .video:
            LoopingVideoView(url: url)
        case .gif:
            AnimatedGIFView(url: url)
        case .image:
            if let image = UIImage(contentsOfFile: url.path) {
                Image(uiImage: image).resizable().scaledToFill()
            } else {
                FitKateTheme.surface
                    .overlay { Image(systemName: "photo").font(.largeTitle) }
            }
        case nil:
            FitKateTheme.surface
        }
    }
}

private struct LoopingVideoView: UIViewRepresentable {
    let url: URL

    func makeCoordinator() -> Coordinator {
        Coordinator(url: url)
    }

    func makeUIView(context: Context) -> PlayerSurfaceView {
        let view = PlayerSurfaceView()
        view.player = context.coordinator.player
        context.coordinator.play()
        return view
    }

    func updateUIView(_ uiView: PlayerSurfaceView, context: Context) {
        if context.coordinator.url != url {
            context.coordinator.configure(url: url)
            uiView.player = context.coordinator.player
        }
        context.coordinator.play()
    }

    static func dismantleUIView(_ uiView: PlayerSurfaceView, coordinator: Coordinator) {
        coordinator.player.pause()
    }

    final class Coordinator {
        let player = AVQueuePlayer()
        var looper: AVPlayerLooper?
        var url: URL

        init(url: URL) {
            self.url = url
            player.isMuted = true
            configure(url: url)
        }

        func configure(url: URL) {
            self.url = url
            looper = nil
            player.removeAllItems()
            let item = AVPlayerItem(url: url)
            looper = AVPlayerLooper(player: player, templateItem: item)
        }

        func play() {
            player.play()
        }
    }
}

private final class PlayerSurfaceView: UIView {
    override class var layerClass: AnyClass { AVPlayerLayer.self }

    var player: AVPlayer? {
        get { playerLayer.player }
        set {
            playerLayer.player = newValue
            playerLayer.videoGravity = .resizeAspectFill
        }
    }

    private var playerLayer: AVPlayerLayer {
        layer as! AVPlayerLayer
    }
}

private struct AnimatedGIFView: UIViewRepresentable {
    let url: URL

    func makeUIView(context: Context) -> UIImageView {
        let imageView = UIImageView()
        imageView.contentMode = .scaleAspectFill
        imageView.clipsToBounds = true
        configure(imageView)
        return imageView
    }

    func updateUIView(_ imageView: UIImageView, context: Context) {
        guard imageView.accessibilityIdentifier != url.path else { return }
        configure(imageView)
    }

    private func configure(_ imageView: UIImageView) {
        imageView.accessibilityIdentifier = url.path
        imageView.stopAnimating()
        if let animation = Self.animation(from: url) {
            imageView.image = animation.images.first
            imageView.animationImages = animation.images
            imageView.animationDuration = animation.duration
            imageView.animationRepeatCount = 0
            imageView.startAnimating()
        } else {
            imageView.image = UIImage(contentsOfFile: url.path)
            imageView.animationImages = nil
        }
    }

    private static func animation(from url: URL) -> (images: [UIImage], duration: TimeInterval)? {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
        let count = CGImageSourceGetCount(source)
        guard count > 1 else { return nil }

        var images: [UIImage] = []
        var duration: TimeInterval = 0
        for index in 0..<count {
            guard let image = CGImageSourceCreateImageAtIndex(source, index, nil) else { continue }
            let delay = frameDelay(source: source, index: index)
            duration += delay
            images.append(UIImage(cgImage: image))
        }
        guard !images.isEmpty else { return nil }
        return (images, max(duration, 0.1))
    }

    private static func frameDelay(source: CGImageSource, index: Int) -> TimeInterval {
        guard let properties = CGImageSourceCopyPropertiesAtIndex(source, index, nil) as? [String: Any],
              let gif = properties[kCGImagePropertyGIFDictionary as String] as? [String: Any] else {
            return 0.08
        }
        let unclamped = gif[kCGImagePropertyGIFUnclampedDelayTime as String] as? TimeInterval
        let clamped = gif[kCGImagePropertyGIFDelayTime as String] as? TimeInterval
        return max(unclamped ?? clamped ?? 0.08, 0.02)
    }
}

private extension AppContainer {
    func mediaStorageURL(_ path: String) -> URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return base.appendingPathComponent("FitKateMedia", isDirectory: true).appendingPathComponent(path)
    }
}
