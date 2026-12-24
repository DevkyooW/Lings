import Foundation

enum AppLang: String, CaseIterable {
    case zh
    case en
}

enum NavView: String, CaseIterable, Identifiable {
    case all
    case recent
    case playlist
    case favorites

    var id: String { rawValue }
}

enum SortKey: String {
    case name
    case ext
    case catId
    case description
    case duration
    case rating
}

enum RowDensity: String {
    case comfortable
    case compact
}

struct LibraryItem: Identifiable, Hashable {
    let id: Int64
    var path: String
    var name: String
    var exists: Bool
}

struct UcsMeta: Hashable {
    var catId: String = ""
    var category: String = ""
    var subCategory: String = ""
    var userCategory: String = ""
    var vendorCategory: String = ""
    var fxName: String = ""
    var creatorId: String = ""
    var sourceId: String = ""
    var userData: String = ""
    var ucsLibrary: String = ""
}

struct AudioItem: Identifiable, Hashable {
    let id: Int64
    var path: String
    var name: String
    var ext: String
    var libraryId: Int64
    var library: String
    var description: String
    var duration: Double
    var rating: Double
    var artist: String
    var album: String
    var genre: String
    var year: String
    var tags: String
    var scannedAt: Int64
    var playlist: Bool
    var favorite: Bool
    var ucs: UcsMeta
    var pathExists: Bool
    var libraryExists: Bool

    var displayTitle: String {
        ucs.fxName.isEmpty ? name : ucs.fxName
    }

    var descriptionSummary: String {
        let primary = description.isEmpty ? tags : description
        let parts = [ucs.subCategory, primary].filter { !$0.isEmpty }
        return parts.isEmpty ? "—" : parts.joined(separator: " · ")
    }
}

enum ScanPhase: String {
    case idle
    case counting
    case scanning
    case completed
    case cancelled
    case error
}

struct ScanStatus {
    var running: Bool = false
    var phase: ScanPhase = .idle
    var current: Int = 0
    var total: Int = 0
    var path: String = ""
    var message: String = ""
}

struct CopyResult: Identifiable {
    let id = UUID()
    var success: Int = 0
    var failed: Int = 0
    var duplicates: Int = 0
    var ioErrors: Int = 0
    var otherErrors: Int = 0
    var logPath: String = ""
}

struct L10n {
    let lang: AppLang

    func tr(_ zh: String, _ en: String) -> String {
        lang == .zh ? zh : en
    }

    var title: String { "LINGS" }
    var sysReady: String { "SYS:READY" }
    var langToggle: String { lang == .zh ? "EN" : "中" }
    var all: String { tr("全部音效", "All sounds") }
    var recent: String { tr("最近扫描", "Last scanned") }
    var playlist: String { tr("播放列表", "Playlist") }
    var favorites: String { tr("收藏", "Favorites") }
    var library: String { tr("音效库", "Libraries") }
    var addLibrary: String { tr("添加文件夹", "Add folder") }
    var rescan: String { tr("重新扫描", "Rescan") }
    var search: String { tr("搜索文件名、UCS分类、标签、描述…", "Search names, UCS categories, tags…") }
    var work: String { tr("工作目录", "Work folder") }
    var chooseWork: String { tr("选择目录", "Choose folder") }
    var copy: String { tr("复制到工作目录", "Copy to work folder") }
    var reveal: String { tr("在访达中显示", "Reveal in Finder") }
    var info: String { tr("编辑信息", "Edit info") }
    var addPlaylist: String { tr("加入播放列表", "Add to playlist") }
    var removePlaylist: String { tr("移出播放列表", "Remove from playlist") }
    var addFavorite: String { tr("加入收藏", "Add to favorites") }
    var removeFavorite: String { tr("取消收藏", "Remove from favorites") }
    var delete: String { tr("从索引移除", "Remove from index") }
    var auto: String { tr("自动连播", "Auto play") }
    var empty: String { tr("添加一个音效文件夹来开始", "Add a sound folder to begin") }
    var files: String { tr("个文件", "files") }
    var selected: String { tr("已选择", "selected") }
    var metadata: String { tr("UCS 元数据", "UCS Metadata") }
    var save: String { tr("保存", "Save") }
    var cancel: String { tr("取消", "Cancel") }
    var description: String { tr("描述", "Description") }
    var rating: String { tr("评分", "Rating") }
    var tags: String { tr("关键词", "Keywords") }
    var filename: String { tr("文件名", "File name") }
    var type: String { tr("格式", "Format") }
    var duration: String { tr("时长", "Duration") }
    var catIdCol: String { tr("CATID / 分类", "CATID / CATEGORY") }
    var scanDone: String { tr("扫描完成", "Scan complete") }
    var scanError: String { tr("扫描失败", "Scan failed") }
    var noneWork: String { tr("请先选择工作目录", "Choose a work folder first") }
    var about: String { tr("关于", "About") }
    var settings: String { tr("设置", "Settings") }
    var catId: String { "CatID" }
    var category: String { tr("分类", "Category") }
    var subCategory: String { tr("子分类", "SubCategory") }
    var userCategory: String { tr("用户分类", "UserCategory") }
    var vendorCategory: String { tr("厂商分类", "VendorCategory") }
    var fxName: String { tr("音效名称", "FXName") }
    var creatorId: String { "CreatorID" }
    var sourceId: String { "SourceID" }
    var userData: String { tr("用户数据", "UserData") }
    var ucsLibrary: String { tr("UCS 音效库", "UCS Library") }
}

func formatDuration(_ seconds: Double) -> String {
    guard seconds.isFinite && seconds >= 0 else { return "--:--" }
    let total = Int(seconds)
    let m = total / 60
    let s = total % 60
    return String(format: "%d:%02d", m, s)
}
