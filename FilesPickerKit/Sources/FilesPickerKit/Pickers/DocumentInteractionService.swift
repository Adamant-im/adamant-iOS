//
//  DocumentInteractionService.swift
//
//
//  Created by Stanislav Jelezoglo on 14.03.2024.
//

import CommonKit
import QuickLook
import SwiftUI
import UIKit
import WebKit

public final class DocumentInteractionService: NSObject {
    private var items: ItemsList = .default
    private var itemsToBeRemoved: ItemsList = .default

    public func openFile(files: [FileResult]) {
        items = .init(urls: files.map(makePreviewFile))
    }
}

extension DocumentInteractionService: QLPreviewControllerDelegate, QLPreviewControllerDataSource {
    public func numberOfPreviewItems(in controller: QLPreviewController) -> Int {
        items.urls.count
    }

    public func previewController(
        _ controller: QLPreviewController,
        previewItemAt index: Int
    ) -> QLPreviewItem {
        QLPreviewItemEq(url: items.urls[safe: index])
    }

    public func previewController(
        _: QLPreviewController,
        transitionViewFor _: QLPreviewItem
    ) -> UIView? { .init() }

    public func previewControllerWillDismiss(_: QLPreviewController) {
        itemsToBeRemoved = items
    }

    public func previewControllerDidDismiss(_: QLPreviewController) {
        // if new items presented before dismissing the previous ones: do not delete everything
        // because some items could be presenting again
        let urlToDelete =
            itemsToBeRemoved.id == items.id
            ? items.urls
            : Set(itemsToBeRemoved.urls).subtracting(.init(items.urls)).map { $0 }

        urlToDelete.forEach { try? FileManager.default.removeItem(at: $0.deletingLastPathComponent()) }
    }
}

extension DocumentInteractionService {
    /// Every file has its own temporary folder, so files with the same name don't replace each other or anything else.
    /// Without the file the system shows that it can't be opened.
    fileprivate func makePreviewFile(_ file: FileResult) -> URL {
        let name = [file.name ?? "Unknown", file.extenstion]
            .compactMap { $0?.safeFileName }
            .joined(separator: ".")

        let folder = FileManager.default.temporaryDirectory
            .appendingPathComponent("previews", isDirectory: true)
            .appendingPathComponent(UUID().uuidString, isDirectory: true)

        let url = folder.appendingPathComponent(name)

        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)

            if let data = file.data {
                try data.write(to: url, options: [.atomic, .completeFileProtection])
            } else {
                try FileManager.default.copyItem(at: file.url, to: url)
            }
        } catch {
            try? FileManager.default.removeItem(at: folder)
        }

        return url
    }

    fileprivate struct ItemsList {
        let id: UUID = .init()
        let urls: [URL]

        static let `default` = Self(urls: .init())
    }

    fileprivate final class QLPreviewItemEq: NSObject, QLPreviewItem {
        let previewItemURL: URL?

        init(url: URL?) {
            previewItemURL = url
        }
    }
}
