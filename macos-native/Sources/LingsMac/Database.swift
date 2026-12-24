import Foundation
import SQLite3

private let SQLITE_TRANSIENT = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

final class LingsDatabase {
    let dbURL: URL
    private let queue = DispatchQueue(label: "studio.lings.db", qos: .userInitiated)
    private var db: OpaquePointer?

    init() throws {
        self.dbURL = Self.resolveDBURL()
        try FileManager.default.createDirectory(at: dbURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        try openAndMigrate()
    }

    deinit {
        if let db = db {
            sqlite3_close(db)
        }
    }

    static func resolveDBURL() -> URL {
        // Portable mode: if a Lings_db folder sits next to the .app bundle, use it
        let bundleDir = Bundle.main.bundleURL.deletingLastPathComponent()
        let portableDir = bundleDir.appendingPathComponent("Lings_db", isDirectory: true)
        var isDir: ObjCBool = false
        if FileManager.default.fileExists(atPath: portableDir.path, isDirectory: &isDir), isDir.boolValue {
            return portableDir.appendingPathComponent("lings.db")
        }
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support")
        return appSupport.appendingPathComponent("Lings", isDirectory: true).appendingPathComponent("lings.db")
    }

    private func openAndMigrate() throws {
        if sqlite3_open(dbURL.path, &db) != SQLITE_OK {
            throw dbError("Cannot open database")
        }
        try exec("""
            PRAGMA journal_mode=WAL;
            PRAGMA synchronous=NORMAL;
            PRAGMA foreign_keys=ON;
            PRAGMA cache_size=-2000;
            CREATE TABLE IF NOT EXISTS libraries(
                id INTEGER PRIMARY KEY,
                path TEXT NOT NULL UNIQUE,
                name TEXT NOT NULL,
                added_at INTEGER NOT NULL
            );
            CREATE TABLE IF NOT EXISTS audio(
                id INTEGER PRIMARY KEY,
                path TEXT NOT NULL UNIQUE,
                name TEXT NOT NULL,
                ext TEXT NOT NULL,
                library_id INTEGER NOT NULL,
                description TEXT NOT NULL DEFAULT '',
                duration REAL NOT NULL DEFAULT 0,
                rating REAL NOT NULL DEFAULT 0,
                artist TEXT NOT NULL DEFAULT '',
                album TEXT NOT NULL DEFAULT '',
                genre TEXT NOT NULL DEFAULT '',
                year TEXT NOT NULL DEFAULT '',
                tags TEXT NOT NULL DEFAULT '',
                scanned_at INTEGER NOT NULL,
                playlist INTEGER NOT NULL DEFAULT 0,
                favorite INTEGER NOT NULL DEFAULT 0,
                FOREIGN KEY(library_id) REFERENCES libraries(id) ON DELETE CASCADE
            );
            CREATE INDEX IF NOT EXISTS idx_audio_name ON audio(name);
            CREATE INDEX IF NOT EXISTS idx_audio_scan ON audio(scanned_at);
            CREATE INDEX IF NOT EXISTS idx_audio_lib ON audio(library_id);
        """)

        let existing = try tableColumns("audio")
        let ucsColumns = [
            "cat_id", "category", "sub_category", "user_category",
            "vendor_category", "fx_name", "creator_id", "source_id",
            "user_data", "ucs_library"
        ]
        for col in ucsColumns where !existing.contains(col) {
            try exec("ALTER TABLE audio ADD COLUMN \(col) TEXT NOT NULL DEFAULT ''")
        }
    }

    private func dbError(_ fallback: String) -> NSError {
        let msg = db.flatMap { sqlite3_errmsg($0) }.map { String(cString: $0) } ?? fallback
        return NSError(domain: "LingsDB", code: 1, userInfo: [NSLocalizedDescriptionKey: msg])
    }

    private func exec(_ sql: String) throws {
        var errMsg: UnsafeMutablePointer<CChar>?
        if sqlite3_exec(db, sql, nil, nil, &errMsg) != SQLITE_OK {
            let message = errMsg.map { String(cString: $0) } ?? "SQLite error"
            sqlite3_free(errMsg)
            throw NSError(domain: "LingsDB", code: 2, userInfo: [NSLocalizedDescriptionKey: message])
        }
    }

    private func tableColumns(_ table: String) throws -> Set<String> {
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, "PRAGMA table_info(\(table))", -1, &stmt, nil) == SQLITE_OK else {
            throw dbError("Failed pragma table_info")
        }
        defer { sqlite3_finalize(stmt) }
        var cols = Set<String>()
        while sqlite3_step(stmt) == SQLITE_ROW {
            if let c = sqlite3_column_text(stmt, 1) {
                cols.insert(String(cString: c))
            }
        }
        return cols
    }

