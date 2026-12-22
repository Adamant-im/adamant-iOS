//
//  ChatInputBar.swift
//  Adamant
//
//  Created by Andrey Golubenko on 23.12.2022.
//  Copyright © 2022 Adamant. All rights reserved.
//

import CommonKit
import InputBarAccessoryView
import SnapKit
import UIKit

final class ChatInputBar: InputBarAccessoryView {
    var onAttachmentButtonTap: (() -> Void)?
    var onImagePasted: ((UIImage) -> Void)?

    var fee = "" {
        didSet { updateFeeLabel() }
    }

    var isEnabled = true {
        didSet { updateIsEnabled() }
    }

    var isForcedSendEnabled = false {
        didSet { updateSendIsEnabled() }
    }

    var isAttachmentButtonEnabled = true {
        didSet { updateIsAttachmentButtonEnabled() }
    }

    var text: String {
        get { inputTextView.text }
        set { inputTextView.text = newValue }
    }

    private lazy var feeLabel = makeFeeLabel()
    private lazy var attachmentButton = makeAttachmentButton()

    override init(frame: CGRect) {
        super.init(frame: frame)
        configure()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        configure()
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        updateLayerColors()
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        sendButton.isEnabled = (isEnabled && !inputTextView.text.isEmpty) || isForcedSendEnabled
    }

    override func calculateIntrinsicContentSize() -> CGSize {
        let superSize = super.calculateIntrinsicContentSize()

        // Calculate the required height
        let superTopStackViewHeight =
            topStackView.arrangedSubviews.count > .zero
            ? topStackView.bounds.height
            : .zero

        let validTopStackViewHeight = topStackView.arrangedSubviews.map {
            $0.frame.height
        }.reduce(0, +)

        return .init(
            width: superSize.width,
            height: superSize.height
                - superTopStackViewHeight
                + validTopStackViewHeight
        )
    }

    override func inputTextViewDidChange() {
        super.inputTextViewDidChange()

        sendButton.isEnabled =
            isForcedSendEnabled
            ? true
            : sendButton.isEnabled
    }
}

extension ChatInputBar {
    fileprivate func updateFeeLabel() {
        feeLabel.setTitle(fee.isEmpty ? " " : fee, for: .normal)
        feeLabel.setSize(feeLabel.titleLabel?.intrinsicContentSize ?? .zero, animated: false)
    }

    fileprivate func updateIsEnabled() {
        inputTextView.isEditable = isEnabled
        sendButton.isEnabled = isEnabled
        attachmentButton.isEnabled = isEnabled

        inputTextView.placeholder =
            isEnabled
            ? .adamant.chat.messageInputPlaceholder
            : ""

        inputTextView.backgroundColor =
            isEnabled
            ? .adamant.chatInputFieldBarBackground
            : .adamant.chatInputBarBackground

        updateLayerColors()
        updateIsAttachmentButtonEnabled()
    }

    fileprivate func updateSendIsEnabled() {
        sendButton.isEnabled = (isEnabled && !inputTextView.text.isEmpty) || isForcedSendEnabled
    }

    fileprivate func updateIsAttachmentButtonEnabled() {
        let isEnabled = isEnabled && isAttachmentButtonEnabled

        attachmentButton.isEnabled = isEnabled
        attachmentButton.tintColor =
            isEnabled
            ? .adamant.primary
            : .adamant.disableBorderColor
    }

    fileprivate func updateLayerColors() {
        let borderColor =
            isEnabled
            ? UIColor.adamant.chatInputBarBorderColor.cgColor
            : UIColor.adamant.disableBorderColor.cgColor

        sendButton.layer.borderColor = borderColor
        inputTextView.layer.borderColor = borderColor
    }

    fileprivate func configure() {
        backgroundColor = .adamant.chatInputBarBackground
        backgroundView.backgroundColor = .adamant.chatInputBarBackground
        separatorLine.backgroundColor = .adamant.chatInputBarBorderColor

        configureLayout()
        configureSendButton()
        configureTextView()
        updateIsEnabled()
        updateFeeLabel()
    }

    fileprivate func configureLayout() {
        setStackViewItems([sendButton], forStack: .right, animated: false)
        setStackViewItems([feeLabel, .flexibleSpace], forStack: .bottom, animated: false)
        setStackViewItems([attachmentButton], forStack: .left, animated: false)

        // Adding spacing between leftStackView (attachment button) and message input field
        setLeftStackViewWidthConstant(
            to: attachmentButtonSize + baseInsetSize * 2,
            animated: false
        )

        leftStackView.layoutMargins = .init(
            top: .zero,
            left: .zero,
            bottom: .zero,
            right: baseInsetSize * 2
        )

        leftStackView.alignment = .bottom
        leftStackView.isLayoutMarginsRelativeArrangement = true
    }

    fileprivate func configureSendButton() {
        sendButton.layer.cornerRadius = cornerRadius
        sendButton.layer.borderWidth = 1
        sendButton.tintColor = .adamant.primary
        sendButton.setSize(.init(width: buttonWidth, height: buttonHeight), animated: false)
        sendButton.title = nil
        sendButton.image = .asset(named: "Arrow")
        sendButton.accessibilityIdentifier = "sendButton"
    }

    fileprivate func configureTextView() {
        inputTextView.autocorrectionType = .no
        inputTextView.placeholderTextColor = .adamant.chatPlaceholderTextColor
        inputTextView.layer.borderWidth = 1
        inputTextView.layer.cornerRadius = cornerRadius
        inputTextView.layer.masksToBounds = true
        inputTextView.isImagePasteEnabled = false

        inputTextView.textContainerInset = .init(
            top: baseInsetSize + 2,
            left: baseInsetSize * 2,
            bottom: baseInsetSize - 2,
            right: baseInsetSize * 2
        )

        inputTextView.placeholderLabelInsets = .init(
            top: baseInsetSize + 2,
            left: baseInsetSize * 2 + 4,
            bottom: baseInsetSize - 2,
            right: baseInsetSize * 2
        )

        inputTextView.scrollIndicatorInsets = .init(
            top: baseInsetSize + 2,
            left: .zero,
            bottom: baseInsetSize + 2,
            right: .zero
        )
    }

    fileprivate func makeAttachmentButton() -> InputBarButtonItem {
        let button = InputBarButtonItem().onTouchUpInside { [weak self] _ in
            self?.onAttachmentButtonTap?()
        }

        button.image = .asset(named: "Attachment")
        button.setSize(
            .init(width: attachmentButtonSize, height: attachmentButtonSize),
            animated: false
        )
        return button
    }

    fileprivate func makeFeeLabel() -> InputBarButtonItem {
        let feeLabel = InputBarButtonItem()
        feeLabel.isEnabled = false
        feeLabel.titleLabel?.font = .systemFont(ofSize: 12)
        return feeLabel
    }
}

extension InputTextView {
    open override func canPerformAction(
        _ action: Selector,
        withSender sender: Any?
    ) -> Bool {
        if action == #selector(paste(_:)) && UIPasteboard.general.image != nil {
            return true
        }
        return super.canPerformAction(action, withSender: sender)
    }

    open override func paste(_ sender: Any?) {
        super.paste(sender)

        guard let view = inputBarAccessoryView as? ChatInputBar,
            let image = UIPasteboard.general.image
        else { return }

        view.onImagePasted?(image)
    }
}

private let attachmentButtonSize: CGFloat = 36
private let baseInsetSize: CGFloat = 6
private let buttonHeight: CGFloat = 36
private let buttonWidth: CGFloat = 46
private let cornerRadius: CGFloat = 12
