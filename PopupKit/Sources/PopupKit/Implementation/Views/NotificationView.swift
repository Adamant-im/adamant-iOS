//
//  NotificationView.swift
//
//
//  Created by Andrey Golubenko on 06.12.2022.
//

import CommonKit
import SwiftUI

struct NotificationView: View {
    @State private var fullTextHeight: CGFloat = .zero
    @State private var limitedTextHeight: CGFloat = .zero

    let model: NotificationModel
    let maxTextHeight: CGFloat
    let isExpanded: Bool
    @Binding var isTruncated: Bool

    var body: some View {
        VStack(alignment: .center, spacing: 5) {
            HStack(alignment: .top, spacing: 10) {
                if let icon = model.icon {
                    makeIcon(image: icon)
                }
                textStack
                Spacer(minLength: .zero)
            }

            if isTruncated {
                Image(systemName: isExpanded ? "chevron.compact.up" : "chevron.compact.down")
                    .font(.title)
                    .foregroundColor(.gray)
                    .accessibilityHidden(true)
            }
        }
        .onChange(of: fullTextHeight) { _ in updateTruncation() }
        .onChange(of: limitedTextHeight) { _ in updateTruncation() }
    }
}

extension NotificationView {
    private var textStack: some View {
        VStack(alignment: .leading, spacing: 3) {
            if let title = model.title {
                Text(title)
                    .font(.system(size: 15, weight: .bold))
            }
            if let description = model.description {
                if isExpanded {
                    ScrollView {
                        makeText(description)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .frame(height: min(fullTextHeight, maxTextHeight))
                } else {
                    makeText(description)
                        .lineLimit(collapsedLineLimit)
                        .onGeometryChange(for: CGFloat.self, of: \.size.height) { limitedTextHeight = $0 }
                        .background(alignment: .top) { makeHiddenFullText(description) }
                }
            }
        }
    }

    private func makeIcon(image: UIImage) -> some View {
        Image(uiImage: image)
            .resizable()
            .renderingMode(.original)
            .foregroundColor(.secondary)
            .scaledToFit()
            .frame(squareSize: 30)
            .padding(.top, 2)
    }

    private func makeText(_ text: String) -> some View {
        Text(text).font(.system(size: 13))
    }

    /// Shows how much space the text needs without the line limit
    private func makeHiddenFullText(_ text: String) -> some View {
        makeText(text)
            .fixedSize(horizontal: false, vertical: true)
            .onGeometryChange(for: CGFloat.self, of: \.size.height) { fullTextHeight = $0 }
            .hidden()
    }

    private func updateTruncation() {
        guard !isExpanded else { return }
        isTruncated = fullTextHeight > limitedTextHeight + 1
    }
}

private let collapsedLineLimit = 3