    private func colText(_ stmt: OpaquePointer?, _ idx: Int32) -> String {
        guard let c = sqlite3_column_text(stmt, idx) else { return "" }
        return String(cString: c)
    }

    func listLibraries() throws -> [LibraryItem] {
        try queue.sync {
            var stmt: OpaquePointer?
            let sql = "SELECT id, path, name FROM libraries ORDER BY name COLLATE NOCASE"
            guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else {
                throw dbError("listLibraries prepare failed")
            }
            defer { sqlite3_finalize(stmt) }
            var results: [LibraryItem] = []
            let fm = FileManager.default
            while sqlite3_step(stmt) == SQLITE_ROW {
                let id = sqlite3_column_int64(stmt, 0)
                let path = colText(stmt, 1)
                let name = colText(stmt, 2)
                var isDir: ObjCBool = false
                let exists = fm.fileExists(atPath: path, isDirectory: &isDir) && isDir.boolValue
                results.append(LibraryItem(id: id, path: path, name: name, exists: exists))
            }
            return results
        }
    }

    func totalAudioCount() -> Int {
        queue.sync {
            var stmt: OpaquePointer?
            guard sqlite3_prepare_v2(db, "SELECT count(*) FROM audio", -1, &stmt, nil) == SQLITE_OK else { return 0 }
            defer { sqlite3_finalize(stmt) }
            return sqlite3_step(stmt) == SQLITE_ROW ? Int(sqlite3_column_int64(stmt, 0)) : 0
        }
    }

