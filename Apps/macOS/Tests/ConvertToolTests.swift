//
//  ConvertToolTests.swift
//  PHTV
//
//  Created by Phạm Hùng Tiến on 2026.
//  Copyright © 2026 Phạm Hùng Tiến. All rights reserved.
//

import XCTest
@testable import PHTV

final class ConvertToolTests: XCTestCase {
    private let suiteName = "PHTVConvertToolTests"
    private lazy var defaults = UserDefaults(suiteName: suiteName)!

    override func setUp() { defaults.removePersistentDomain(forName: suiteName) }
    override func tearDown() { defaults.removePersistentDomain(forName: suiteName) }

    private func choose(_ source: ConvertCodeTable, _ target: ConvertCodeTable, _ choice: String? = nil) {
        defaults.removePersistentDomain(forName: suiteName)
        defaults.set(source.rawValue, forKey: UserDefaultsKey.convertToolFromCode)
        defaults.set(target.rawValue, forKey: UserDefaultsKey.convertToolToCode)
        if let choice { defaults.set(true, forKey: choice) }
    }

    private func convert(
        _ text: String, _ source: ConvertCodeTable, _ target: ConvertCodeTable, _ choice: String? = nil
    ) -> String {
        choose(source, target, choice)
        return PHTVConvertToolTextConversionService.convert(text, defaults: defaults)
    }

    private func convertHTML(
        _ html: String, _ source: ConvertCodeTable, _ target: ConvertCodeTable, _ choice: String? = nil
    ) -> String {
        choose(source, target, choice)
        return PHTVConvertToolTextConversionService.convertHTML(html, defaults: defaults)
    }

    func testOldDocumentsAreReadWithTheRightCapitals() {
        XCTAssertEqual(convert("Céng hßa x· héi chñ nghÜa ViÖt Nam", .tcvn3, .unicode), "Cộng hòa xã hội chủ nghĩa Việt Nam")
        XCTAssertEqual(convert("Coäng hoøa xaõ hoäi chuû nghóa Vieät Nam", .vniWindows, .unicode), "Cộng hòa xã hội chủ nghĩa Việt Nam")
    }

    func testEveryTextComesBackAsItWas() {
        let texts = [
            "Cộng hòa xã hội chủ nghĩa Việt Nam",
            "CỘNG HÒA XÃ HỘI CHỦ NGHĨA VIỆT NAM\nĐộc lập - Tự do - Hạnh phúc",
            "SỞ GIÁO DỤC VÀ ĐÀO TẠO\r\nSở GD&ĐT Hà Nội, TP. Hồ Chí Minh, số 5 Lê Lợi",
            "Hà Nội là thủ đô, ở đó có Hồ Gươm.",
            "HÀ NỘI, 1/1/2000 (BẢN SAO)",
            "Ông Đỗ Văn Ân và bà Ơn",
        ]
        for table in ConvertCodeTable.allCases {
            for text in texts {
                XCTAssertEqual(convert(convert(text, .unicode, table), table, .unicode), text, table.displayName)
            }
        }
    }

    func testRemovingMarksKeepsTheCapitals() {
        let remove = "convertToolRemoveMark"
        XCTAssertEqual(convert("Đặng Thị Ánh ở TIỀN GIANG", .unicode, .unicode, remove), "Dang Thi Anh o TIEN GIANG")
        XCTAssertEqual(convert("§Æng V¨n Hïng", .tcvn3, .unicode, remove), "Dang Van Hung")
    }

    func testLetterCase() {
        XCTAssertEqual(convert("Đường về nhà", .unicode, .unicode, "convertToolToAllCaps"), "ĐƯỜNG VỀ NHÀ")
        XCTAssertEqual(convert("ĐƯỜNG VỀ NHÀ", .unicode, .unicode, "convertToolToAllNonCaps"), "đường về nhà")
        XCTAssertEqual(convert("ĐƯỜNG về nhà. ở đây! ấm", .unicode, .unicode, "convertToolToCapsFirstLetter"), "Đường về nhà. Ở đây! Ấm")
        XCTAssertEqual(convert("đường về nhà", .unicode, .unicode, "convertToolToCapsEachWord"), "Đường Về Nhà")
        XCTAssertEqual(convert("®­êng vÒ nhµ", .tcvn3, .unicode, "convertToolToAllCaps"), "ĐƯỜNG VỀ NHÀ")
    }

    func testFormattedTextKeepsItsTagsAndSymbols() {
        XCTAssertEqual(
            convertHTML(#"<p style="color:red">héi &amp; <b>nghÜa</b>&nbsp;ë <a href="http://a.vn/x?a=1&b=2">®©y</a></p>"#, .tcvn3, .unicode),
            #"<p style="color:red">hội &amp; <b>nghĩa</b>&nbsp;ở <a href="http://a.vn/x?a=1&b=2">đây</a></p>"#)
        XCTAssertEqual(
            convertHTML("<style>p { color: red }</style><!-- a --><p>về&nbsp;nhà</p>", .unicode, .unicode, "convertToolToAllCaps"),
            "<style>p { color: red }</style><!-- a --><p>VỀ&nbsp;NHÀ</p>")
        XCTAssertEqual(
            convertHTML("<div><i>một</i> hai</div><div>ba. bốn</div>", .unicode, .unicode, "convertToolToCapsFirstLetter"),
            "<div><i>Một</i> hai</div><div>Ba. Bốn</div>")
    }

    func testFormattedTextLosesTheFontsOfItsOldEncoding() {
        let old = #"<p style='font-family:".VnTimeH","serif"'>phông VNI-Times</p><font face="VNI-Helve">chữ</font>"#
        XCTAssertEqual(
            convertHTML(old, .unicode, .unicodeCompound, "convertToolRemoveMark"),
            #"<p style='font-family:"Times New Roman","serif"'>phong VNI-Times</p><font face="Arial">chu</font>"#)
        XCTAssertEqual(convertHTML(old, .vniWindows, .vniWindows), old)
    }

    func testBrokenTagsAreText() {
        for html in ["a < b", "<", "<a title=\"x>về", "&", "&nbsp", ""] {
            XCTAssertEqual(convertHTML(html, .unicode, .unicodeCompound).precomposedStringWithCanonicalMapping, html)
        }
    }
}
