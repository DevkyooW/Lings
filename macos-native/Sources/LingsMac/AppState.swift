import SwiftUI
import AppKit
import Combine

final class AtomicFlag: @unchecked Sendable {
    private let lock = NSLock()
    private var value = false

    func set(_ newValue: Bool) {
        lock.lock()
        value = newValue
        lock.unlock()
    }

    func get() -> Bool {
        lock.lock()
        let v = value
        lock.unlock()
        return v
    }
}

@MainActor
final class AppState: ObservableObject {
    @Published var lang: AppLang {
        didSet { UserDefaults.standard.set(lang.rawValue, forKey: "lings.lang") }
    }
    @Published var currentView: NavView = .all
    @Published var selectedLibraryId: Int64? = nil
    @Published var searchText: String = ""
    @Published var sortKey: SortKey = .name
    @Published var sortAsc: Bool = true
    @Published var density: RowDensity = .comfortable

    @Published var items: [AudioItem] = []
    @Published var libraries: [LibraryItem] = []
    @Published var allCount: Int = 0

    @Published var selectedIds: Set<Int64> = []
    @Published var lastSelectedId: Int64? = nil

    @Published var workFolder: String {
        didSet { UserDefaults.standard.set(workFolder, forKey: "lings.workFolder") }
    }
    @Published var scanLocked: Bool {
        didSet { UserDefaults.standard.set(scanLocked, forKey: "lings.scanLocked") }
    }

    @Published var scanStatus = ScanStatus()
    @Published var toastMessage: String? = nil

    @Published var editingItem: AudioItem? = nil
    @Published var copyResult: CopyResult? = nil
    @Published var showSettings: Bool = false
    @Published var showAbout: Bool = false

    let player = AudioPlayerEngine()
    private var db: LingsDatabase?
    private let scanCancelFlag = AtomicFlag()
    private var toastTask: Task<Void, Never>?
    private var cancellables = Set<AnyCancellable>()

    var l10n: L10n { L10n(lang: lang) }

    var filteredItems: [AudioItem] {
        let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let matched: [AudioItem]
        if q.isEmpty {
            matched = items
        } else {
            matched = items.filter { item in
                item.name.lowercased().contains(q)
                    || item.description.lowercased().contains(q)
                    || item.tags.lowercased().contains(q)
                    || item.library.lowercased().contains(q)
                    || item.ucs.catId.lowercased().contains(q)
                    || item.ucs.category.lowercased().contains(q)
                    || item.ucs.subCategory.lowercased().contains(q)
                    || item.ucs.userCategory.lowercased().contains(q)
                    || item.ucs.vendorCategory.lowercased().contains(q)
                    || item.ucs.fxName.lowercased().contains(q)
                    || item.ucs.creatorId.lowercased().contains(q)
                    || item.ucs.sourceId.lowercased().contains(q)
                    || item.ucs.userData.lowercased().contains(q)
                    || item.ucs.ucsLibrary.lowercased().contains(q)
            }
        }
        return matched.sorted { a, b in
            let asc: Bool
            switch sortKey {
            case .name:
                asc = a.displayTitle.localizedStandardCompare(b.displayTitle) == .orderedAscending
            case .ext:
                asc = a.ext.localizedCompare(b.ext) == .orderedAscending
            case .catId:
                let lhs = a.ucs.catId.isEmpty ? a.library : a.ucs.catId
                let rhs = b.ucs.catId.isEmpty ? b.library : b.ucs.catId
                asc = lhs.localizedStandardCompare(rhs) == .orderedAscending
            case .description:
                asc = a.descriptionSummary.localizedStandardCompare(b.descriptionSummary) == .orderedAscending
            case .duration:
                asc = a.duration < b.duration
            case .rating:
                asc = a.rating < b.rating
            }
            return sortAsc ? asc : !asc
        }
    }