    func listAudio(view: NavView, libraryId: Int64? = nil) throws -> [AudioItem] {
        try queue.sync {
            var clauses: [String] = []
            switch view {
            case .all: break
            case .playlist: clauses.append("a.playlist = 1")
            case .favorites: clauses.append("a.favorite = 1")
            case .recent: clauses.append("a.scanned_at >= strftime('%s','now') - 604800")
            }
            if let libId = libraryId {
                clauses.append("a.library_id = \(libId)")
            }
            let whereClause = clauses.isEmpty ? "" : " WHERE " + clauses.joined(separator: " AND ")
            let sql = """
                SELECT a.id, a.path, a.name, a.ext, a.library_id, l.name, a.description,
                       a.duration, a.rating, a.artist, a.album, a.genre, a.year, a.tags,
                       a.scanned_at, a.playlist, a.favorite,
                       a.cat_id, a.category, a.sub_category, a.user_category, a.vendor_category,
                       a.fx_name, a.creator_id, a.source_id, a.user_data, a.ucs_library
                FROM audio a
                JOIN libraries l ON l.id = a.library_id
                \(whereClause)
                ORDER BY a.name COLLATE NOCASE
            """
            var stmt: OpaquePointer?
            guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else {
                throw dbError("listAudio prepare failed")
            }
            defer { sqlite3_finalize(stmt) }
            var items: [AudioItem] = []
            let fm = FileManager.default
            var parentDirCache: [String: Bool] = [:]

            while sqlite3_step(stmt) == SQLITE_ROW {
                let path = colText(stmt, 1)
                let parent = (path as NSString).deletingLastPathComponent
                let libExists: Bool
                if let cached = parentDirCache[parent] {
                    libExists = cached
                } else {
                    var isDir: ObjCBool = false
                    let ok = fm.fileExists(atPath: parent, isDirectory: &isDir) && isDir.boolValue
                    parentDirCache[parent] = ok
                    libExists = ok
                }
                let pathExists = libExists && fm.fileExists(atPath: path)

                let ucs = UcsMeta(
                    catId: colText(stmt, 17),
                    category: colText(stmt, 18),
                    subCategory: colText(stmt, 19),
                    userCategory: colText(stmt, 20),
                    vendorCategory: colText(stmt, 21),
                    fxName: colText(stmt, 22),
                    creatorId: colText(stmt, 23),
                    sourceId: colText(stmt, 24),
                    userData: colText(stmt, 25),
                    ucsLibrary: colText(stmt, 26)
                )

                items.append(AudioItem(
                    id: sqlite3_column_int64(stmt, 0),
                    path: path,
                    name: colText(stmt, 2),
                    ext: colText(stmt, 3),
                    libraryId: sqlite3_column_int64(stmt, 4),
                    library: colText(stmt, 5),
                    description: colText(stmt, 6),
                    duration: sqlite3_column_double(stmt, 7),
                    rating: sqlite3_column_double(stmt, 8),
                    artist: colText(stmt, 9),
                    album: colText(stmt, 10),
                    genre: colText(stmt, 11),
                    year: colText(stmt, 12),
                    tags: colText(stmt, 13),
                    scannedAt: sqlite3_column_int64(stmt, 14),
                    playlist: sqlite3_column_int(stmt, 15) != 0,
                    favorite: sqlite3_column_int(stmt, 16) != 0,
                    ucs: ucs,
                    pathExists: pathExists,
                    libraryExists: libExists
                ))
            }
            return items
        }
    }

    func setPlaylist(ids: [Int64], value: Bool) throws {
        try queue.sync {
            try exec("BEGIN IMMEDIATE TRANSACTION")
            do {
                var stmt: OpaquePointer?
                guard sqlite3_prepare_v2(db, "UPDATE audio SET playlist=?1 WHERE id=?2", -1, &stmt, nil) == SQLITE_OK else {
                    throw dbError("setPlaylist prepare")
                }
                defer { sqlite3_finalize(stmt) }
                for id in ids {
                    sqlite3_reset(stmt)
                    sqlite3_bind_int(stmt, 1, value ? 1 : 0)
                    sqlite3_bind_int64(stmt, 2, id)
                    if sqlite3_step(stmt) != SQLITE_DONE { throw dbError("setPlaylist step") }
                }
                try exec("COMMIT")
            } catch {
                try? exec("ROLLBACK")
                throw error
            }
        }
    }

    func setFavorite(ids: [Int64], value: Bool) throws {
        try queue.sync {
            try exec("BEGIN IMMEDIATE TRANSACTION")
            do {
                var stmt: OpaquePointer?
                guard sqlite3_prepare_v2(db, "UPDATE audio SET favorite=?1 WHERE id=?2", -1, &stmt, nil) == SQLITE_OK else {
                    throw dbError("setFavorite prepare")
                }
                defer { sqlite3_finalize(stmt) }
                for id in ids {
                    sqlite3_reset(stmt)
                    sqlite3_bind_int(stmt, 1, value ? 1 : 0)
                    sqlite3_bind_int64(stmt, 2, id)
                    if sqlite3_step(stmt) != SQLITE_DONE { throw dbError("setFavorite step") }
                }
                try exec("COMMIT")
            } catch {
                try? exec("ROLLBACK")
                throw error
            }
        }
    }

