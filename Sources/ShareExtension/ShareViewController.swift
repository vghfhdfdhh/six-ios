import UIKit
import UniformTypeIdentifiers

private struct PendingImport: Codable {
    var kind: String
    var urlString: String?
    var fileName: String?
}

final class ShareViewController: UIViewController {
    private var pending: [PendingImport] = []
    private let group = DispatchGroup()

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black
        let label = UILabel()
        label.text = "Saving to Six…"
        label.textColor = .white
        label.font = .systemFont(ofSize: 17, weight: .semibold)
        label.textAlignment = .center
        label.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(label)
        NSLayoutConstraint.activate([
            label.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            label.centerYAnchor.constraint(equalTo: view.centerYAnchor),
        ])
        handleItems()
    }

    private func handleItems() {
        guard let items = extensionContext?.inputItems as? [NSExtensionItem] else {
            finish(message: "Nothing to save here.")
            return
        }
        let inboxURL = inboxDirectory()
        for item in items {
            for provider in item.attachments ?? [] {
                if provider.registeredTypeIdentifiers.contains(UTType.url.identifier) {
                    group.enter()
                    provider.loadItem(forTypeIdentifier: UTType.url.identifier, options: nil) { [weak self] value, _ in
                        defer { self?.group.leave() }
                        if let url = value as? URL {
                            self?.pending.append(PendingImport(kind: "url", urlString: url.absoluteString))
                        }
                    }
                } else if provider.registeredTypeIdentifiers.contains(UTType.plainText.identifier) {
                    group.enter()
                    provider.loadItem(forTypeIdentifier: UTType.plainText.identifier, options: nil) { [weak self] value, _ in
                        defer { self?.group.leave() }
                        if let text = value as? String, text.contains("http") {
                            self?.pending.append(PendingImport(kind: "url", urlString: text))
                        }
                    }
                } else if provider.registeredTypeIdentifiers.contains(UTType.movie.identifier) ||
                            provider.registeredTypeIdentifiers.contains(UTType.audio.identifier) ||
                            provider.registeredTypeIdentifiers.contains(UTType.item.identifier) {
                    group.enter()
                    let typeID = provider.registeredTypeIdentifiers.contains(UTType.movie.identifier)
                        ? UTType.movie.identifier
                        : (provider.registeredTypeIdentifiers.contains(UTType.audio.identifier) ? UTType.audio.identifier : UTType.item.identifier)
                    provider.loadItem(forTypeIdentifier: typeID, options: nil) { [weak self] value, _ in
                        defer { self?.group.leave() }
                        guard let self, let fileURL = value as? URL else { return }
                        let ext = fileURL.pathExtension.isEmpty ? "mp4" : fileURL.pathExtension
                        let fileName = "\(UUID().uuidString.prefix(8)).\(ext)"
                        let dest = inboxURL.appendingPathComponent(fileName)
                        if (try? FileManager.default.copyItem(at: fileURL, to: dest)) != nil {
                            self.pending.append(PendingImport(kind: "file", fileName: fileName))
                        }
                    }
                }
            }
        }
        group.notify(queue: .main) { [weak self] in
            guard let self else { return }
            if self.pending.isEmpty {
                self.finish(message: "Nothing to save here.")
            } else {
                self.writePending()
                self.finish(message: "Saved to Six.")
            }
        }
    }

    private func inboxDirectory() -> URL {
        let container = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: "group.com.presssix.sixios")
            ?? FileManager.default.temporaryDirectory
        let inbox = container.appendingPathComponent("inbox", isDirectory: true)
        try? FileManager.default.createDirectory(at: inbox, withIntermediateDirectories: true)
        return inbox
    }

    private func writePending() {
        let inbox = inboxDirectory()
        let manifestURL = inbox.appendingPathComponent("pending.json")
        var existing: [PendingImport] = []
        if let data = try? Data(contentsOf: manifestURL),
           let decoded = try? JSONDecoder().decode([PendingImport].self, from: data) {
            existing = decoded
        }
        existing.append(contentsOf: pending)
        if let data = try? JSONEncoder().encode(existing) {
            try? data.write(to: manifestURL, options: .atomic)
        }
    }

    private func finish(message: String) {
        let alert = UIAlertController(title: "Six", message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "OK", style: .default) { [weak self] _ in
            self?.extensionContext?.completeRequest(returningItems: nil, completionHandler: nil)
        })
        present(alert, animated: true, completion: nil)
    }
}
