//
//  VaultImportService.swift
//  HDMV
//
//  Created by Ghislain Demael on 16.03.2026.
//

import Foundation
import HDMVCore
import SwiftUI

@MainActor
class VaultImportService: ObservableObject {
    
    static let shared = VaultImportService()
    static let appGroupIdentifier = "group.name.demael.HDMV"
    static let sharedImportsFolder = "SharedImports"
    
    @Published var incomingFileURL: URL?
    @Published var isShowingVaultLinker: Bool = false
    @Published var isShowingGPXImporter: Bool = false
    
    private init() {}
    
    /// Copies an external or Inbox file URL into the app's temporary directory under a
    /// normalized ASCII filename so accented or percent-encoded names never break parsers or paths.
    static func stageIncomingFile(from url: URL) throws -> URL {
        let didStartAccessing = url.startAccessingSecurityScopedResource()
        defer {
            if didStartAccessing {
                url.stopAccessingSecurityScopedResource()
            }
        }

        let fileData = try readFileData(from: url)

        let sanitizedName = FilenameSanitizer.sanitizedFilename(for: url)
        let tempDir = FileManager.default.temporaryDirectory
        let safeLocalURL = tempDir.appendingPathComponent(sanitizedName)

        if FileManager.default.fileExists(atPath: safeLocalURL.path(percentEncoded: false)) {
            try FileManager.default.removeItem(at: safeLocalURL)
        }

        try fileData.write(to: safeLocalURL, options: .atomic)
        return safeLocalURL
    }

    private static func readFileData(from url: URL) throws -> Data {
        var coordinatorError: NSError?
        var readResult: Result<Data, Error>?

        let coordinator = NSFileCoordinator()
        coordinator.coordinate(readingItemAt: url, options: .withoutChanges, error: &coordinatorError) { coordinatedURL in
            readResult = Result { try Data(contentsOf: coordinatedURL) }
        }

        if let readResult {
            return try readResult.get()
        }

        // Fall back to direct read if file coordination failed (e.g. local Inbox copy)
        if let directData = try? Data(contentsOf: url) {
            return directData
        }

        throw coordinatorError ?? NSError(
            domain: "VaultImportService",
            code: 1,
            userInfo: [NSLocalizedDescriptionKey: "Could not read incoming file."]
        )
    }

    /// Handles an incoming file URL from "Open in HDMV" or a `hdmv://import?file=...` handoff from HDMVShareExtension.
    func handleIncomingURL(_ url: URL) {
        self.isShowingVaultLinker = false
        self.isShowingGPXImporter = false

        var sourceURL = url
        var shouldRemoveSourceAfterStaging = false

        if url.scheme?.lowercased() == "hdmv" {
            guard url.host?.lowercased() == "import",
                  let components = URLComponents(url: url, resolvingAgainstBaseURL: false),
                  let rawName = components.queryItems?.first(where: { $0.name == "file" })?.value,
                  !rawName.isEmpty,
                  let containerURL = FileManager.default.containerURL(
                    forSecurityApplicationGroupIdentifier: Self.appGroupIdentifier
                  )
            else {
                print("VaultImportService: Invalid hdmv:// import URL or App Group unavailable -> \(url.absoluteString)")
                return
            }

            let safeComponent = (rawName as NSString).lastPathComponent
            sourceURL = containerURL
                .appendingPathComponent(Self.sharedImportsFolder, isDirectory: true)
                .appendingPathComponent(safeComponent)
            shouldRemoveSourceAfterStaging = true
        }

        do {
            let safeLocalURL = try Self.stageIncomingFile(from: sourceURL)
            if shouldRemoveSourceAfterStaging {
                try? FileManager.default.removeItem(at: sourceURL)
            }
            self.incomingFileURL = safeLocalURL
            
            let fileExtension = safeLocalURL.pathExtension.lowercased()
            
            if fileExtension == "fit" {
                if FITParserService.shared.parse(url: safeLocalURL) != nil {
                    self.isShowingGPXImporter = true
                    print("VaultImportService: Successfully routed GPS .fit file to Track Importer.")
                } else {
                    self.isShowingVaultLinker = true
                    print("VaultImportService: Routed non-GPS .fit file to Vault Linker.")
                }
            } else if fileExtension == "gpx" {
                self.isShowingGPXImporter = true
                print("VaultImportService: Successfully routed .gpx file to GPX Importer.")
            } else {
                self.isShowingVaultLinker = true
                print("VaultImportService: Routed .\(fileExtension) file to Vault Linker.")
            }
            
        } catch {
            print("VaultImportService: Failed to stage incoming file: \(error.localizedDescription)")
        }
    }
    
    /// Call this when you're done uploading to clean up local storage
    func cleanupFile(ifNoSheetPresented: Bool = false) {
        if ifNoSheetPresented && (isShowingVaultLinker || isShowingGPXImporter) {
            return
        }
        if let url = incomingFileURL {
            try? FileManager.default.removeItem(at: url)
        }
        
        self.isShowingVaultLinker = false
        self.isShowingGPXImporter = false
        
        self.incomingFileURL = nil
    }
}