    init() {
        let savedLang = UserDefaults.standard.string(forKey: "lings.lang")
        self.lang = AppLang(rawValue: savedLang ?? "zh") ?? .zh
        self.workFolder = UserDefaults.standard.string(forKey: "lings.workFolder") ?? ""
        self.scanLocked = UserDefaults.standard.bool(forKey: "lings.scanLocked")

        do {
            self.db = try LingsDatabase()
        } catch {
            self.toastMessage = "DB Error: \(error.localizedDescription)"
        }

        // Forward player objectWillChange so transport UI stays synced
        player.objectWillChange
            .sink { [weak self] _ in self?.objectWillChange.send() }
            .store(in: &cancellables)

        player.onTrackEnded = { [weak self] in
            self?.playNextTrack()
        }

        reload()
    }

    var dbPathDisplay: String {
        db?.dbURL.path ?? "—"
    }

    func toggleLang() {
        lang = (lang == .zh) ? .en : .zh
    }

    func selectView(_ view: NavView) {
        currentView = view
        selectedLibraryId = nil
        selectedIds.removeAll()
        reload()
    }

    func selectLibrary(_ lib: LibraryItem) {
        if selectedLibraryId == lib.id {
            selectedLibraryId = nil
        } else {
            currentView = .all
            selectedLibraryId = lib.id
        }
        selectedIds.removeAll()
        reload()
    }

    func toggleSort(_ key: SortKey) {
        if sortKey == key {
            sortAsc.toggle()
        } else {
            sortKey = key
            sortAsc = true
        }
    }

    func reload() {
        guard let db = db else { return }
        do {
            libraries = try db.listLibraries()
            items = try db.listAudio(view: currentView, libraryId: selectedLibraryId)
            allCount = db.totalAudioCount()
        } catch {
            showToast(error.localizedDescription)
        }
    }

    func showToast(_ message: String) {
        toastMessage = message
        toastTask?.cancel()
        toastTask = Task {
            try? await Task.sleep(nanoseconds: 2_600_000_000)
            if !Task.isCancelled {
                toastMessage = nil
            }
        }
    }

    // MARK: - Folder Pickers

    func pickAndAddLibrary() {
        let panel = NSOpenPanel()
        panel.title = l10n.addLibrary
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        if let firstValid = libraries.first(where: { $0.exists }) {
            panel.directoryURL = URL(fileURLWithPath: firstValid.path)
        }
        if panel.runModal() == .OK, let url = panel.url {
            startScan(urls: [url])
        }
    }

    func pickWorkFolder() {
        let panel = NSOpenPanel()
        panel.title = l10n.chooseWork
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        if !workFolder.isEmpty {
            panel.directoryURL = URL(fileURLWithPath: workFolder)
        } else if let firstValid = libraries.first(where: { $0.exists }) {
            panel.directoryURL = URL(fileURLWithPath: firstValid.path)
        }
        if panel.runModal() == .OK, let url = panel.url {
            workFolder = url.path
        }
    }

    // MARK: - Scanning

    func rescanAll() {
        if libraries.isEmpty {
            pickAndAddLibrary()
            return
        }
        let urls = libraries.map { URL(fileURLWithPath: $0.path) }
        startScan(urls: urls)
    }

    func scanSingleLibrary(_ lib: LibraryItem) {
        startScan(urls: [URL(fileURLWithPath: lib.path)])
    }

    func startScan(urls: [URL]) {
        guard !scanStatus.running, let db = db else { return }
        scanCancelFlag.set(false)
        scanStatus = ScanStatus(running: true, phase: .counting, current: 0, total: 0, path: urls.first?.path ?? "", message: "")

        let cancelFlag = scanCancelFlag
        Task.detached(priority: .userInitiated) { [weak self] in
            var totalScanned = 0
            var wasCancelled = false
            var errorMessage: String?

            for url in urls {
                if cancelFlag.get() {
                    wasCancelled = true
                    break
                }
                do {
                    let result = try db.scanFolder(
                        rootURL: url,
                        isCancelled: { cancelFlag.get() },
                        onProgress: { phase, current, total, path in
                            Task { @MainActor [weak self] in
                                guard let self = self else { return }
                                self.scanStatus.phase = phase
                                self.scanStatus.current = current
                                self.scanStatus.total = total
                                self.scanStatus.path = path
                            }
                        }
                    )
                    if !result.completed {
                        wasCancelled = true
                        break
                    }
                    totalScanned += result.count
                } catch {
                    errorMessage = error.localizedDescription
                    break
                }
            }

            let finalCount = totalScanned
            let finalCancelled = wasCancelled
            let finalError = errorMessage
            await MainActor.run { [weak self] in
                guard let self = self else { return }
                self.scanStatus.running = false
                if let err = finalError {
                    self.scanStatus.phase = .error
                    self.showToast("\(self.l10n.scanError): \(err)")
                } else if finalCancelled {
                    self.scanStatus.phase = .cancelled
                    self.showToast(self.l10n.tr("扫描已取消，当前目录未改变", "Scan cancelled; database unchanged"))
                } else {
                    self.scanStatus.phase = .completed
                    self.reload()
                    self.showToast("\(self.l10n.scanDone): \(finalCount) \(self.l10n.files)")
                }
            }
        }
    }

