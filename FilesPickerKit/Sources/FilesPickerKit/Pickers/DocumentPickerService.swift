//
//  File.swift
//
//
//  Created by Stanislav Jelezoglo on 21.02.2024.
//

import AVFoundation
import CommonKit
import MobileCoreServices
import UIKit

@MainActor
public final class DocumentPickerService: NSObject, FilePickerServiceProtocol {
    private var helper: FilesPickerProtocol

    public var onPreparedDataCallback: ((Result<[FileResult], Error>) -> Void)?
    public var onPreparingDataCallback: (() -> Void)?

    public init(helper: FilesPickerProtocol) {
        self.helper = helper
        super.init()
    }
}

extension DocumentPickerService: UIDocumentPickerDelegate {
    public func documentPicker(
        _ controller: UIDocumentPickerViewController,
        didPickDocumentsAt urls: [URL]
    ) {
        onPreparingDataCallback?()
        Task { await process(urls: urls) }
    }
}

extension DocumentPickerService {
    fileprivate func process(urls: [URL]) async {
        var files: [FileResult] = []

        for url in urls {
            guard let file = try? await helper.getFileResult(for: url) else { continue }
            files.append(file)
        }

        do {
            try helper.validateFiles(files)
            onPreparedDataCallback?(.success(files))
        } catch {
            onPreparedDataCallback?(.failure(error))
        }
    }
}
