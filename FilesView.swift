import SwiftUI
import UniformTypeIdentifiers
import ImageIO

struct FilesView: View {
    var folder: URL = .documentsDirectory

    @State private var items: [URL] = []
    @State private var search = ""
    @State private var byDate = false
    @State private var importing = false
    @State private var newFolder = false
    @State private var newFile = false
    @State private var renaming: URL?
    @State private var moving: URL?
    @State private var editing: URL?
    @State private var name = ""
    @State private var errorText: String?

    private let fm = FileManager.default

    private var shown: [URL] {
        items
            .filter { search.isEmpty || $0.lastPathComponent.localizedCaseInsensitiveContains(search) }
            .sorted {
                byDate ? date($0) > date($1)
                : $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent) == .orderedAscending
            }
    }

    var body: some View {
        List(shown, id: \.self) { url in
            row(url).contextMenu { menu(url) }
                .swipeActions {
                    Button("Supprimer", role: .destructive) { run { try fm.removeItem(at: url) } }
                }
        }
        .listStyle(.plain)
        .navigationTitle(folder == .documentsDirectory ? "Documents" : folder.lastPathComponent)
        .searchable(text: $search, prompt: "Recherche")
        .toolbar {
            Menu {
                Button { importing = true } label: { Label("Importer des fichiers", systemImage: "square.and.arrow.down") }
                Button { name = ""; newFolder = true } label: { Label("Nouveau dossier", systemImage: "folder.badge.plus") }
                Button { name = "Sans titre.txt"; newFile = true } label: { Label("Nouveau fichier texte", systemImage: "doc.badge.plus") }
            } label: { Image(systemName: "plus") }
            Menu {
                Picker("Trier", selection: $byDate) {
                    Text("Nom").tag(false)
                    Text("Date").tag(true)
                }
            } label: { Image(systemName: "line.3.horizontal.decrease") }
        }
        .onAppear(perform: reload)
        .fileImporter(isPresented: $importing, allowedContentTypes: [.item], allowsMultipleSelection: true) { result in
            run {
                for src in try result.get() {
                    let access = src.startAccessingSecurityScopedResource()
                    defer { if access { src.stopAccessingSecurityScopedResource() } }
                    try fm.copyItem(at: src, to: free(src.lastPathComponent))
                }
            }
        }
        .alert("Nouveau dossier", isPresented: $newFolder) {
            TextField("Nom", text: $name)
            Button("Créer") { run { try fm.createDirectory(at: target(), withIntermediateDirectories: false) } }
            Button("Annuler", role: .cancel) {}
        }
        .alert("Nouveau fichier texte", isPresented: $newFile) {
            TextField("Nom", text: $name)
            Button("Créer") { run { try Data().write(to: target(), options: .withoutOverwriting) } }
            Button("Annuler", role: .cancel) {}
        }
        .alert("Renommer", isPresented: Binding(get: { renaming != nil }, set: { if !$0 { renaming = nil } })) {
            TextField("Nom", text: $name)
            Button("OK") {
                if let url = renaming { run { try fm.moveItem(at: url, to: target()) } }
            }
            Button("Annuler", role: .cancel) {}
        }
        .alert("Erreur", isPresented: Binding(get: { errorText != nil }, set: { if !$0 { errorText = nil } })) {
            Button("OK", role: .cancel) {}
        } message: { Text(errorText ?? "") }
        .sheet(item: $editing, onDismiss: reload) { TextEditorView(url: $0) }
        .sheet(item: $moving, onDismiss: reload) { MoveView(source: $0) }
    }

    @ViewBuilder
    private func row(_ url: URL) -> some View {
        let label = Label {
            VStack(alignment: .leading) {
                Text(url.lastPathComponent)
                Text(date(url), style: .date).font(.caption).foregroundStyle(.secondary)
            }
        } icon: {
            if isDir(url) {
                Image(systemName: "folder.fill").foregroundStyle(Color.yellow)
            } else if UTType(filenameExtension: url.pathExtension)?.conforms(to: .image) == true {
                Thumbnail(url: url)
            } else {
                Image(systemName: "doc.fill").foregroundStyle(Color.accentColor)
            }
        }
        if isDir(url) {
            NavigationLink { FilesView(folder: url) } label: { label }
        } else {
            Button { editing = url } label: { label }.buttonStyle(.plain)
        }
    }

    @ViewBuilder
    private func menu(_ url: URL) -> some View {
        if !isDir(url) {
            Button { editing = url } label: { Label(url.pathExtension == "plist" ? "Éditeur plist" : "Éditeur texte", systemImage: "list.bullet") }
        }
        Button { run { try fm.copyItem(at: url, to: free(url.lastPathComponent)) } } label: { Label("Copier", systemImage: "doc.on.doc") }
        Button { compress(url) } label: { Label("Compresser", systemImage: "doc.zipper") }
        Button { moving = url } label: { Label("Déplacer", systemImage: "folder") }
        Button { name = url.lastPathComponent; renaming = url } label: { Label("Renommer", systemImage: "pencil") }
        ShareLink(item: url) { Label("Partager", systemImage: "square.and.arrow.up") }
        Button(role: .destructive) { run { try fm.removeItem(at: url) } } label: { Label("Supprimer", systemImage: "trash") }
    }

    private func reload() {
        items = (try? fm.contentsOfDirectory(at: folder, includingPropertiesForKeys: [.contentModificationDateKey], options: .skipsHiddenFiles)) ?? []
    }

    private func run(_ action: () throws -> Void) {
        do { try action() } catch { errorText = error.localizedDescription }
        reload()
    }

    private func target() throws -> URL {
        let clean = name.trimmingCharacters(in: .whitespaces)
        guard !clean.isEmpty, !clean.contains("/"), clean != "..", clean != "." else {
            throw CocoaError(.fileWriteInvalidFileName)
        }
        return folder.appendingPathComponent(clean)
    }

    private func free(_ fileName: String) -> URL {
        var url = folder.appendingPathComponent(fileName)
        var i = 2
        while fm.fileExists(atPath: url.path) {
            url = folder.appendingPathComponent("\(i) \(fileName)")
            i += 1
        }
        return url
    }

    // iOS crée lui-même le zip quand on lit un dossier « forUploading »
    private func compress(_ url: URL) {
        run {
            let temp = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString)
            defer { try? fm.removeItem(at: temp) }
            var source = url
            if !isDir(url) {
                source = temp.appendingPathComponent(url.deletingPathExtension().lastPathComponent)
                try fm.createDirectory(at: source, withIntermediateDirectories: true)
                try fm.copyItem(at: url, to: source.appendingPathComponent(url.lastPathComponent))
            }
            var coordError: NSError?
            var copyError: Error?
            NSFileCoordinator().coordinate(readingItemAt: source, options: .forUploading, error: &coordError) { zip in
                do { try fm.copyItem(at: zip, to: free(url.lastPathComponent + ".zip")) }
                catch { copyError = error }
            }
            if let error = coordError ?? copyError { throw error }
        }
    }

    private func isDir(_ url: URL) -> Bool {
        var dir: ObjCBool = false
        return fm.fileExists(atPath: url.path, isDirectory: &dir) && dir.boolValue
    }

    private func date(_ url: URL) -> Date {
        (try? url.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
    }
}

