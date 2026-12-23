import SwiftUI
import UniformTypeIdentifiers

/// Gestionnaire de fichiers, limité à Documents/Fichiers
/// pour ne pas toucher aux données de l'app.
struct FilesView: View {
    var body: some View {
        NavigationStack {
            FolderView(url: URL.documentsDirectory.appendingPathComponent("Fichiers", isDirectory: true))
        }
    }
}

private enum Prompt { case folder, textFile, rename(URL) }

struct FolderView: View {
    let url: URL

    @State private var items: [URL] = []
    @State private var importing = false
    @State private var prompt: Prompt?
    @State private var showPrompt = false
    @State private var name = ""
    @State private var errorText: String?

    private let fm = FileManager.default

    var body: some View {
        List(items, id: \.self) { item in
            row(item)
                .contextMenu {
                    Button("Renommer", systemImage: "pencil") { ask(.rename(item), item.lastPathComponent) }
                    if !item.hasDirectoryPath {
                        ShareLink(item: item) { Label("Partager", systemImage: "square.and.arrow.up") }
                    }
                    Button("Supprimer", systemImage: "trash", role: .destructive) {
                        run { try fm.removeItem(at: item) }
                    }
                }
        }
        .navigationTitle(url.lastPathComponent)
        .toolbar {
            Menu {
                Button("Importer des fichiers", systemImage: "square.and.arrow.down") { importing = true }
                Button("Nouveau dossier", systemImage: "folder.badge.plus") { ask(.folder, "") }
                Button("Nouveau fichier texte", systemImage: "doc.badge.plus") { ask(.textFile, "Sans titre.txt") }
            } label: {
                Image(systemName: "plus")
            }
        }
        .fileImporter(isPresented: $importing, allowedContentTypes: [.item], allowsMultipleSelection: true) { result in
            run {
                for source in try result.get() {
                    let access = source.startAccessingSecurityScopedResource()
                    defer { if access { source.stopAccessingSecurityScopedResource() } }
                    try fm.copyItem(at: source, to: url.appendingPathComponent(source.lastPathComponent))
                }
            }
        }
        .alert("Nom", isPresented: $showPrompt) {
            TextField("Nom", text: $name)
            Button("Annuler", role: .cancel) {}
            Button("OK") { confirm() }
        }
        .alert("Erreur", isPresented: Binding(get: { errorText != nil }, set: { if !$0 { errorText = nil } })) {
            Button("OK") {}
        } message: {
            Text(errorText ?? "")
        }
        .onAppear {
            run { try fm.createDirectory(at: url, withIntermediateDirectories: true) }
        }
    }

    @ViewBuilder
    private func row(_ item: URL) -> some View {
        if item.hasDirectoryPath {
            NavigationLink {
                FolderView(url: item)
            } label: {
                Label(item.lastPathComponent, systemImage: "folder.fill")
            }
        } else {
            Label(item.lastPathComponent, systemImage: "doc")
        }
    }

    private func ask(_ kind: Prompt, _ initial: String) {
        prompt = kind
        name = initial
        showPrompt = true
    }

    private func confirm() {
        let clean = name.trimmingCharacters(in: .whitespaces)
        guard let prompt, !clean.isEmpty, !clean.contains("/"), clean != "..", clean != "." else { return }
        let target = url.appendingPathComponent(clean)
        run {
            switch prompt {
            case .folder:
                try fm.createDirectory(at: target, withIntermediateDirectories: false)
            case .textFile:
                try Data().write(to: target, options: .withoutOverwriting)
            case .rename(let old):
                try fm.moveItem(at: old, to: target)
            }
        }
    }

    /// Exécute une opération, affiche l'erreur éventuelle, puis recharge la liste.
    private func run(_ action: () throws -> Void) {
        do { try action() } catch { errorText = error.localizedDescription }
        items = ((try? fm.contentsOfDirectory(at: url, includingPropertiesForKeys: nil)) ?? [])
            .sorted { $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent) == .orderedAscending }
    }
}