    func cancelScan() {
        guard scanStatus.running else { return }
        scanCancelFlag.set(true)
    }

    // MARK: - Playback

    func playItem(_ item: AudioItem) {
        guard item.pathExists else {
            showToast(l10n.tr("文件不存在", "File does not exist"))
            return
        }
        player.play(item: item)
    }

    func togglePlayFromSpacebar() {
        let targetId: Int64?
        if let last = lastSelectedId, selectedIds.contains(last) {
            targetId = last
        } else if selectedIds.count == 1 {
            targetId = selectedIds.first
        } else {
            targetId = player.activeItemId
        }
        if let id = targetId, let item = items.first(where: { $0.id == id }) {
            playItem(item)
        } else {
            player.togglePlay(fallbackItem: filteredItems.first(where: { $0.pathExists }))
        }
    }

    private func playNextTrack() {
        guard let currentId = player.activeItemId else { return }
        let list = filteredItems
        if let idx = list.firstIndex(where: { $0.id == currentId }), idx + 1 < list.count {
            let next = list[idx + 1]
            if next.pathExists {
                player.play(item: next)
            }
        }
    }

    // MARK: - Selection & Mutations

    func toggleSelectAll() {
        let list = filteredItems
        if selectedIds.count == list.count && !list.isEmpty {
            selectedIds.removeAll()
        } else {
            selectedIds = Set(list.map(\.id))
        }
    }

    func editSelected() {
        let targetId = lastSelectedId.flatMap { selectedIds.contains($0) ? $0 : nil } ?? selectedIds.first
        guard let id = targetId, let item = items.first(where: { $0.id == id }) else { return }
        editingItem = item
    }

    func saveMetadata(item: AudioItem, description: String, rating: Double, tags: String, ucs: UcsMeta) {
        guard let db = db else { return }
        do {
            try db.updateMetadata(id: item.id, path: item.path, description: description, rating: rating, tags: tags, ucs: ucs)
            editingItem = nil
            reload()
            showToast(l10n.save)
        } catch {
            showToast(error.localizedDescription)
        }
    }

    func setPlaylist(_ ids: [Int64], value: Bool) {
        guard let db = db, !ids.isEmpty else { return }
        do {
            try db.setPlaylist(ids: ids, value: value)
            if currentView == .playlist {
                reload()
            } else {
                reload()
                showToast(value ? l10n.addPlaylist : l10n.removePlaylist)
            }
        } catch {
            showToast(error.localizedDescription)
        }
    }

    func setFavorite(_ ids: [Int64], value: Bool) {
        guard let db = db, !ids.isEmpty else { return }
        do {
            try db.setFavorite(ids: ids, value: value)
            reload()
            showToast(value ? l10n.addFavorite : l10n.removeFavorite)
        } catch {
            showToast(error.localizedDescription)
        }
    }

    func revealInFinder(_ item: AudioItem) {
        let url = URL(fileURLWithPath: item.path)
        NSWorkspace.shared.activateFileViewerSelecting([url])
    }

    func revealLibraryInFinder(_ lib: LibraryItem) {
        let url = URL(fileURLWithPath: lib.path)
        NSWorkspace.shared.activateFileViewerSelecting([url])
    }

