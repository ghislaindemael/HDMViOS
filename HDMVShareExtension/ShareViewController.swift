//
//  ShareViewController.swift
//  HDMVShareExtension
//

import UIKit
import UniformTypeIdentifiers

@objc(ShareViewController)
final class ShareViewController: UIViewController {

    private static let appGroupIdentifier = "group.name.demael.HDMV"
    private static let sharedImportsFolder = "SharedImports"

    private var hasStartedProcessing = false

    private let spinner: UIActivityIndicatorView = {
        let indicator = UIActivityIndicatorView(style: .large)
        indicator.translatesAutoresizingMaskIntoConstraints = false
        indicator.startAnimating()
        return indicator
    }()

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemBackground.withAlphaComponent(0.85)
        view.addSubview(spinner)
        NSLayoutConstraint.activate([
            spinner.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            spinner.centerYAnchor.constraint(equalTo: view.centerYAnchor)
        ])
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        guard !hasStartedProcessing else { return }
        hasStartedProcessing = true

        Task { [weak self] in
            await self?.processSharedItems()
        }
    }

    // MARK: - Processing

    @MainActor
    private func processSharedItems() async {
        guard let extensionItems = extensionContext?.inputItems as? [NSExtensionItem] else {
            finishWithError("No shared item received.")
            return
        }

        let providers = extensionItems.compactMap(\.attachments).flatMap { $0 }
        guard !providers.isEmpty else {
            finishWithError("No file attachment found.")
            return
        }

        let importsDir: URL
        do {
            importsDir = try sharedImportsDirectory()
            cleanupStaleImports(in: importsDir)
        } catch {
            finishWithError("Could not access HDMV shared container: \(error.localizedDescription)")
            return
        }

        for provider in providers {
            do {
                if let stagedFilename = try await stagePayload(from: provider, into: importsDir) {
                    openHostApp(withFilename: stagedFilename)
                    return
                }
            } catch {
                finishWithError("Could not stage file for HDMV: \(error.localizedDescription)")
                return
            }
        }

        finishWithError("Could not read the shared file.")
    }

    private func stagePayload(from provider: NSItemProvider, into importsDir: URL) async throws -> String? {
        let prioritizedTypes = orderedTypeIdentifiers(for: provider)

        for typeId in prioritizedTypes {
            // Strategy 1: loadFileRepresentation (copies directly on disk before iOS deletes temp file, avoiding RAM spikes)
            if let staged = await stageViaFileRepresentation(provider: provider, typeIdentifier: typeId, into: importsDir) {
                return try staged.get()
            }
            // Strategy 2: loadDataRepresentation (direct raw bytes, bypasses broken file URLs)
            if let data = await loadViaDataRepresentation(provider: provider, typeIdentifier: typeId), !data.isEmpty {
                return try Self.writeDataToAppGroup(
                    data: data,
                    suggestedName: provider.suggestedName,
                    typeIdentifier: typeId,
                    into: importsDir
                )
            }
            // Strategy 3: loadItem (handles URL or Data)
            if let staged = await stageViaItem(provider: provider, typeIdentifier: typeId, into: importsDir) {
                return try staged.get()
            }
        }

        return nil
    }

    private func orderedTypeIdentifiers(for provider: NSItemProvider) -> [String] {
        let preferred = [
            "com.topografix.gpx",
            "com.garmin.fit",
            UTType.pdf.identifier,
            UTType.fileURL.identifier,
            UTType.image.identifier,
            UTType.xml.identifier,
            UTType.data.identifier,
            UTType.item.identifier
        ]

        var result: [String] = []
        for candidate in preferred where provider.hasItemConformingToTypeIdentifier(candidate) {
            if !result.contains(candidate) {
                result.append(candidate)
            }
        }
        for registered in provider.registeredTypeIdentifiers where !result.contains(registered) {
            result.append(registered)
        }
        return result
    }

    private func stageViaFileRepresentation(
        provider: NSItemProvider,
        typeIdentifier: String,
        into importsDir: URL
    ) async -> Result<String, Error>? {
        let suggestedName = provider.suggestedName
        return await withCheckedContinuation { continuation in
            provider.loadFileRepresentation(forTypeIdentifier: typeIdentifier) { url, _ in
                guard let url else {
                    continuation.resume(returning: nil)
                    return
                }
                let result = Self.copyFileToAppGroup(
                    from: url,
                    suggestedName: suggestedName,
                    typeIdentifier: typeIdentifier,
                    into: importsDir
                )
                continuation.resume(returning: result)
            }
        }
    }

    private func loadViaDataRepresentation(provider: NSItemProvider, typeIdentifier: String) async -> Data? {
        await withCheckedContinuation { continuation in
            provider.loadDataRepresentation(forTypeIdentifier: typeIdentifier) { data, _ in
                continuation.resume(returning: data)
            }
        }
    }

    private func stageViaItem(
        provider: NSItemProvider,
        typeIdentifier: String,
        into importsDir: URL
    ) async -> Result<String, Error>? {
        let suggestedName = provider.suggestedName
        return await withCheckedContinuation { continuation in
            provider.loadItem(forTypeIdentifier: typeIdentifier, options: nil) { item, _ in
                if let url = item as? URL {
                    let result = Self.copyFileToAppGroup(
                        from: url,
                        suggestedName: suggestedName,
                        typeIdentifier: typeIdentifier,
                        into: importsDir
                    )
                    continuation.resume(returning: result)
                    return
                } else if let data = item as? Data, !data.isEmpty {
                    let result = Result {
                        try Self.writeDataToAppGroup(
                            data: data,
                            suggestedName: suggestedName,
                            typeIdentifier: typeIdentifier,
                            into: importsDir
                        )
                    }
                    continuation.resume(returning: result)
                    return
                }
                continuation.resume(returning: nil)
            }
        }
    }

    // MARK: - App Group Staging & Filename Sanitization

    private func sharedImportsDirectory() throws -> URL {
        guard let containerURL = FileManager.default.containerURL(
            forSecurityApplicationGroupIdentifier: Self.appGroupIdentifier
        ) else {
            throw NSError(
                domain: "HDMVShareExtension",
                code: 1,
                userInfo: [NSLocalizedDescriptionKey: "App Group container '\(Self.appGroupIdentifier)' is not available."]
            )
        }

        let importsDir = containerURL.appendingPathComponent(Self.sharedImportsFolder, isDirectory: true)
        try FileManager.default.createDirectory(at: importsDir, withIntermediateDirectories: true)
        return importsDir
    }

    private func cleanupStaleImports(in importsDir: URL, maxAge: TimeInterval = 24 * 60 * 60) {
        let fm = FileManager.default
        guard let files = try? fm.contentsOfDirectory(
            at: importsDir,
            includingPropertiesForKeys: [.contentModificationDateKey],
            options: [.skipsHiddenFiles]
        ) else { return }

        let cutoff = Date().addingTimeInterval(-maxAge)
        for file in files {
            if let values = try? file.resourceValues(forKeys: [.contentModificationDateKey]),
               let modified = values.contentModificationDate,
               modified < cutoff {
                try? fm.removeItem(at: file)
            }
        }
    }

    private nonisolated static func copyFileToAppGroup(
        from sourceURL: URL,
        suggestedName: String?,
        typeIdentifier: String,
        into importsDir: URL
    ) -> Result<String, Error>? {
        let didStart = sourceURL.startAccessingSecurityScopedResource()
        defer {
            if didStart { sourceURL.stopAccessingSecurityScopedResource() }
        }

        let fm = FileManager.default
        let sourcePath = sourceURL.path(percentEncoded: false)
        guard fm.fileExists(atPath: sourcePath),
              let attrs = try? fm.attributesOfItem(atPath: sourcePath),
              let size = attrs[.size] as? NSNumber,
              size.int64Value > 0
        else {
            return nil
        }

        let filenameCandidate = sourceURL.lastPathComponent.isEmpty ? suggestedName : sourceURL.lastPathComponent
        let headerBytes = readHeaderBytes(from: sourceURL, maxBytes: 512)
        let finalFilename = resolveFilename(
            suggestedName: filenameCandidate,
            typeIdentifier: typeIdentifier,
            headerBytes: headerBytes
        )

        let destinationURL = importsDir.appendingPathComponent(finalFilename)
        let tempCopyURL = importsDir.appendingPathComponent(".\(UUID().uuidString).tmp")

        do {
            try fm.copyItem(at: sourceURL, to: tempCopyURL)
            if fm.fileExists(atPath: destinationURL.path(percentEncoded: false)) {
                try fm.removeItem(at: destinationURL)
            }
            try fm.moveItem(at: tempCopyURL, to: destinationURL)
            return .success(finalFilename)
        } catch {
            try? fm.removeItem(at: tempCopyURL)
            return .failure(error)
        }
    }

    private nonisolated static func writeDataToAppGroup(
        data: Data,
        suggestedName: String?,
        typeIdentifier: String,
        into importsDir: URL
    ) throws -> String {
        let finalFilename = resolveFilename(
            suggestedName: suggestedName,
            typeIdentifier: typeIdentifier,
            headerBytes: data.prefix(512)
        )

        let destinationURL = importsDir.appendingPathComponent(finalFilename)
        if FileManager.default.fileExists(atPath: destinationURL.path(percentEncoded: false)) {
            try FileManager.default.removeItem(at: destinationURL)
        }

        try data.write(to: destinationURL, options: .atomic)
        return finalFilename
    }

    private nonisolated static func readHeaderBytes(from url: URL, maxBytes: Int) -> Data {
        guard let handle = try? FileHandle(forReadingFrom: url) else { return Data() }
        defer { try? handle.close() }
        return (try? handle.read(upToCount: maxBytes)) ?? Data()
    }

    private nonisolated static func resolveFilename(
        suggestedName: String?,
        typeIdentifier: String,
        headerBytes: Data
    ) -> String {
        let rawName = suggestedName?.isEmpty == false ? suggestedName! : "imported_file"
        var sanitized = sanitizeFilename(rawName)

        let currentExt = (sanitized as NSString).pathExtension.lowercased()
        if currentExt.isEmpty {
            if let inferredExt = inferExtension(typeIdentifier: typeIdentifier, headerBytes: headerBytes) {
                sanitized += ".\(inferredExt)"
            }
        }
        return sanitized
    }

    private nonisolated static func inferExtension(typeIdentifier: String, headerBytes: Data) -> String? {
        if typeIdentifier == "com.garmin.fit" { return "fit" }
        if typeIdentifier == "com.topografix.gpx" { return "gpx" }
        if typeIdentifier == UTType.pdf.identifier { return "pdf" }

        // Magic bytes fallback
        if headerBytes.count >= 12 {
            let sig = [UInt8](headerBytes[8..<12])
            if sig == [0x2E, 0x46, 0x49, 0x54] { // ".FIT"
                return "fit"
            }
            let ftyp = String(decoding: headerBytes[4..<12], as: UTF8.self)
            if ftyp == "ftypheic" || ftyp == "ftypheix" || ftyp == "ftypmif1" {
                return "heic"
            }
        }
        if headerBytes.count >= 8 {
            let pngSig = [UInt8](headerBytes[0..<8])
            if pngSig == [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A] {
                return "png"
            }
        }
        if headerBytes.count >= 4 {
            let prefix = [UInt8](headerBytes[0..<4])
            if prefix == [0x25, 0x50, 0x44, 0x46] { // "%PDF"
                return "pdf"
            }
        }
        if headerBytes.count >= 3 {
            let jpgSig = [UInt8](headerBytes[0..<3])
            if jpgSig == [0xFF, 0xD8, 0xFF] {
                return "jpg"
            }
        }
        let head = String(decoding: headerBytes, as: UTF8.self).lowercased()
        if head.contains("<gpx") {
            return "gpx"
        }

        let genericTypes: Set<String> = [
            UTType.data.identifier,
            UTType.item.identifier,
            UTType.content.identifier,
            UTType.fileURL.identifier
        ]
        if !genericTypes.contains(typeIdentifier),
           let ext = UTType(typeIdentifier)?.preferredFilenameExtension {
            return ext.lowercased()
        }
        return nil
    }

    private nonisolated static func sanitizeFilename(_ rawFilename: String) -> String {
        var decoded = rawFilename
        for _ in 0..<2 {
            guard let next = decoded.removingPercentEncoding, next != decoded else { break }
            decoded = next
        }

        let nsName = decoded as NSString
        let rawExtension = nsName.pathExtension
        let rawStem = rawExtension.isEmpty ? decoded : nsName.deletingPathExtension

        let cleanStem = normalizeASCII(rawStem, allowDots: true)
        let finalStem = cleanStem.isEmpty ? "imported_file" : cleanStem

        let cleanExt = normalizeASCII(rawExtension, allowDots: false)
            .lowercased()
            .filter { $0.isASCII && ($0.isLetter || $0.isNumber) }

        return cleanExt.isEmpty ? finalStem : "\(finalStem).\(cleanExt)"
    }

    private nonisolated static func normalizeASCII(_ value: String, allowDots: Bool) -> String {
        let precomposed = value.precomposedStringWithCanonicalMapping
        let ascii = precomposed.applyingTransform(
            StringTransform(rawValue: "Any-Latin; Latin-ASCII"),
            reverse: false
        ) ?? precomposed
        let folded = ascii.folding(
            options: [.diacriticInsensitive, .widthInsensitive],
            locale: Locale(identifier: "en_US_POSIX")
        )

        var scalars: [UnicodeScalar] = []
        var prevUnderscore = false
        for scalar in folded.unicodeScalars {
            let isAllowed = (scalar.value >= 0x30 && scalar.value <= 0x39)
                || (scalar.value >= 0x41 && scalar.value <= 0x5A)
                || (scalar.value >= 0x61 && scalar.value <= 0x7A)
                || scalar == "-"
                || scalar == "_"
                || (allowDots && scalar == ".")
            if isAllowed {
                if scalar == "_" {
                    if !prevUnderscore {
                        scalars.append("_")
                        prevUnderscore = true
                    }
                } else {
                    scalars.append(scalar)
                    prevUnderscore = false
                }
            } else if !prevUnderscore {
                scalars.append("_")
                prevUnderscore = true
            }
        }

        var result = String(String.UnicodeScalarView(scalars))
        while result.hasPrefix("_") || result.hasPrefix(".") { result.removeFirst() }
        while result.hasSuffix("_") || result.hasSuffix(".") { result.removeLast() }
        return result
    }

    // MARK: - Open Host App

    @MainActor
    private func openHostApp(withFilename filename: String) {
        var components = URLComponents()
        components.scheme = "hdmv"
        components.host = "import"
        components.queryItems = [URLQueryItem(name: "file", value: filename)]

        guard let targetURL = components.url else {
            finishWithError("Failed to construct HDMV import URL.")
            return
        }

        let handleOpenResult: @Sendable (Bool) -> Void = { [weak self] success in
            Task { @MainActor [weak self] in
                if success {
                    self?.extensionContext?.completeRequest(returningItems: nil)
                } else {
                    self?.finishWithError("Could not open HDMV to complete the import.")
                }
            }
        }

        var responder: UIResponder? = self
        while let current = responder {
            if let application = current as? UIApplication {
                application.open(targetURL, options: [:], completionHandler: handleOpenResult)
                return
            }
            responder = current.next
        }

        // Fallback via extensionContext.open if UIApplication wasn't found in responder chain
        extensionContext?.open(targetURL, completionHandler: handleOpenResult)
    }

    @MainActor
    private func finishWithError(_ message: String) {
        spinner.stopAnimating()
        let alert = UIAlertController(title: "HDMV Import Failed", message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "OK", style: .default) { [weak self] _ in
            let error = NSError(domain: "HDMVShareExtension", code: 2, userInfo: [NSLocalizedDescriptionKey: message])
            self?.extensionContext?.cancelRequest(withError: error)
        })
        present(alert, animated: true)
    }
}
