import Foundation
import SQLite3

/// 极简只读 SQLite 封装（系统自带 SQLite3，无第三方依赖）。
/// 仅支持参数化 SELECT，足够本 app 的字典查询。
final class SQLiteDB {
    private var db: OpaquePointer?
    // SQLite 要求拷贝绑定的字符串，否则 Swift 临时字符串失效会读到脏数据。
    private static let SQLITE_TRANSIENT = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

    init?(path: String) {
        guard sqlite3_open_v2(path, &db, SQLITE_OPEN_READONLY, nil) == SQLITE_OK else {
            if db != nil { sqlite3_close(db) }
            return nil
        }
    }

    deinit {
        if db != nil { sqlite3_close(db) }
    }

    /// 执行查询，对每一行调用 `row`。
    func query(_ sql: String, _ params: [String] = [], row: (Row) -> Void) {
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else { return }
        defer { sqlite3_finalize(stmt) }
        for (i, p) in params.enumerated() {
            sqlite3_bind_text(stmt, Int32(i + 1), p, -1, Self.SQLITE_TRANSIENT)
        }
        while sqlite3_step(stmt) == SQLITE_ROW {
            row(Row(stmt: stmt!))
        }
    }

    /// 单行取值器。
    struct Row {
        let stmt: OpaquePointer

        func string(_ i: Int32) -> String? {
            guard let c = sqlite3_column_text(stmt, i) else { return nil }
            return String(cString: c)
        }

        func int(_ i: Int32) -> Int? {
            guard sqlite3_column_type(stmt, i) != SQLITE_NULL else { return nil }
            return Int(sqlite3_column_int64(stmt, i))
        }
    }
}
