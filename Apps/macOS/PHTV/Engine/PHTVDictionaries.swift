//
//  PHTVDictionaries.swift
//  PHTV
//
//  The words the engine knows: the English and the Vietnamese dictionary that
//  come with the app, and the words the user added.
//  Created by Phạm Hùng Tiến on 2026.
//  Copyright © 2026 Phạm Hùng Tiến. All rights reserved.
//

import Foundation
import os

/// A dictionary file, read where it lies on disk. A letter is a number from
/// 0 (a) to 25 (z); Vietnamese words are spelled with their Telex keys.
///
/// After the header ("PHT5", the number of nodes, the number of words) come
/// the nodes of a trie. A node is 32 bits (0–25: the letters that can follow,
/// 26: a word ends here, 27–28: how common that word is) and, for each of
/// these letters, where its node is. All numbers are little endian.
/// `scripts/tools/generate_dict_binary.swift` writes these files.
struct PHTVWordTrie: Sendable {
    let wordCount: Int
    private let nodeCount: Int
    private let data: Data

    private static let headerSize = 12
    private static let maximumWordLength = 30
    private static let letterBits: UInt32 = (1 << 26) - 1
    private static let endBit: UInt32 = 1 << 26
    private static let commonnessShift: UInt32 = 27

    init?(path: String) {
        guard let data = try? Data(contentsOf: URL(fileURLWithPath: path), options: .mappedIfSafe) else { return nil }
        self.init(data: data)
    }

    init?(data: Data) {
        guard data.count >= Self.headerSize, data.prefix(4).elementsEqual("PHT5".utf8) else { return nil }
        let (nodes, words) = data.withUnsafeBytes { (Self.number(in: $0, at: 4), Self.number(in: $0, at: 8)) }
        guard nodes > 0, data.count >= Self.headerSize + Int(nodes) * 4 else { return nil }
        self.data = data
        nodeCount = Int(nodes)
        wordCount = Int(words)
    }

    /// How common a word is, from 0 (rare) to 3. Nil when it is not here.
    func commonness(of letters: some Collection<UInt8>) -> Int? {
        guard !letters.isEmpty, letters.count <= Self.maximumWordLength else { return nil }
        return data.withUnsafeBytes { bytes in
            guard let node = Self.node(of: letters, in: bytes), let header = Self.header(of: node, in: bytes),
                  header & Self.endBit != 0 else { return nil }
            return Int((header >> Self.commonnessShift) & 3)
        }
    }

    func contains(_ letters: some Collection<UInt8>) -> Bool {
        commonness(of: letters) != nil
    }

    /// Whether a word that is not rare begins with these letters, or is them.
    func beginsCommonWord(_ letters: some Collection<UInt8>) -> Bool {
        var isFound = false
        forEachWord(beginningWith: letters) { _, commonness in
            isFound = commonness > 0
            return !isFound
        }
        return isFound
    }

    /// Goes through the words that begin with these letters, in alphabetical
    /// order, for as long as `body` returns true.
    func forEachWord(beginningWith letters: some Collection<UInt8>, _ body: (_ word: [UInt8], _ commonness: Int) -> Bool) {
        guard !letters.isEmpty else { return }
        data.withUnsafeBytes { bytes in
            guard let start = Self.node(of: letters, in: bytes) else { return }
            var word = Array(letters)
            var pending = [(node: start, letter: UInt8?.none, length: word.count)]
            // A damaged file must not keep this going.
            var remaining = nodeCount
            while let (node, letter, length) = pending.popLast(), remaining > 0 {
                remaining -= 1
                if let letter {
                    word.removeSubrange((length - 1)...)
                    word.append(letter)
                }
                guard length <= Self.maximumWordLength, let header = Self.header(of: node, in: bytes) else { return }
                if header & Self.endBit != 0, !body(word, Int((header >> Self.commonnessShift) & 3)) { return }
                var children = header & Self.letterBits, slot = children.nonzeroBitCount
                guard node + 4 + slot * 4 <= bytes.count else { return }
                // The last one first, so that the first is the next to go.
                while children != 0 {
                    let letter = UInt8(31 - children.leadingZeroBitCount)
                    slot -= 1
                    pending.append((Self.headerSize + Int(Self.number(in: bytes, at: node + 4 + slot * 4)), letter, length + 1))
                    children &= ~(1 << letter)
                }
            }
        }
    }