    func removeSelectedFromIndex(_ ids: [Int64]) {
        guard let db = db, !ids.isEmpty else { return }
        let alert = NSAlert()
        alert.messageText = l10n.delete
        alert.informativeText = l10n.tr("仅从索引移除选中项目？原文件不会删除。", "Remove selected items from the index? Original files stay untouched.")
        alert.alertStyle = .warning
        alert.addButton(withTitle: l10n.tr("移除", "Remove"))
        alert.addButton(withTitle: l10n.cancel)
        guard alert.runModal() == .alertFirstButtonReturn else { return }

        do {
            try db.removeFromIndex(ids: ids)
            selectedIds.subtract(ids)
            reload()
        } catch {
            showToast(error.localizedDescription)
        }
    }

    func removeLibrary(_ lib: LibraryItem) {
        guard let db = db else { return }
        let alert = NSAlert()
        alert.messageText = l10n.tr("删除目录登记", "Remove library")
        alert.informativeText = l10n.tr(
            "确认删除目录“\(lib.name)”的登记及其数据库记录？\n实际文件不会被删除。",
            "Remove “\(lib.name)” and its database records?\nFiles on disk will not be deleted."
        )
        alert.alertStyle = .warning
        alert.addButton(withTitle: l10n.tr("删除", "Remove"))
        alert.addButton(withTitle: l10n.cancel)
        guard alert.runModal() == .alertFirstButtonReturn else { return }

        do {
            try db.removeLibrary(id: lib.id)
            if selectedLibraryId == lib.id { selectedLibraryId = nil }
            selectedIds.removeAll()
            reload()
            showToast(l10n.tr("目录登记已删除", "Library removed"))
        } catch {
            showToast(error.localizedDescription)
        }
    }

    func copySelectedToWorkFolder(_ idsOverride: [Int64]? = nil) {
        guard !workFolder.isEmpty else {
            showToast(l10n.noneWork)
            return
        }
        guard let db = db else { return }
        let targetIds = idsOverride ?? Array(selectedIds)
        let toCopy = items.filter { targetIds.contains($0.id) }
        guard !toCopy.isEmpty else { return }
        let dest = URL(fileURLWithPath: workFolder)
        let result = db.copyFiles(items: toCopy, to: dest)
        copyResult = result
    }

    func exportDatabase() {
        guard let db = db else { return }
        let panel = NSSavePanel()
        panel.title = l10n.tr("导出数据库", "Export database")
        let df = DateFormatter()
        df.dateFormat = "yyyy-MM-dd"
        panel.nameFieldStringValue = "Lings-backup-\(df.string(from: Date())).db"
        if panel.runModal() == .OK, let url = panel.url {
            do {
                try db.exportDatabase(to: url)
                showToast(l10n.tr("数据库已导出", "Database exported"))
            } catch {
                showToast(error.localizedDescription)
            }
        }
    }

    func clearAllScanResults() {
        guard let db = db else { return }
        guard !scanStatus.running else {
            showToast(l10n.tr("扫描进行中，无法清除", "Cannot clear while scanning"))
            return
        }
        let alert = NSAlert()
        alert.messageText = l10n.tr("清除扫描结果", "Clear scan results")
        alert.informativeText = l10n.tr(
            "确定清除所有扫描结果吗？\n\n这会删除全部目录登记、曲目索引、播放列表及数据库中的元数据，但不会删除任何实际文件。此操作无法撤销。",
            "Clear all scan results?\n\nThis removes every library registration, track index, playlist, and database metadata. Files on disk will not be deleted. This cannot be undone."
        )
        alert.alertStyle = .critical
        alert.addButton(withTitle: l10n.tr("清除", "Clear"))
        alert.addButton(withTitle: l10n.cancel)
        guard alert.runModal() == .alertFirstButtonReturn else { return }

        do {
            try db.clearScanResults()
            player.stop()
            selectedIds.removeAll()
            lastSelectedId = nil
            selectedLibraryId = nil
            showSettings = false
            reload()
            showToast(l10n.tr("所有扫描结果已清除", "All scan results cleared"))
        } catch {
            showToast(error.localizedDescription)
        }
    }
}
