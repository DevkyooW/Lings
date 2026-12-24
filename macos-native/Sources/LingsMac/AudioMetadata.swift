import Foundation
import AudioToolbox
import AVFoundation

enum AudioMetadata {
    static let supportedExtensions: Set<String> = [
        "wav", "wave", "mp3", "flac", "ogg", "oga", "opus",
        "m4a", "mp4", "aac", "aiff", "aif", "aifc", "wma",
        "ape", "wv", "caf", "ac3", "amr", "mid", "midi"
    ]

    struct GenericInfo {
        var duration: Double = 0
        var description: String = ""
        var artist: String = ""
        var album: String = ""
        var genre: String = ""
        var year: String = ""
        var tags: String = ""
    }

    /// Reads duration and basic tags using low-memory CoreAudio C API (AudioToolbox).
    static func readGeneric(url: URL) -> GenericInfo {
        var info = GenericInfo()
        var audioFile: AudioFileID?
        let status = AudioFileOpenURL(url as CFURL, .readPermission, 0, &audioFile)
        guard status == noErr, let file = audioFile else {
            return info
        }
        defer { AudioFileClose(file) }

        var duration: Float64 = 0
        var propSize = UInt32(MemoryLayout<Float64>.size)
        if AudioFileGetProperty(file, kAudioFilePropertyEstimatedDuration, &propSize, &duration) == noErr,
           duration.isFinite, duration >= 0 {
            info.duration = duration
        }

        var dictRef: Unmanaged<CFDictionary>?
        var dictSize = UInt32(MemoryLayout<Unmanaged<CFDictionary>?>.size)
        if AudioFileGetProperty(file, kAudioFilePropertyInfoDictionary, &dictSize, &dictRef) == noErr,
           let dict = dictRef?.takeRetainedValue() as? [String: Any] {
            func str(_ key: String) -> String {
                (dict[key] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            }
            info.description = str(kAFInfoDictionary_Comments)
            if info.description.isEmpty {
                info.description = str("description")
            }
            info.artist = str(kAFInfoDictionary_Artist)
            info.album = str(kAFInfoDictionary_Album)
            info.genre = str(kAFInfoDictionary_Genre)
            info.year = str(kAFInfoDictionary_Year)
            info.tags = str("keywords")
        }

        return info
    }

    static func parseUcsFilename(url: URL) -> UcsMeta {
        let stem = url.deletingPathExtension().lastPathComponent
        var ucs = UcsMeta()
        if let idx = stem.firstIndex(of: "_") {
            ucs.catId = String(stem[..<idx])
            let rest = String(stem[stem.index(after: idx)...])
            let core = rest.split(separator: "_", maxSplits: 1, omittingEmptySubsequences: false).first.map(String.init) ?? rest
            if let dash = core.lastIndex(of: "-") {
                ucs.fxName = String(core[core.index(after: dash)...]).trimmingCharacters(in: .whitespacesAndNewlines)
            } else {
                ucs.fxName = core.trimmingCharacters(in: .whitespacesAndNewlines)
            }
        }
        return ucs
    }

    /// Streaming RIFF/WAVE iXML reader: seeks directly past `data` chunks without loading whole WAV into RAM.
    static func readRiffIXML(url: URL) -> String? {
        let ext = url.pathExtension.lowercased()
        guard ext == "wav" || ext == "wave" else { return nil }
        guard let handle = try? FileHandle(forReadingFrom: url) else { return nil }
        defer { try? handle.close() }

        guard let header = try? handle.read(upToCount: 12), header.count == 12 else { return nil }
        let riff = String(bytes: header[0..<4], encoding: .ascii)
        let wave = String(bytes: header[8..<12], encoding: .ascii)
        guard riff == "RIFF", wave == "WAVE" else { return nil }

        let fileSize = (try? handle.seekToEnd()) ?? 0
        var offset: UInt64 = 12
        try? handle.seek(toOffset: offset)

        while offset + 8 <= fileSize {
            guard let chunkHeader = try? handle.read(upToCount: 8), chunkHeader.count == 8 else { break }
            let chunkId = String(bytes: chunkHeader[0..<4], encoding: .ascii) ?? ""
            let size = UInt32(chunkHeader[4])
                | (UInt32(chunkHeader[5]) << 8)
                | (UInt32(chunkHeader[6]) << 16)
                | (UInt32(chunkHeader[7]) << 24)
            let chunkSize = UInt64(size)
            let dataEnd = offset + 8 + chunkSize
            if dataEnd > fileSize { break }

            if chunkId == "iXML" {
                // Guard against absurdly malformed iXML chunk (> 4 MB)
                guard chunkSize <= 4 * 1024 * 1024 else { return nil }
                guard let payload = try? handle.read(upToCount: Int(chunkSize)) else { return nil }
                let trimmed = payload.reversed().drop(while: { $0 == 0 }).reversed()
                return String(decoding: trimmed, as: UTF8.self)
            }

            let paddedNext = dataEnd + (chunkSize & 1)
            offset = paddedNext
            do {
                try handle.seek(toOffset: offset)
            } catch {
                break
            }
        }
        return nil
    }

    static func readUcs(url: URL) -> UcsMeta {
        var ucs = parseUcsFilename(url: url)
        guard let xml = readRiffIXML(url: url) else { return ucs }
        let values = parseXmlElements(xml)

        func apply(_ keyPath: WritableKeyPath<UcsMeta, String>, _ tag: String) {
            if let v = values[tag.lowercased()], !v.isEmpty {
                ucs[keyPath: keyPath] = v
            }
        }
        apply(\.catId, "cat_id")
        apply(\.category, "category")
        apply(\.subCategory, "sub_category")
        apply(\.userCategory, "user_category")
        apply(\.vendorCategory, "vendor_category")
        apply(\.fxName, "fx_name")
        apply(\.creatorId, "creator_id")
        apply(\.sourceId, "source_id")
        apply(\.userData, "user_data")
        apply(\.ucsLibrary, "library")
        return ucs
    }

    private final class SimpleXMLCollector: NSObject, XMLParserDelegate {
        var values: [String: String] = [:]
        private var currentElement: String = ""
        private var currentBuffer: String = ""

        func parser(_ parser: XMLParser, didStartElement elementName: String, namespaceURI: String?, qualifiedName qName: String?, attributes attributeDict: [String: String] = [:]) {
            currentElement = elementName.lowercased()
            currentBuffer = ""
        }

        func parser(_ parser: XMLParser, foundCharacters string: String) {
            currentBuffer += string
        }

        func parser(_ parser: XMLParser, didEndElement elementName: String, namespaceURI: String?, qualifiedName qName: String?) {
            let key = elementName.lowercased()
            let trimmed = currentBuffer.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty, values[key] == nil {
                values[key] = trimmed
            }
            currentElement = ""
            currentBuffer = ""
        }
    }

    private static func parseXmlElements(_ xml: String) -> [String: String] {
        guard let data = xml.data(using: .utf8) else { return [:] }
        let parser = XMLParser(data: data)
        let collector = SimpleXMLCollector()
        parser.delegate = collector
        parser.parse()
        return collector.values
    }

    private static func escapeXML(_ v: String) -> String {
        v.replacingOccurrences(of: "&", with: "&amp;")
            .replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;")
            .replacingOccurrences(of: "\"", with: "&quot;")
            .replacingOccurrences(of: "'", with: "&apos;")
    }

    private static func aswgXML(_ u: UcsMeta) -> String {
        "<ASWG><content_type>sfx</content_type>"
            + "<category>\(escapeXML(u.category))</category>"
            + "<sub_category>\(escapeXML(u.subCategory))</sub_category>"
            + "<cat_id>\(escapeXML(u.catId))</cat_id>"
            + "<user_category>\(escapeXML(u.userCategory))</user_category>"
            + "<vendor_category>\(escapeXML(u.vendorCategory))</vendor_category>"
            + "<fx_name>\(escapeXML(u.fxName))</fx_name>"
            + "<library>\(escapeXML(u.ucsLibrary))</library>"
            + "<creator_id>\(escapeXML(u.creatorId))</creator_id>"
            + "<source_id>\(escapeXML(u.sourceId))</source_id>"
            + "<user_data>\(escapeXML(u.userData))</user_data></ASWG>"
    }

    private static func mergeIXML(old: String?, ucs: UcsMeta) -> String {
        let aswg = aswgXML(ucs)
        guard let old = old, !old.isEmpty else {
            return "<?xml version=\"1.0\" encoding=\"UTF-8\"?><BWFXML>\(aswg)</BWFXML>"
        }
        let lower = old.lowercased()
        if let start = lower.range(of: "<aswg"),
           let end = lower.range(of: "</aswg>", range: start.lowerBound..<lower.endIndex) {
            return String(old[..<start.lowerBound]) + aswg + String(old[end.upperBound...])
        }
        if let close = lower.range(of: "</bwfxml>", options: .backwards) {
            return String(old[..<close.lowerBound]) + aswg + String(old[close.lowerBound...])
        }
        return "<BWFXML>\(aswg)</BWFXML>"
    }

    /// Safely updates or appends an iXML chunk in a RIFF/WAVE file, preserving all other chunks.
    static func writeIXML(url: URL, ucs: UcsMeta) throws {
        let ext = url.pathExtension.lowercased()
        guard ext == "wav" || ext == "wave" else { return }

        let data = try Data(contentsOf: url, options: .mappedIfSafe)
        guard data.count >= 12,
              String(bytes: data[0..<4], encoding: .ascii) == "RIFF",
              String(bytes: data[8..<12], encoding: .ascii) == "WAVE" else {
            return
        }

        let xml = mergeIXML(old: readRiffIXML(url: url), ucs: ucs)
        let xmlBytes = Data(xml.utf8)
        var chunk = Data(capacity: xmlBytes.count + 9)
        chunk.append(contentsOf: [0x69, 0x58, 0x4D, 0x4C]) // "iXML"
        var xmlLenLE = UInt32(xmlBytes.count).littleEndian
        withUnsafeBytes(of: &xmlLenLE) { chunk.append(contentsOf: $0) }
        chunk.append(xmlBytes)
        if xmlBytes.count % 2 == 1 {
            chunk.append(0)
        }

        var pos = 12
        var replaceRange: Range<Int>?
        while pos + 8 <= data.count {
            let size = Int(UInt32(data[pos + 4])
                | (UInt32(data[pos + 5]) << 8)
                | (UInt32(data[pos + 6]) << 16)
                | (UInt32(data[pos + 7]) << 24))
            let end = pos + 8 + size + (size & 1)
            if end > data.count { break }
            if data[pos] == 0x69, data[pos + 1] == 0x58, data[pos + 2] == 0x4D, data[pos + 3] == 0x4C {
                replaceRange = pos..<end
                break
            }
            pos = end
        }

        var output = Data(data)
        if let range = replaceRange {
            output.replaceSubrange(range, with: chunk)
        } else {
            output.append(chunk)
        }

        guard output.count <= Int(UInt32.max) else {
            throw NSError(domain: "Lings", code: 1, userInfo: [NSLocalizedDescriptionKey: "RF64 (>4GB) metadata writing is not supported"])
        }

        var riffSizeLE = UInt32(output.count - 8).littleEndian
        withUnsafeBytes(of: &riffSizeLE) { raw in
            output.replaceSubrange(4..<8, with: raw)
        }

        try output.write(to: url, options: .atomic)
    }
}