    /// Has the whole file in memory now, so that nobody who types waits for
    /// the disk. The system may still let go of it when memory is short.
    @inline(never) @discardableResult
    func readAhead() -> UInt8 {
        data.withUnsafeBytes { bytes in
            stride(from: 0, to: bytes.count, by: Int(getpagesize())).reduce(0) { $0 &+ bytes[$1] }
        }
    }

    /// Where the node is that these letters lead to, whether or not a word
    /// ends there.
    private static func node(of letters: some Collection<UInt8>, in bytes: UnsafeRawBufferPointer) -> Int? {
        var node = headerSize
        for letter in letters {
            guard letter < 26, let header = header(of: node, in: bytes), header & (1 << letter) != 0 else { return nil }
            // One slot for each letter that is there, in alphabetical order.
            let slot = (header & ((1 << letter) - 1)).nonzeroBitCount
            guard node + 8 + slot * 4 <= bytes.count else { return nil }
            node = headerSize + Int(number(in: bytes, at: node + 4 + slot * 4))
        }
        return node
    }

    private static func header(of node: Int, in bytes: UnsafeRawBufferPointer) -> UInt32? {
        node + 4 <= bytes.count ? number(in: bytes, at: node) : nil
    }

    private static func number(in bytes: UnsafeRawBufferPointer, at offset: Int) -> UInt32 {
        UInt32(littleEndian: bytes.loadUnaligned(fromByteOffset: offset, as: UInt32.self))
    }
}

/// The dictionaries in use. The app loads them on its own time; the thread
/// that types only ever reads a copy.
enum PHTVDictionaries {
    struct Content: Sendable {
        var english: PHTVWordTrie?
        var vietnamese: PHTVWordTrie?
        /// In lower case, as the user added them.
        var ownEnglishWords: Set<String> = []
        var ownVietnameseWords: Set<String> = []
    }

    private static let content = OSAllocatedUnfairLock(initialState: Content())

    static var current: Content { content.withLock { $0 } }

    static func loadEnglish(path: String) -> Bool { load(\.english, path) }
    static func loadVietnamese(path: String) -> Bool { load(\.vietnamese, path) }

    /// Reads a dictionary once; it does not change while the app runs.
    private static func load(_ dictionary: WritableKeyPath<Content, PHTVWordTrie?> & Sendable, _ path: String) -> Bool {
        guard current[keyPath: dictionary] == nil else { return true }
        guard let trie = PHTVWordTrie(path: path) else { return false }
        content.withLock { $0[keyPath: dictionary] = trie }
        trie.readAhead()
        return true
    }

    static func setOwnWords(english: Set<String>, vietnamese: Set<String>) {
        content.withLock {
            $0.ownEnglishWords = english
            $0.ownVietnameseWords = vietnamese
        }
    }

    /// `[{"word": "Winport", "type": "en"}, …]`; anything else clears the list.
    static func loadOwnWords(json: Data) {
        let entries = (try? JSONSerialization.jsonObject(with: json)) as? [Any] ?? []
        var english: Set<String> = [], vietnamese: Set<String> = []
        for entry in entries {
            guard let entry = entry as? [String: Any], let text = entry["word"] as? String,
                  let type = (entry["type"] as? String)?.lowercased() else { continue }
            let word = text.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            guard !word.isEmpty else { continue }
            if ["en", "english"].contains(type) { english.insert(word) }
            if ["vi", "vietnamese"].contains(type) { vietnamese.insert(word) }
        }
        setOwnWords(english: english, vietnamese: vietnamese)
    }
}