extension URL: @retroactive Identifiable {
    public var id: String { absoluteString }
}

struct Thumbnail: View {
    let url: URL
    @State private var image: UIImage?

    var body: some View {
        Group {
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
                    .frame(width: 32, height: 32)
                    .clipShape(RoundedRectangle(cornerRadius: 7))
            } else {
                Image(systemName: "photo").foregroundStyle(Color.accentColor)
            }
        }
        .task(id: url) {
            let file = url
            image = await Task.detached(priority: .utility) { Self.load(file) }.value
        }
    }

    // Charge une petite version de l'image pour ne pas saturer la mémoire
    private nonisolated static func load(_ url: URL) -> UIImage? {
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: 128
        ]
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let cgImage = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
        else { return nil }
        return UIImage(cgImage: cgImage)
    }
}

struct TextEditorView: View {
    let url: URL
    @Environment(\.dismiss) private var dismiss
    @State private var text = ""
    @State private var readable = false
    @State private var binaryPlist = false
    @State private var errorText: String?

    var body: some View {
        NavigationStack {
            Group {
                if readable {
                    TextEditor(text: $text)
                        .font(.system(.footnote, design: .monospaced))
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.never)
                } else {
                    Text("Ce fichier ne peut pas être affiché comme texte.")
                }
            }
            .navigationTitle(url.lastPathComponent)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Fermer") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("Enregistrer", action: save).disabled(!readable) }
            }
            .alert("Erreur", isPresented: Binding(get: { errorText != nil }, set: { if !$0 { errorText = nil } })) {
                Button("OK", role: .cancel) {}
            } message: { Text(errorText ?? "") }
            .onAppear(perform: load)
        }
    }

    private func load() {
        guard var data = try? Data(contentsOf: url) else { return }
        if data.starts(with: Data("bplist".utf8)),
           let object = try? PropertyListSerialization.propertyList(from: data, format: nil),
           let xml = try? PropertyListSerialization.data(fromPropertyList: object, format: .xml, options: 0) {
            data = xml
            binaryPlist = true
        }
        if let string = String(data: data, encoding: .utf8) {
            text = string
            readable = true
        }
    }

    private func save() {
        do {
            var data = Data(text.utf8)
            if url.pathExtension == "plist" {
                let object = try PropertyListSerialization.propertyList(from: data, format: nil)
                if binaryPlist {
                    data = try PropertyListSerialization.data(fromPropertyList: object, format: .binary, options: 0)
                }
            }
            try data.write(to: url, options: .atomic)
            dismiss()
        } catch { errorText = error.localizedDescription }
    }
}

struct MoveView: View {
    let source: URL
    @Environment(\.dismiss) private var dismiss
    @State private var errorText: String?

    private var folders: [URL] {
        let all = FileManager.default.enumerator(at: .documentsDirectory, includingPropertiesForKeys: [.isDirectoryKey], options: .skipsHiddenFiles)?
            .compactMap { $0 as? URL } ?? []
        let origin = source.standardizedFileURL.path
        return [URL.documentsDirectory] + all.filter {
            (try? $0.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true
            && $0.standardizedFileURL.path != origin
            && !$0.standardizedFileURL.path.hasPrefix(origin + "/")
        }
    }

    var body: some View {
        NavigationStack {
            List(folders, id: \.self) { dest in
                Button(dest.lastPathComponent) {
                    do {
                        try FileManager.default.moveItem(at: source, to: dest.appendingPathComponent(source.lastPathComponent))
                        dismiss()
                    } catch { errorText = error.localizedDescription }
                }
            }
            .navigationTitle("Déplacer vers")
            .toolbar { Button("Annuler") { dismiss() } }
            .alert("Erreur", isPresented: Binding(get: { errorText != nil }, set: { if !$0 { errorText = nil } })) {
                Button("OK", role: .cancel) {}
            } message: { Text(errorText ?? "") }
        }
    }
}