    func removeFromIndex(ids: [Int64]) throws {
        try queue.sync {
            try exec("BEGIN IMMEDIATE TRANSACTION")
            do {
                var stmt: OpaquePointer?
                guard sqlite3_prepare_v2(db, "DELETE FROM audio WHERE id=?1", -1, &stmt, nil) == SQLITE_OK else {
                    throw dbError("removeFromIndex prepare")
                }
                defer { sqlite3_finalize(stmt) }
                for id in ids {
                    sqlite3_reset(stmt)
                    sqlite3_bind_int64(stmt, 1, id)
                    if sqlite3_step(stmt) != SQLITE_DONE { throw dbError("removeFromIndex step") }
                }
                try exec("COMMIT")
            } catch {
                try? exec("ROLLBACK")
                throw error
            }
        }
    }

    func removeLibrary(id: Int64) throws {
        try queue.sync {
            var stmt: OpaquePointer?
            guard sqlite3_prepare_v2(db, "DELETE FROM libraries WHERE id=?1", -1, &stmt, nil) == SQLITE_OK else {
                throw dbError("removeLibrary prepare")
            }
            defer { sqlite3_finalize(stmt) }
            sqlite3_bind_int64(stmt, 1, id)
            if sqlite3_step(stmt) != SQLITE_DONE { throw dbError("removeLibrary step") }
        }
    }

    func clearScanResults() throws {
        try queue.sync {
            try exec("BEGIN IMMEDIATE TRANSACTION; DELETE FROM audio; DELETE FROM libraries; COMMIT;")
            try? exec("VACUUM;")
        }
    }

    func exportDatabase(to destination: URL) throws {
        try queue.sync {
            try exec("PRAGMA wal_checkpoint(FULL);")
            let fm = FileManager.default
            if fm.fileExists(atPath: destination.path) {
                try fm.removeItem(at: destination)
            }
            try fm.copyItem(at: dbURL, to: destination)
        }
    }

