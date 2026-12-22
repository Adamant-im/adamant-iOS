//
//  ScaledButton.swift
//  MyLittlePinpad
//
//  Created by Anokhov Pavel on 07.03.2018.
//

import UIKit

@IBDesignable
class ScaledButton: RoundedButton {
	@IBInspectable
	public var imageScale: CGFloat = 0.7 {
		didSet {
			refreshScale()
		}
	}
	
	private func refreshScale() {
		contentHorizontalAlignment = .fill
		contentVerticalAlignment = .fill
		imageView?.contentMode = .scaleAspectFit
	}
	
	override func imageRect(forContentRect contentRect: CGRect) -> CGRect {
		let inset = bounds.width * (1 - imageScale) / 2
		return super.imageRect(forContentRect: contentRect.insetBy(dx: inset, dy: inset))
	}
	
	override var frame: CGRect {
		didSet {
			refreshScale()
		}
	}
	
	override var bounds: CGRect {
		didSet {
			refreshScale()
		}
	}
}
