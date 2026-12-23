//
//  NotificationPresenterView.swift
//  PopupKit
//
//  Created by Yana Silosieva on 02.12.2024.
//

import CommonKit
import SwiftUI

/// - Tap opens the notification
/// - Swipe down shows the whole text if it's truncated
/// - Swipe up or to the side hides the notification
struct NotificationPresenterView: View {
    @Environment(\.layoutDirection) private var layoutDirection

    @State private var isExpanded = false
    @State private var isTruncated = false
    @State private var dismissEdge: Edge = .top
    @State private var dragAxis: Axis?
    @State private var offset: CGSize = .zero

    let model: NotificationModel
    let safeAreaInsets: EdgeInsets
    let maxTextHeight: CGFloat
    let dismissAction: () -> Void

    var body: some View {
        NotificationView(
            model: model,
            maxTextHeight: maxTextHeight,
            isExpanded: isExpanded,
            isTruncated: $isTruncated
        )
        .padding(.horizontal, 10)
        .padding(.vertical, 15)
        .background(InteractiveBackgroundView(color: .adamant.swipeBlockColor))
        .clipShape(shape)
        .overlay(shape.stroke(Color(uiColor: .adamant.chatInputBarBorderColor), lineWidth: 1))
        .contentShape(shape)
        .onTapGesture(perform: onTap)
        .gesture(dragGesture)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(model.tapHandler == nil ? [] : .isButton)
        .padding(.horizontal, 15)
        .padding(.top, safeAreaInsets.top)
        .offset(offset)
        .animation(.interactiveSpring(), value: offset)
        .animation(.easeInOut(duration: 0.2), value: isExpanded)
        .transition(.move(edge: dismissEdge).combined(with: .opacity))
    }
}

extension NotificationPresenterView {
    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: 10)
    }

    private var dragGesture: some Gesture {
        DragGesture()
            .onChanged { value in
                let axis = dragAxis ?? value.translation.mainAxis
                dragAxis = axis

                offset =
                    switch axis {
                    case .horizontal:
                        CGSize(width: value.translation.width, height: .zero)
                    case .vertical:
                        CGSize(width: .zero, height: min(value.translation.height, maxPullDistance))
                    }
            }
            .onEnded { value in
                let axis = dragAxis ?? value.translation.mainAxis
                dragAxis = nil

                switch axis {
                case .horizontal where abs(value.translation.width) > horizontalDismissDistance:
                    let isLeading = (value.translation.width < .zero) == (layoutDirection == .leftToRight)
                    dismiss(to: isLeading ? .leading : .trailing)
                case .vertical where value.translation.height < -verticalSwipeDistance:
                    dismiss(to: .top)
                case .vertical where value.translation.height > verticalSwipeDistance:
                    expandIfNeeded()
                    offset = .zero
                case .horizontal, .vertical:
                    offset = .zero
                }
            }
    }

    private func onTap() {
        model.tapHandler?.value()
        dismiss(to: .top)
    }

    private func expandIfNeeded() {
        guard isTruncated else { return }
        model.cancelAutoDismiss?.value()
        isExpanded = true
    }

    private func dismiss(to edge: Edge) {
        dismissEdge = edge
        // The transition must get the new edge before the view is removed
        Task { dismissAction() }
    }
}

extension CGSize {
    fileprivate var mainAxis: Axis {
        abs(width) > abs(height) ? .horizontal : .vertical
    }
}

private let maxPullDistance: CGFloat = 30
private let verticalSwipeDistance: CGFloat = 20
private let horizontalDismissDistance: CGFloat = 100
