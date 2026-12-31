//
//  EncodingDetectorTests.swift
//  PHTV
//
//  Created by Phạm Hùng Tiến on 2026.
//  Copyright © 2026 Phạm Hùng Tiến. All rights reserved.
//

import XCTest
@testable import PHTV

final class EncodingDetectorTests: XCTestCase {
    private let text = """
        Cộng hòa xã hội chủ nghĩa Việt Nam. Độc lập, tự do, hạnh phúc.
        Kính gửi: phòng Đào tạo. Em tên là Nguyễn Thị Ánh, sinh viên năm thứ ba.
        """

    /// The text as an old document holds it.
    private func written(_ text: String, in table: ConvertCodeTable) throws -> String {
        let suiteName = "PHTVEncodingDetectorTests"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }
        defaults.set(ConvertCodeTable.unicode.rawValue, forKey: UserDefaultsKey.convertToolFromCode)
        defaults.set(table.rawValue, forKey: UserDefaultsKey.convertToolToCode)
        return PHTVConvertToolTextConversionService.convert(text, defaults: defaults)
    }

    func testFindsTheEncodingOfADocument() throws {
        for table in ConvertCodeTable.allCases {
            let document = try written(text, in: table)
            XCTAssertEqual(document.utf16.elementsEqual(text.utf16), table == .unicode, document)
            XCTAssertEqual(PHTVEncodingDetector.encoding(of: document), table, document)
        }
    }

    func testOneLineIsEnough() throws {
        for line in ["Tiếng Việt", "Đường Trần Hưng Đạo", "HỢP ĐỒNG LAO ĐỘNG", "bản này của bạn"] {
            for table in ConvertCodeTable.allCases {
                XCTAssertEqual(PHTVEncodingDetector.encoding(of: try written(line, in: table)), table, line)
            }
        }
    }

    func testTextWithoutVietnameseMarksIsLeftOpen() {
        for text in ["", "hello world", "1234 !?", "Müller, Señor, façade", "日本語"] {
            XCTAssertNil(PHTVEncodingDetector.encoding(of: text), text)
        }
    }
}
