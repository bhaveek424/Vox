//
//  Item.swift
//  Vox
//
//  Created by Bhaveek Jain on 04/03/26.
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
