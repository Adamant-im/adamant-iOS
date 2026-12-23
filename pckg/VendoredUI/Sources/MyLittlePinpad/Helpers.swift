//
//  Helpers.swift
//  MyLittlePinpad
//
//  Created by Anokhov Pavel on 07.03.2018.
//

import UIKit

extension PinpadViewController {
	public static func instantiateFromResourceNib() -> PinpadViewController {
		Bundle.module.loadNibNamed("PinpadViewController", owner: nil, options: nil)!.first as! PinpadViewController
	}
}
