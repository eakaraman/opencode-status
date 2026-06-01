//
//  Item.swift
//  opencode-status
//
//  Created by Enes Karaman on 2.06.2026.
//

import Foundation
import SwiftData

@Model
final class Item {
    var timestamp: Date
    
    init(timestamp: Date) {
        self.timestamp = timestamp
    }
}
