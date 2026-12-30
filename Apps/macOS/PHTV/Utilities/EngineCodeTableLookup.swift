//
//  EngineCodeTableLookup.swift
//  PHTV
//  Created by Phạm Hùng Tiến on 2026.
//  Copyright © 2026 Phạm Hùng Tiến. All rights reserved.
//

import Foundation

/// Finds a letter in one code table and its place in another. A key code
/// carries the hat or hook of its letter; its variants are the capital and the
/// small letter for each tone.
enum EngineCodeTableLookup {
    static func findSourceKey(codeTable: Int32, character: UInt16) -> (keyCode: UInt32, variantIndex: Int32)? {
        sources[index(codeTable)][character]
    }

    static func variantCount(codeTable: Int32, keyCode: UInt32) -> Int32 {
        Int32(vnCodeTable[index(codeTable)][keyCode]?.count ?? 0)
    }

    static func characterForKey(codeTable: Int32, keyCode: UInt32, variantIndex: Int32) -> UInt16? {
        guard let variants = vnCodeTable[index(codeTable)][keyCode], variants.indices.contains(Int(variantIndex)) else { return nil }
        return variants[Int(variantIndex)]
    }

    private static func index(_ codeTable: Int32) -> Int {
        vnCodeTable.indices.contains(Int(codeTable)) ? Int(codeTable) : 0
    }

    /// Where each character of a table comes from. TCVN3 writes a capital with
    /// a tone like the small letter; the first of the two counts.
    private static let sources: [[UInt16: (keyCode: UInt32, variantIndex: Int32)]] = vnCodeTable.map { table in
        var sources: [UInt16: (keyCode: UInt32, variantIndex: Int32)] = [:]
        for (key, variants) in table.sorted(by: { $0.key < $1.key }) {
            for (index, character) in variants.enumerated() where sources[character] == nil {
                sources[character] = (key, Int32(index))
            }
        }
        return sources
    }
}
