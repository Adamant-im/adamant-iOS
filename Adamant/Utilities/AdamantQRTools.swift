//
//  AdamantQRTools.swift
//  Adamant
//
//  Created by Anokhov Pavel on 20.02.2018.
//  Copyright © 2018 Adamant. All rights reserved.
//

import CommonKit
import CoreImage.CIFilterBuiltins
import UIKit

enum QRToolGenerateResult {
    case success(UIImage)
    case failure(error: Error)
}

enum AdamantQRTools {
    private static let size: CGFloat = 600

    static func generateQrFrom(string: String, withLogo: Bool = false) -> QRToolGenerateResult {
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(string.utf8)
        // The highest level: the logo covers a part of the code
        filter.correctionLevel = "H"

        guard
            let output = filter.outputImage,
            let code = CIContext().createCGImage(output, from: output.extent)
        else {
            // The content can be a passphrase, it must not get into the error
            return .failure(error: AdamantError(message: "Failed to generate QR"))
        }

        let rect = CGRect(origin: .zero, size: .init(squareSize: size))
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true

        let image = UIGraphicsImageRenderer(size: rect.size, format: format).image { context in
            context.cgContext.interpolationQuality = .none
            UIImage(cgImage: code).draw(in: rect)

            guard withLogo else { return }
            let hasAdm = string.contains("\(AdmWalletService.qqPrefix):") || string.contains("msg.adamant.im")
            let logoSize: CGFloat = hasAdm ? 156 : 138
            context.cgContext.interpolationQuality = .high
            UIImage.asset(named: "logo")?.draw(
                in: rect.insetBy(dx: (size - logoSize) / 2, dy: (size - logoSize) / 2)
            )
        }

        return .success(image)
    }

    /// - Returns: contents of all QR codes in the image
    static func recognize(_ image: CGImage) -> [String] {
        let detector = CIDetector(
            ofType: CIDetectorTypeQRCode,
            context: nil,
            options: [CIDetectorAccuracy: CIDetectorAccuracyHigh]
        )

        return detector?
            .features(in: CIImage(cgImage: image))
            .compactMap { ($0 as? CIQRCodeFeature)?.messageString } ?? []
    }
}
