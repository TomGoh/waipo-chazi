import XCTest
@testable import Tts

/// 针对打包字典的离线断言（M2 数据层）。
final class DictionaryServiceTests: XCTestCase {

    private func makeService() throws -> DictionaryService {
        let url = try XCTUnwrap(
            Bundle(for: Self.self).url(forResource: "dictionary", withExtension: "sqlite"),
            "测试包内找不到 dictionary.sqlite"
        )
        return try XCTUnwrap(DictionaryService(path: url.path))
    }

    func testPolyphoneReadingsAndExamples() throws {
        let dict = try makeService()
        let xing = try XCTUnwrap(dict.lookup(char: "行"))
        XCTAssertTrue(xing.isPolyphonic)
        XCTAssertEqual(xing.primaryReading?.display, "xíng")
        // 展示的每个读音要么是主读音，要么有组词佐证（不空着多音卡片）
        for r in xing.readings {
            XCTAssertTrue(r.isPrimary || !r.examples.isEmpty, "读音 \(r.display) 既非主读音又无组词")
        }
        // háng 读音应能找到“银行”
        let hang = xing.readings.first { $0.syllableTone == "hang2" }
        XCTAssertTrue(hang?.examples.contains { $0.word == "银行" } ?? false)
    }

    func testReadingsCappedAtThree() throws {
        let dict = try makeService()
        let xing = try XCTUnwrap(dict.lookup(char: "行"))
        XCTAssertLessThanOrEqual(xing.readings.count, 3)
    }

    func testHomophonesExcludeSelf() throws {
        let dict = try makeService()
        let yin = try XCTUnwrap(dict.lookup(char: "银"))
        let homos = yin.primaryReading?.homophones.map(\.char) ?? []
        XCTAssertFalse(homos.contains("银"))
    }

    func testExampleWordsAreNatural() throws {
        let dict = try makeService()
        // 银 的首选组词应是“银行”（jieba 词频排序的体现，而非“中银”）
        let yin = try XCTUnwrap(dict.lookup(char: "银"))
        XCTAssertEqual(yin.primaryReading?.examples.first?.word, "银行")
    }

    func testMonophonicChar() throws {
        let dict = try makeService()
        let ma = try XCTUnwrap(dict.lookup(char: "妈"))
        XCTAssertFalse(ma.isPolyphonic)
        XCTAssertTrue(ma.inDictionary)
    }

    func testNonSingleCharReturnsNil() throws {
        let dict = try makeService()
        XCTAssertNil(dict.lookup(char: "你好"))
    }

    func testIsCommon() throws {
        let dict = try makeService()
        XCTAssertTrue(dict.isCommon(char: "好"))
        XCTAssertFalse(dict.isCommon(char: "靐"))
    }
}
