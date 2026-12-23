//
//  CGSize+adamant.swift
//  Adamant
//
//  Created by Andrey Golubenko on 02.01.2023.
//  Copyright © 2023 Adamant. All rights reserved.
//

import CoreGraphics

extension CGSize {
    public init(squareSize: CGFloat) {
        self.init(width: squareSize, height: squareSize)
    }
}

extension CGSize: @retroactive Hashable {
    public func hash(into hasher: inout Hasher) {
        hasher.combine(width)
        hasher.combine(height)
    }
}