    func updateMetadata(
        id: Int64,
        path: String,
        description: String,
        rating: Double,
        tags: String,
        ucs: UcsMeta
    ) throws {
        let clampedRating = min(max(rating, 0.0), 5.0)
        try queue.sync {
            let sql = """
                UPDATE audio SET description=?1, rating=?2, tags=?3,
                    cat_id=?4, category=?5, sub_category=?6, user_category=?7,
                    vendor_category=?8, fx_name=?9, creator_id=?10, source_id=?11,
                    user_data=?12, ucs_library=?13
                WHERE id=?14
            """
            var stmt: OpaquePointer?
            guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else {
                throw dbError("updateMetadata prepare")
            }
            defer { sqlite3_finalize(stmt) }
            sqlite3_bind_text(stmt, 1, description, -1, SQLITE_TRANSIENT)
            sqlite3_bind_double(stmt, 2, clampedRating)
            sqlite3_bind_text(stmt, 3, tags, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(stmt, 4, ucs.catId, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(stmt, 5, ucs.category, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(stmt, 6, ucs.subCategory, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(stmt, 7, ucs.userCategory, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(stmt, 8, ucs.vendorCategory, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(stmt, 9, ucs.fxName, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(stmt, 10, ucs.creatorId, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(stmt, 11, ucs.sourceId, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(stmt, 12, ucs.userData, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(stmt, 13, ucs.ucsLibrary, -1, SQLITE_TRANSIENT)
            sqlite3_bind_int64(stmt, 14, id)
            if sqlite3_step(stmt) != SQLITE_DONE { throw dbError("updateMetadata step") }
        }
        // Write back WAV iXML / ASWG if file is WAV and exists
        let url = URL(fileURLWithPath: path)
        if FileManager.default.fileExists(atPath: path) {
            try AudioMetadata.writeIXML(url: url, ucs: ucs)
        }
    }

    /// Runs a full transactional folder scan in a background thread; rolls back completely if cancelled.
    func scanFolder(
        rootURL: URL,
        isCancelled: @escaping () -> Bool,
        onProgress: @escaping (ScanPhase, Int, Int, String) -> Void
    ) throws -> (completed: Bool, count: Int) {
        var isDir: ObjCBool = false
        guard FileManager.default.fileExists(atPath: rootURL.path, isDirectory: &isDir), isDir.boolValue else {
            throw NSError(domain: "LingsScan", code: 1, userInfo: [NSLocalizedDescriptionKey: "Folder does not exist"])
        }

        // Phase 1: Count audio files
        var files: [URL] = []
        let enumerator = FileManager.default.enumerator(
            at: rootURL,
            includingPropertiesForKeys: [.isRegularFileKey],
            options: [.skipsHiddenFiles]
        )
        var lastTick = CFAbsoluteTimeGetCurrent()
        while let fileURL = enumerator?.nextObject() as? URL {
            if isCancelled() { return (false, 0) }
            let ext = fileURL.pathExtension.lowercased()
            guard AudioMetadata.supportedExtensions.contains(ext) else { continue }
            if let values = try? fileURL.resourceValues(forKeys: [.isRegularFileKey]), values.isRegularFile == true {
                files.append(fileURL)
                let now = CFAbsoluteTimeGetCurrent()
                if now - lastTick >= 0.08 {
                    lastTick = now
                    onProgress(.counting, files.count, 0, fileURL.path)
                }
            }
        }
        if isCancelled() { return (false, 0) }
        onProgress(.scanning, 0, files.count, rootURL.path)

        // Phase 2: Transactional scan using dedicated connection so reads aren't blocked
        var scanDB: OpaquePointer?
        guard sqlite3_open(dbURL.path, &scanDB) == SQLITE_OK, let conn = scanDB else {
            throw NSError(domain: "LingsScan", code: 2, userInfo: [NSLocalizedDescriptionKey: "Cannot open database for scan"])
        }
        defer { sqlite3_close(conn) }

        func scanExec(_ sql: String) throws {
            var err: UnsafeMutablePointer<CChar>?
            if sqlite3_exec(conn, sql, nil, nil, &err) != SQLITE_OK {
                let msg = err.map { String(cString: $0) } ?? "SQLite error"
                sqlite3_free(err)
                throw NSError(domain: "LingsScan", code: 3, userInfo: [NSLocalizedDescriptionKey: msg])
            }
        }

        try scanExec("PRAGMA busy_timeout=5000; PRAGMA foreign_keys=ON; PRAGMA cache_size=-2000; BEGIN IMMEDIATE TRANSACTION;")

        do {
            let stamp = Int64(Date().timeIntervalSince1970)
            let libName = rootURL.lastPathComponent.isEmpty ? rootURL.path : rootURL.lastPathComponent

            var libStmt: OpaquePointer?
            guard sqlite3_prepare_v2(conn, "INSERT INTO libraries(path,name,added_at) VALUES(?1,?2,?3) ON CONFLICT(path) DO UPDATE SET name=excluded.name", -1, &libStmt, nil) == SQLITE_OK else {
                throw NSError(domain: "LingsScan", code: 4, userInfo: [NSLocalizedDescriptionKey: "Failed to prepare library upsert"])
            }
            defer { sqlite3_finalize(libStmt) }
            sqlite3_bind_text(libStmt, 1, rootURL.path, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(libStmt, 2, libName, -1, SQLITE_TRANSIENT)
            sqlite3_bind_int64(libStmt, 3, stamp)
            guard sqlite3_step(libStmt) == SQLITE_DONE else {
                throw NSError(domain: "LingsScan", code: 5, userInfo: [NSLocalizedDescriptionKey: "Failed to insert library"])
            }

            var idStmt: OpaquePointer?
            guard sqlite3_prepare_v2(conn, "SELECT id FROM libraries WHERE path=?1", -1, &idStmt, nil) == SQLITE_OK else {
                throw NSError(domain: "LingsScan", code: 6, userInfo: [NSLocalizedDescriptionKey: "Failed to query library id"])
            }
            defer { sqlite3_finalize(idStmt) }
            sqlite3_bind_text(idStmt, 1, rootURL.path, -1, SQLITE_TRANSIENT)
            guard sqlite3_step(idStmt) == SQLITE_ROW else {
                throw NSError(domain: "LingsScan", code: 7, userInfo: [NSLocalizedDescriptionKey: "Library id missing"])
            }
            let libId = sqlite3_column_int64(idStmt, 0)

            let upsertSQL = """
                INSERT INTO audio(
                    path, name, ext, library_id, description, duration,
                    artist, album, genre, year, tags, scanned_at,
                    cat_id, category, sub_category, user_category, vendor_category,
                    fx_name, creator_id, source_id, user_data, ucs_library
                ) VALUES(?1,?2,?3,?4,?5,?6,?7,?8,?9,?10,?11,?12,?13,?14,?15,?16,?17,?18,?19,?20,?21,?22)
                ON CONFLICT(path) DO UPDATE SET
                    name=excluded.name, ext=excluded.ext, library_id=excluded.library_id,
                    description=excluded.description, duration=excluded.duration,
                    artist=excluded.artist, album=excluded.album, genre=excluded.genre,
                    year=excluded.year, tags=excluded.tags, scanned_at=excluded.scanned_at,
                    cat_id=excluded.cat_id, category=excluded.category,
                    sub_category=excluded.sub_category, user_category=excluded.user_category,
                    vendor_category=excluded.vendor_category, fx_name=excluded.fx_name,
                    creator_id=excluded.creator_id, source_id=excluded.source_id,
                    user_data=excluded.user_data, ucs_library=excluded.ucs_library
            """
            var audioStmt: OpaquePointer?
            guard sqlite3_prepare_v2(conn, upsertSQL, -1, &audioStmt, nil) == SQLITE_OK else {
                throw NSError(domain: "LingsScan", code: 8, userInfo: [NSLocalizedDescriptionKey: "Failed to prepare audio upsert"])
            }
            defer { sqlite3_finalize(audioStmt) }

            for (idx, fileURL) in files.enumerated() {
                if isCancelled() {
                    try? scanExec("ROLLBACK;")
                    return (false, 0)
                }
                autoreleasepool {
                    let ext = fileURL.pathExtension.lowercased()
                    let name = fileURL.lastPathComponent
                    let gen = AudioMetadata.readGeneric(url: fileURL)
                    let ucs = AudioMetadata.readUcs(url: fileURL)

                    sqlite3_reset(audioStmt)
                    sqlite3_bind_text(audioStmt, 1, fileURL.path, -1, SQLITE_TRANSIENT)
                    sqlite3_bind_text(audioStmt, 2, name, -1, SQLITE_TRANSIENT)
                    sqlite3_bind_text(audioStmt, 3, ext, -1, SQLITE_TRANSIENT)
                    sqlite3_bind_int64(audioStmt, 4, libId)
                    sqlite3_bind_text(audioStmt, 5, gen.description, -1, SQLITE_TRANSIENT)
                    sqlite3_bind_double(audioStmt, 6, gen.duration)
                    sqlite3_bind_text(audioStmt, 7, gen.artist, -1, SQLITE_TRANSIENT)
                    sqlite3_bind_text(audioStmt, 8, gen.album, -1, SQLITE_TRANSIENT)
                    sqlite3_bind_text(audioStmt, 9, gen.genre, -1, SQLITE_TRANSIENT)
                    sqlite3_bind_text(audioStmt, 10, gen.year, -1, SQLITE_TRANSIENT)
                    sqlite3_bind_text(audioStmt, 11, gen.tags, -1, SQLITE_TRANSIENT)
                    sqlite3_bind_int64(audioStmt, 12, stamp)
                    sqlite3_bind_text(audioStmt, 13, ucs.catId, -1, SQLITE_TRANSIENT)
                    sqlite3_bind_text(audioStmt, 14, ucs.category, -1, SQLITE_TRANSIENT)
                    sqlite3_bind_text(audioStmt, 15, ucs.subCategory, -1, SQLITE_TRANSIENT)
                    sqlite3_bind_text(audioStmt, 16, ucs.userCategory, -1, SQLITE_TRANSIENT)
                    sqlite3_bind_text(audioStmt, 17, ucs.vendorCategory, -1, SQLITE_TRANSIENT)
                    sqlite3_bind_text(audioStmt, 18, ucs.fxName, -1, SQLITE_TRANSIENT)
                    sqlite3_bind_text(audioStmt, 19, ucs.creatorId, -1, SQLITE_TRANSIENT)
                    sqlite3_bind_text(audioStmt, 20, ucs.sourceId, -1, SQLITE_TRANSIENT)
                    sqlite3_bind_text(audioStmt, 21, ucs.userData, -1, SQLITE_TRANSIENT)
                    sqlite3_bind_text(audioStmt, 22, ucs.ucsLibrary, -1, SQLITE_TRANSIENT)
                    _ = sqlite3_step(audioStmt)
                }

                let now = CFAbsoluteTimeGetCurrent()
                if now - lastTick >= 0.08 || idx == files.count - 1 {
                    lastTick = now
                    onProgress(.scanning, idx + 1, files.count, fileURL.path)
                }
            }

            if isCancelled() {
                try? scanExec("ROLLBACK;")
                return (false, 0)
            }

            var delStmt: OpaquePointer?
            if sqlite3_prepare_v2(conn, "DELETE FROM audio WHERE library_id=?1 AND scanned_at<?2", -1, &delStmt, nil) == SQLITE_OK {
                defer { sqlite3_finalize(delStmt) }
                sqlite3_bind_int64(delStmt, 1, libId)
                sqlite3_bind_int64(delStmt, 2, stamp)
                _ = sqlite3_step(delStmt)
            }

            try scanExec("COMMIT;")
            return (true, files.count)
        } catch {
            try? scanExec("ROLLBACK;")
            throw error
        }
    }

    func copyFiles(items: [AudioItem], to destinationDir: URL) -> CopyResult {
        var result = CopyResult()
        var lines = ["Lings copy log\nDestination: \(destinationDir.path)\n"]
        let fm = FileManager.default
        var destErr: Error?
        do {
            try fm.createDirectory(at: destinationDir, withIntermediateDirectories: true)
        } catch {
            destErr = error
        }

        for item in items {
            let src = URL(fileURLWithPath: item.path)
            let name = src.lastPathComponent
            guard !name.isEmpty else {
                result.failed += 1
                result.otherErrors += 1
                lines.append("[OTHER ERROR] \(item.path): invalid file name")
                continue
            }
            let target = destinationDir.appendingPathComponent(name)
            if let err = destErr {
                result.failed += 1
                result.ioErrors += 1
                lines.append("[I/O ERROR] \(target.path): \(err.localizedDescription)")
                continue
            }
            if fm.fileExists(atPath: target.path) {
                result.failed += 1
                result.duplicates += 1
                lines.append("[DUPLICATE] \(target.path)")
                continue
            }
            do {
                try fm.copyItem(at: src, to: target)
                result.success += 1
                lines.append("[OK] \(src.path) -> \(target.path)")
            } catch {
                result.failed += 1
                result.ioErrors += 1
                lines.append("[I/O ERROR] \(src.path) -> \(target.path): \(error.localizedDescription)")
            }
        }

        let logURL = FileManager.default.temporaryDirectory.appendingPathComponent("lings-copy-\(ProcessInfo.processInfo.processIdentifier)-\(UUID().uuidString).log")
        try? lines.joined(separator: "\n").write(to: logURL, atomically: true, encoding: .utf8)
        result.logPath = logURL.path
        return result
    }

    static func takeCopyLog(path: String) -> String? {
        guard !path.isEmpty else { return nil }
        let url = URL(fileURLWithPath: path)
        guard let content = try? String(contentsOf: url, encoding: .utf8) else { return nil }
        try? FileManager.default.removeItem(at: url)
        return content
    }
}
