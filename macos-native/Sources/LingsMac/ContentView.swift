import SwiftUI
import UniformTypeIdentifiers

struct ContentView: View {
    @ObservedObject var state: AppState
    @Environment(\.colorScheme) private var colorScheme
    @FocusState private var searchFocused: Bool
    @State private var hoveredRowId: Int64? = nil
    @State private var isDropTargeted: Bool = false

    private var palette: RetroPalette {
        RetroPalette(isDark: colorScheme == .dark)
    }

    var body: some View {
        let p = palette
        let t = state.l10n
        let list = state.filteredItems

        ZStack {
            HStack(spacing: 0) {
                sidebar(p: p, t: t)
                    .frame(width: 244)

                DoubleDivider(color: p.brown, vertical: true)

                mainArea(p: p, t: t, list: list)
            }
            .background(p.paper)
            .overlay(
                Rectangle()
                    .stroke(p.brown, lineWidth: 4)
            )
            .overlay(
                Rectangle()
                    .inset(by: 4)
                    .stroke(p.isDark ? Color(hex: 0x72502F) : Color(hex: 0xD39A5D), lineWidth: 1.5)
                    .allowsHitTesting(false)
            )

            // Interaction lock overlay during scan (if enabled in Settings)
            if state.scanStatus.running && state.scanLocked {
                Color(hex: 0x29332D, alpha: 0.28)
                    .ignoresSafeArea()
                    .allowsHitTesting(true)
            }

            // Floating Scan Progress Panel
            if state.scanStatus.running {
                VStack {
                    scanPanel(p: p, t: t)
                        .padding(.top, 70)
                        .padding(.leading, 260)
                        .padding(.trailing, 18)
                    Spacer()
                }
                .transition(.opacity)
            }

            // Floating Toast
            if let toast = state.toastMessage {
                VStack {
                    Spacer()
                    Text(toast)
                        .font(RetroFonts.mono(11, weight: .semibold))
                        .foregroundColor(Color(hex: 0xF2EADF))
                        .padding(.horizontal, 16)
                        .padding(.vertical, 9)
                        .background(
                            ZStack {
                                Rectangle()
                                    .fill(Color(hex: 0x604936))
                                    .offset(x: 4, y: 4)
                                Rectangle()
                                    .fill(Color(hex: 0x30312C))
                                Rectangle()
                                    .stroke(Color(hex: 0xC29259), lineWidth: 2)
                            }
                        )
                        .padding(.bottom, 86)
                }
                .allowsHitTesting(false)
                .transition(.opacity)
            }

            // Drag & drop indicator
            if isDropTargeted {
                RoundedRectangle(cornerRadius: 4)
                    .stroke(p.signal, style: StrokeStyle(lineWidth: 3, dash: [8, 6]))
                    .background(p.signal.opacity(0.08))
                    .padding(10)
                    .allowsHitTesting(false)
            }
        }
        .frame(minWidth: 860, minHeight: 580)
        .onDrop(of: [.fileURL], isTargeted: $isDropTargeted) { providers in
            handleDrop(providers: providers)
        }
        .sheet(item: $state.editingItem) { item in
            MetadataEditorSheet(state: state, item: item, palette: p)
        }
        .sheet(isPresented: $state.showSettings) {
            SettingsSheet(state: state, palette: p)
        }
        .sheet(item: $state.copyResult) { result in
            CopyResultSheet(state: state, result: result, palette: p)
        }
        .sheet(isPresented: $state.showAbout) {
            AboutSheet(state: state, palette: p)
        }
        .onReceive(NotificationCenter.default.publisher(for: .lingsFocusSearch)) { _ in
            searchFocused = true
        }
    }

    // MARK: - Sidebar

    private func sidebar(p: RetroPalette, t: L10n) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            // Brand Header
            HStack(spacing: 10) {
                ZStack {
                    RoundedRectangle(cornerRadius: 2)
                        .fill(p.caramel)
                        .frame(width: 30, height: 26)
                        .offset(x: 3, y: 3)
                    RoundedRectangle(cornerRadius: 2)
                        .fill(p.isDark ? Color(hex: 0x302E27) : Color(hex: 0xF6ECDD))
                        .frame(width: 30, height: 26)
                        .overlay(RoundedRectangle(cornerRadius: 2).stroke(p.ink, lineWidth: 2))
                    Text("♫")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundColor(p.ink)
                }

                VStack(alignment: .leading, spacing: 1) {
                    Text(t.title)
                        .font(RetroFonts.mono(16, weight: .bold))
                        .foregroundColor(p.ink)
                    Text(t.sysReady)
                        .font(RetroFonts.mono(8, weight: .semibold))
                        .tracking(1.2)
                        .foregroundColor(Color(hex: 0x63736B))
                }

                Spacer()

                Button(t.langToggle) {
                    state.toggleLang()
                }
                .buttonStyle(RetroButtonStyle(palette: p, dark: true, compact: true, shadowColor: p.caramel))
            }
            .padding(.horizontal, 12)
            .padding(.top, 14)
            .padding(.bottom, 12)
            .overlay(Rectangle().frame(height: 2).foregroundColor(p.brown), alignment: .bottom)

            // Primary Navigation
            VStack(spacing: 3) {
                navButton(p: p, icon: "⌁", title: t.all, count: state.allCount, active: state.currentView == .all && state.selectedLibraryId == nil) {
                    state.selectView(.all)
                }
                navButton(p: p, icon: "◷", title: t.recent, count: nil, active: state.currentView == .recent && state.selectedLibraryId == nil) {
                    state.selectView(.recent)
                }
                navButton(p: p, icon: "☷", title: t.playlist, count: nil, active: state.currentView == .playlist && state.selectedLibraryId == nil) {
                    state.selectView(.playlist)
                }
                navButton(p: p, icon: "♡", title: t.favorites, count: nil, active: state.currentView == .favorites && state.selectedLibraryId == nil) {
                    state.selectView(.favorites)
                }
            }
            .padding(.horizontal, 10)
            .padding(.top, 10)

            // Libraries Section Header
            HStack {
                Text(t.library.uppercased())
                    .font(RetroFonts.mono(10, weight: .semibold))
                    .tracking(1.1)
                    .foregroundColor(p.sideTitle)
                Spacer()
                Button("+") {
                    state.pickAndAddLibrary()
                }
                .buttonStyle(.plain)
                .font(RetroFonts.mono(16, weight: .bold))
                .foregroundColor(p.ink)
                .help(t.addLibrary)
            }
            .padding(.horizontal, 14)
            .padding(.top, 18)
            .padding(.bottom, 6)
            .overlay(
                Rectangle()
                    .stroke(style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
                    .frame(height: 1)
                    .foregroundColor(p.line)
                    .padding(.horizontal, 12),
                alignment: .bottom
            )

            // Registered Libraries List
            ScrollView {
                LazyVStack(spacing: 4) {
                    ForEach(state.libraries) { lib in
                        libraryRow(lib: lib, p: p, t: t)
                    }
                }
                .padding(.horizontal, 10)
                .padding(.top, 8)
            }

            // Add Folder Dashed Button
            Button {
                state.pickAndAddLibrary()
            } label: {
                HStack(spacing: 6) {
                    Text("+")
                    Text(t.addLibrary)
                }
                .font(RetroFonts.mono(11, weight: .medium))
                .foregroundColor(p.addBtnText)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
                .background(p.addBtnBg)
                .overlay(
                    Rectangle()
                        .stroke(p.addBtnBorder, style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
                )
            }
            .buttonStyle(.plain)
            .padding(.horizontal, 10)
            .padding(.vertical, 8)

            // Work Folder & About Footer
            VStack(alignment: .leading, spacing: 8) {
                Text(t.work)
                    .font(RetroFonts.mono(10, weight: .semibold))
                    .foregroundColor(p.sideTitle)

                Text(state.workFolder.isEmpty ? t.chooseWork : state.workFolder)
                    .font(RetroFonts.mono(11))
                    .foregroundColor(p.ink)
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 6)
                    .background(p.workPathBg)
                    .overlay(Rectangle().stroke(p.line, lineWidth: 1))
                    .help(state.workFolder)

                Button {
                    state.pickWorkFolder()
                } label: {
                    HStack(spacing: 6) {
                        Text("⌂")
                        Text(t.chooseWork)
                    }
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(RetroButtonStyle(palette: p, dark: true, shadowColor: p.caramel))

                Button {
                    state.showAbout = true
                } label: {
                    HStack(spacing: 5) {
                        Text("ⓘ")
                        Text(t.about)
                    }
                    .font(RetroFonts.mono(10))
                    .foregroundColor(p.muted)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 5)
                    .overlay(Rectangle().stroke(p.line.opacity(0.7), lineWidth: 1))
                }
                .buttonStyle(.plain)
            }
            .padding(12)
            .overlay(Rectangle().frame(height: 2).foregroundColor(p.brown), alignment: .top)
        }
        .background(RetroGridBackground(baseColor: p.sidebar, lineColor: p.gridLine, step: 12))
    }

    private func navButton(p: RetroPalette, icon: String, title: String, count: Int?, active: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Text(icon)
                    .font(RetroFonts.mono(12))
                Text(title)
                    .font(RetroFonts.mono(12, weight: active ? .semibold : .regular))
                Spacer()
                if let count = count {
                    Text("\(count)")
                        .font(RetroFonts.mono(11, weight: .semibold))
                        .foregroundColor(active ? p.navActiveText : p.muted)
                }
            }
            .foregroundColor(active ? p.navActiveText : p.navText)
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .background(
                ZStack {
                    if active {
                        Rectangle()
                            .fill(p.navShadow)
                            .offset(x: 3, y: 3)
                        Rectangle()
                            .fill(p.navHoverBg)
                        Rectangle()
                            .stroke(p.navBorder, lineWidth: 1)
                        HStack {
                            Rectangle()
                                .fill(p.signal)
                                .frame(width: 4)
                            Spacer()
                        }
                    }
                }
            )
        }
        .buttonStyle(.plain)
    }

    private func libraryRow(lib: LibraryItem, p: RetroPalette, t: L10n) -> some View {
        let isSelected = state.selectedLibraryId == lib.id
        return Button {
            state.selectLibrary(lib)
        } label: {
            HStack(alignment: .center, spacing: 8) {
                Text("▰")
                    .font(.system(size: 10))
                    .foregroundColor(isSelected ? p.signal : p.muted)
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 4) {
                        Text(lib.name)
                            .font(RetroFonts.mono(11, weight: isSelected ? .bold : .medium))
                            .foregroundColor(isSelected ? p.navActiveText : p.ink)
                            .lineLimit(1)
                        if !lib.exists {
                            missingBadge(p: p, help: t.tr("文件夹不存在", "Folder does not exist"))
                        }
                    }
                    Text(lib.path)
                        .font(RetroFonts.mono(9))
                        .foregroundColor(p.subMuted)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 7)
            .background(isSelected ? p.navHoverBg : Color.clear)
            .overlay(
                Rectangle()
                    .stroke(isSelected ? p.navBorder : Color.clear, lineWidth: 1)
            )
            .opacity(lib.exists ? 1.0 : 0.5)
        }
        .buttonStyle(.plain)
        .help(lib.path)
        .contextMenu {
            Button("↻ \(t.tr("扫描此目录", "Scan this folder"))") {
                state.scanSingleLibrary(lib)
            }
            Button("⌕ \(t.reveal)") {
                state.revealLibraryInFinder(lib)
            }
            Divider()
            Button(role: .destructive) {
                state.removeLibrary(lib)
            } label: {
                Text("× \(t.tr("删除目录登记", "Remove library"))")
            }
        }
    }

    // MARK: - Main Area

    private func mainArea(p: RetroPalette, t: L10n, list: [AudioItem]) -> some View {
        VStack(spacing: 0) {
            // Top Header Toolbar
            HStack(spacing: 10) {
                // Retro Search Input
                HStack(spacing: 8) {
                    Text("⌕")
                        .font(.system(size: 15))
                        .foregroundColor(p.muted)
                    TextField(t.search, text: $state.searchText)
                        .textFieldStyle(.plain)
                        .font(RetroFonts.mono(12))
                        .foregroundColor(p.ink)
                        .focused($searchFocused)
                    if !state.searchText.isEmpty {
                        Button("×") { state.searchText = "" }
                            .buttonStyle(.plain)
                            .font(RetroFonts.mono(13, weight: .bold))
                            .foregroundColor(p.muted)
                    }
                }
                .padding(.horizontal, 10)
                .frame(height: 34)
                .frame(maxWidth: 540)
                .background(p.inputBg)
                .overlay(
                    Rectangle()
                        .stroke(searchFocused ? p.caramel : p.inputBorder, lineWidth: 1.8)
                )

                Spacer(minLength: 4)

                Button("⚙") {
                    state.showSettings = true
                }
                .buttonStyle(RetroButtonStyle(palette: p, compact: true))
                .help(t.settings)

                Button("↻ \(t.rescan)") {
                    state.rescanAll()
                }
                .buttonStyle(RetroButtonStyle(palette: p))

                Button("✎ \(t.info)") {
                    state.editSelected()
                }
                .buttonStyle(RetroButtonStyle(palette: p))
                .disabled(state.selectedIds.isEmpty)
                .opacity(state.selectedIds.isEmpty ? 0.45 : 1)

                Button("⇩ \(t.copy)") {
                    state.copySelectedToWorkFolder()
                }
                .buttonStyle(RetroButtonStyle(palette: p, primary: true))
                .disabled(state.selectedIds.isEmpty)
                .opacity(state.selectedIds.isEmpty ? 0.45 : 1)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .background(p.header)

            DoubleDivider(color: p.brown)

            // Status Sub-bar
            HStack(spacing: 8) {
                Circle()
                    .fill(p.oliveDot)
                    .frame(width: 7, height: 7)
                Text("\(list.count) \(t.files)" + (state.selectedIds.isEmpty ? "" : " · \(state.selectedIds.count) \(t.selected)"))
                    .font(RetroFonts.mono(11))
                    .foregroundColor(p.muted)

                if let libId = state.selectedLibraryId, let lib = state.libraries.first(where: { $0.id == libId }) {
                    Text("[\(lib.name)]")
                        .font(RetroFonts.mono(10, weight: .semibold))
                        .foregroundColor(p.signal)
                    Button("×") {
                        state.selectedLibraryId = nil
                        state.reload()
                    }
                    .buttonStyle(.plain)
                    .font(RetroFonts.mono(11, weight: .bold))
                    .foregroundColor(p.signal)
                }

                Spacer()

                HStack(spacing: 4) {
                    densityButton(icon: "▦", active: state.density == .comfortable, p: p) {
                        state.density = .comfortable
                    }
                    densityButton(icon: "☷", active: state.density == .compact, p: p) {
                        state.density = .compact
                    }
                }
            }
            .padding(.horizontal, 16)
            .frame(height: 32)
            .background(p.statusBar)
            .overlay(Rectangle().frame(height: 1).foregroundColor(p.line), alignment: .bottom)

            // Table Header
            tableHeader(p: p, t: t, list: list)

            // Virtualized Track List (NSTableView-backed List for ultra-low memory)
            ZStack {
                if list.isEmpty {
                    emptyState(p: p, t: t)
                } else {
                    List {
                        ForEach(Array(list.enumerated()), id: \.element.id) { index, item in
                            trackRow(item: item, index: index, p: p, t: t)
                                .listRowInsets(EdgeInsets(top: 0, leading: 0, bottom: 0, trailing: 0))
                                .listRowSeparator(.hidden)
                                .listRowBackground(Color.clear)
                        }
                    }
                    .listStyle(.plain)
                    .scrollContentBackground(.hidden)
                    .background(p.tableBg)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(p.tableBg)

            DoubleDivider(color: p.brown)

            // Bottom Transport Footer
            transportFooter(p: p, t: t)
        }
        .background(RetroGridBackground(baseColor: p.paper, lineColor: p.gridLine, step: 16))
    }

    private func densityButton(icon: String, active: Bool, p: RetroPalette, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(icon)
                .font(RetroFonts.mono(12))
                .foregroundColor(active ? p.signal : p.muted)
                .padding(.horizontal, 6)
                .padding(.vertical, 3)
                .background(active ? p.paper2 : Color.clear)
                .overlay(
                    Rectangle()
                        .frame(height: 2)
                        .foregroundColor(active ? p.signal : Color.clear),
                    alignment: .bottom
                )
        }
        .buttonStyle(.plain)
    }

    private func tableHeader(p: RetroPalette, t: L10n, list: [AudioItem]) -> some View {
        let allSelected = !list.isEmpty && state.selectedIds.count == list.count
        return HStack(spacing: 8) {
            RetroCheckbox(checked: allSelected, palette: p) {
                state.toggleSelectAll()
            }
            .frame(width: 28, alignment: .center)

            sortHeader(t.filename, key: .name, p: p)
                .frame(minWidth: 220, maxWidth: .infinity, alignment: .leading)

            sortHeader(t.type, key: .ext, p: p)
                .frame(width: 62, alignment: .leading)

            sortHeader(t.catIdCol, key: .catId, p: p)
                .frame(width: 130, alignment: .leading)

            sortHeader(t.description, key: .description, p: p)
                .frame(minWidth: 140, maxWidth: .infinity, alignment: .leading)

            sortHeader(t.duration, key: .duration, p: p)
                .frame(width: 66, alignment: .trailing)

            sortHeader(t.rating, key: .rating, p: p)
                .frame(width: 78, alignment: .trailing)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(p.tableHeader)
        .overlay(Rectangle().frame(height: 2).foregroundColor(p.line), alignment: .bottom)
    }

    private func sortHeader(_ title: String, key: SortKey, p: RetroPalette) -> some View {
        Button {
            state.toggleSort(key)
        } label: {
            HStack(spacing: 3) {
                Text(title.uppercased())
                    .font(RetroFonts.mono(10, weight: .bold))
                    .foregroundColor(p.tableHeaderInk)
                    .lineLimit(1)
                if state.sortKey == key {
                    Text(state.sortAsc ? "▲" : "▼")
                        .font(.system(size: 8))
                        .foregroundColor(p.signal)
                }
            }
        }
        .buttonStyle(.plain)
    }

    private func trackRow(item: AudioItem, index: Int, p: RetroPalette, t: L10n) -> some View {
        let isSelected = state.selectedIds.contains(item.id)
        let isActive = state.player.activeItemId == item.id
        let isPlayingThis = isActive && state.player.isPlaying
        let isHovered = hoveredRowId == item.id
        let isCompact = state.density == .compact

        let rowBg: Color = {
            if isSelected { return p.tableSelectedRow }
            if isHovered { return p.tableHoverRow }
            return index % 2 == 1 ? p.tableEvenRow : p.tableBg
        }()

        return HStack(spacing: 8) {
            RetroCheckbox(checked: isSelected, palette: p) {
                state.lastSelectedId = item.id
                if isSelected {
                    state.selectedIds.remove(item.id)
                } else {
                    state.selectedIds.insert(item.id)
                }
            }
            .frame(width: 28, alignment: .center)

            // File column: mini play button + title/path
            HStack(spacing: 9) {
                Button {
                    state.lastSelectedId = item.id
                    state.playItem(item)
                } label: {
                    ZStack {
                        RoundedRectangle(cornerRadius: 2)
                            .fill(Color(hex: 0xAD7847))
                            .frame(width: 24, height: 22)
                            .offset(x: 2, y: 2)
                        RoundedRectangle(cornerRadius: 2)
                            .fill(Color(hex: 0x393731))
                            .frame(width: 24, height: 22)
                            .overlay(RoundedRectangle(cornerRadius: 2).stroke(Color(hex: 0x322F2B), lineWidth: 1))
                        Text(isPlayingThis ? "■" : "▶")
                            .font(.system(size: 9))
                            .foregroundColor(Color(hex: 0xF1E8DA))
                    }
                }
                .buttonStyle(.plain)
                .disabled(!item.pathExists)
                .opacity(item.pathExists ? 1 : 0.4)

                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 4) {
                        Text(item.displayTitle)
                            .font(RetroFonts.mono(12, weight: .semibold))
                            .foregroundColor(isSelected ? p.tableSelectedInk : p.ink)
                            .lineLimit(1)
                        if !item.pathExists {
                            missingBadge(p: p, help: t.tr("文件不存在", "File does not exist"))
                        }
                    }
                    if !isCompact {
                        Text("\(item.name) · \(item.path)")
                            .font(RetroFonts.mono(10))
                            .foregroundColor(p.subMuted)
                            .lineLimit(1)
                            .truncationMode(.middle)
                    }
                }
            }
            .frame(minWidth: 220, maxWidth: .infinity, alignment: .leading)

            // Format badge
            HStack {
                Text(item.ext.uppercased())
                    .font(RetroFonts.mono(9, weight: .bold))
                    .foregroundColor(Color(hex: 0xF4EEE3))
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(p.formatBadgeBg)
                    .overlay(Rectangle().stroke(p.formatBadgeBorder, lineWidth: 1))
                Spacer(minLength: 0)
            }
            .frame(width: 62, alignment: .leading)

            // CATID / Category
            HStack(spacing: 5) {
                if !item.ucs.catId.isEmpty {
                    Text(item.ucs.catId)
                        .font(RetroFonts.mono(9, weight: .bold))
                        .foregroundColor(Color(hex: 0xF4EEE3))
                        .padding(.horizontal, 5)
                        .padding(.vertical, 2)
                        .background(p.ucsBadgeBg)
                    if !item.ucs.category.isEmpty {
                        Text(item.ucs.category)
                            .font(RetroFonts.mono(10))
                            .foregroundColor(p.muted)
                            .lineLimit(1)
                    }
                } else {
                    Text(item.library)
                        .font(RetroFonts.mono(11))
                        .foregroundColor(p.muted)
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
            }
            .frame(width: 130, alignment: .leading)

            // Description
            Text(item.descriptionSummary)
                .font(RetroFonts.mono(11))
                .foregroundColor(isSelected ? p.tableSelectedInk : p.muted)
                .lineLimit(1)
                .frame(minWidth: 140, maxWidth: .infinity, alignment: .leading)

            // Duration
            Text(formatDuration(item.duration))
                .font(RetroFonts.mono(11))
                .foregroundColor(isSelected ? p.tableSelectedInk : p.muted)
                .frame(width: 66, alignment: .trailing)

            // Rating & Favorite
            HStack(spacing: 4) {
                Button {
                    state.setFavorite([item.id], value: !item.favorite)
                } label: {
                    Text(item.favorite ? "♥" : "♡")
                        .font(.system(size: 11))
                        .foregroundColor(item.favorite ? p.signal : p.muted.opacity(0.6))
                }
                .buttonStyle(.plain)
                .help(item.favorite ? t.removeFavorite : t.addFavorite)

                Text("★")
                    .font(.system(size: 11))
                    .foregroundColor(p.star)
                Text(String(format: "%.1f", item.rating))
                    .font(RetroFonts.mono(11))
                    .foregroundColor(isSelected ? p.tableSelectedInk : p.muted)
            }
            .frame(width: 78, alignment: .trailing)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, isCompact ? 5 : 8)
        .background(rowBg)
        .overlay(
            Rectangle()
                .frame(height: isActive ? 2 : 1)
                .foregroundColor(isActive ? p.signal : p.rowBorder),
            alignment: .bottom
        )
        .opacity(item.pathExists ? 1.0 : 0.48)
        .contentShape(Rectangle())
        .onHover { hovering in
            if hovering {
                hoveredRowId = item.id
            } else if hoveredRowId == item.id {
                hoveredRowId = nil
            }
        }
        .onTapGesture(count: 2) {
            state.lastSelectedId = item.id
            state.selectedIds = [item.id]
            state.playItem(item)
        }
        .onTapGesture(count: 1) {
            state.lastSelectedId = item.id
            if NSEvent.modifierFlags.contains(.command) {
                if isSelected { state.selectedIds.remove(item.id) }
                else { state.selectedIds.insert(item.id) }
            } else {
                state.selectedIds = [item.id]
            }
        }
        .contextMenu {
            let ids = isSelected ? Array(state.selectedIds) : [item.id]
            Button("✎ \(t.info)") {
                state.selectedIds = [item.id]
                state.lastSelectedId = item.id
                state.editingItem = item
            }
            Button("⌕ \(t.reveal)") {
                state.revealInFinder(item)
            }
            Button("⇩ \(t.copy)") {
                state.copySelectedToWorkFolder(ids)
            }
            Divider()
            Button(item.favorite ? "♡ \(t.removeFavorite)" : "♥ \(t.addFavorite)") {
                state.setFavorite(ids, value: !item.favorite)
            }
            Button("＋ \(t.addPlaylist)") {
                state.setPlaylist(ids, value: true)
            }
            Button("− \(t.removePlaylist)") {
                state.setPlaylist(ids, value: false)
            }
            Divider()
            Button(role: .destructive) {
                state.removeSelectedFromIndex(ids)
            } label: {
                Text("× \(t.delete)")
            }
        }
    }

    private func emptyState(p: RetroPalette, t: L10n) -> some View {
        VStack(spacing: 12) {
            Text("♫")
                .font(.system(size: 42))
                .foregroundColor(p.signal)
            Text(t.empty)
                .font(RetroFonts.mono(14, weight: .medium))
                .foregroundColor(p.muted)
            Button("＋ \(t.addLibrary)") {
                state.pickAndAddLibrary()
            }
            .buttonStyle(RetroButtonStyle(palette: p, primary: true))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - Transport Footer

    private func transportFooter(p: RetroPalette, t: L10n) -> some View {
        HStack(spacing: 14) {
            // Big Square Play/Pause Button
            Button {
                state.player.togglePlay(fallbackItem: state.filteredItems.first(where: { $0.pathExists }))
            } label: {
                ZStack {
                    RoundedRectangle(cornerRadius: 2)
                        .fill(p.caramel)
                        .frame(width: 40, height: 36)
                        .offset(x: 4, y: 4)
                    RoundedRectangle(cornerRadius: 2)
                        .fill(Color(hex: 0x302F2A))
                        .frame(width: 40, height: 36)
                        .overlay(RoundedRectangle(cornerRadius: 2).stroke(Color(hex: 0x191815), lineWidth: 2))
                    Text(state.player.isPlaying ? "❚❚" : "▶")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(Color(hex: 0xF3EBDF))
                }
            }
            .buttonStyle(.plain)

            // Now Playing Info
            VStack(alignment: .leading, spacing: 2) {
                Text(state.player.activeName)
                    .font(RetroFonts.mono(12, weight: .bold))
                    .foregroundColor(p.ink)
                    .lineLimit(1)
                Text(state.player.activeMeta)
                    .font(RetroFonts.mono(10))
                    .foregroundColor(p.muted)
                    .lineLimit(1)
            }
            .frame(width: 170, alignment: .leading)

            // Progress Scrubber
            Text(formatDuration(state.player.currentTime))
                .font(RetroFonts.mono(11))
                .foregroundColor(p.muted)
                .frame(width: 40, alignment: .trailing)

            RetroSlider(
                value: Binding(
                    get: { state.player.duration > 0 ? state.player.currentTime / state.player.duration : 0 },
                    set: { state.player.seek(to: $0) }
                ),
                palette: p
            )
            .frame(minWidth: 120, maxWidth: .infinity)

            Text(formatDuration(state.player.duration))
                .font(RetroFonts.mono(11))
                .foregroundColor(p.muted)
                .frame(width: 40, alignment: .leading)

            // Auto Play Toggle
            Button {
                state.player.autoPlay.toggle()
            } label: {
                Text("↪ \(t.auto)")
                    .font(RetroFonts.mono(11, weight: .medium))
                    .foregroundColor(state.player.autoPlay ? Color(hex: 0xF4EDDF) : p.muted)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 5)
                    .background(state.player.autoPlay ? Color(hex: 0x66796F) : Color.clear)
                    .overlay(
                        Rectangle()
                            .stroke(state.player.autoPlay ? Color(hex: 0x35433C) : Color.clear, lineWidth: 1)
                    )
            }
            .buttonStyle(.plain)

            // Volume
            Text(state.player.volume == 0 ? "🔇" : "🔊")
                .font(.system(size: 16))

            RetroSlider(
                value: Binding(
                    get: { Double(state.player.volume) },
                    set: { state.player.volume = Float($0) }
                ),
                palette: p
            )
            .frame(width: 88)
        }
        .padding(.horizontal, 18)
        .frame(height: 68)
        .background(p.footer)
    }

    // MARK: - Floating Scan Progress Panel

    private func scanPanel(p: RetroPalette, t: L10n) -> some View {
        let s = state.scanStatus
        let title = s.phase == .counting
            ? t.tr("正在统计音频文件…", "Counting audio files…")
            : t.tr("正在扫描并读取元数据…", "Scanning metadata…")
        let numbers = s.phase == .counting ? "\(s.current)" : "\(s.current) / \(s.total)"
        let fraction = (s.phase == .scanning && s.total > 0) ? Double(s.current) / Double(s.total) : 0

        return VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 10) {
                Text(title)
                    .font(RetroFonts.mono(11, weight: .bold))
                    .foregroundColor(p.ink)
                Spacer()
                Text(numbers)
                    .font(RetroFonts.mono(11))
                    .foregroundColor(p.muted)
                Button("■ \(t.cancel)") {
                    state.cancelScan()
                }
                .buttonStyle(RetroButtonStyle(palette: p, dark: true, compact: true, shadowColor: p.signal))
            }

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Rectangle()
                        .fill(p.inputBg)
                        .overlay(Rectangle().stroke(p.inputBorder, lineWidth: 1))
                    Rectangle()
                        .fill(Color(hex: 0x65796E))
                        .frame(width: max(0, geo.size.width * fraction))
                }
            }
            .frame(height: 10)

            Text(s.path.isEmpty ? "—" : s.path)
                .font(RetroFonts.mono(10))
                .foregroundColor(p.muted)
                .lineLimit(1)
                .truncationMode(.middle)
        }
        .padding(12)
        .background(
            ZStack {
                Rectangle()
                    .fill(p.btnShadow)
                    .offset(x: 5, y: 5)
                Rectangle()
                    .fill(p.dialogBg)
                Rectangle()
                    .stroke(p.btnBorder, lineWidth: 2)
            }
        )
    }

    private func missingBadge(p: RetroPalette, help: String) -> some View {
        Text("?")
            .font(RetroFonts.mono(9, weight: .bold))
            .foregroundColor(.white)
            .frame(width: 14, height: 14)
            .background(Circle().fill(p.missingRed))
            .help(help)
    }

    private func handleDrop(providers: [NSItemProvider]) -> Bool {
        var found = false
        for provider in providers {
            if provider.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) {
                found = true
                provider.loadItem(forTypeIdentifier: UTType.fileURL.identifier, options: nil) { item, _ in
                    guard let data = item as? Data,
                          let url = URL(dataRepresentation: data, relativeTo: nil) else { return }
                    var isDir: ObjCBool = false
                    if FileManager.default.fileExists(atPath: url.path, isDirectory: &isDir), isDir.boolValue {
                        Task { @MainActor in
                            state.startScan(urls: [url])
                        }
                    }
                }
            }
        }
        return found
    }
}

/// Custom lightweight retro slider matching Lings' terracotta knob & parchment track.
struct RetroSlider: View {
    @Binding var value: Double
    let palette: RetroPalette

    var body: some View {
        GeometryReader { geo in
            let clamped = min(max(value, 0), 1)
            let knobSize: CGFloat = 14
            let trackWidth = max(1, geo.size.width - knobSize)
            let xPos = clamped * trackWidth

            ZStack(alignment: .leading) {
                // Background track
                Capsule()
                    .fill(palette.isDark ? Color(hex: 0x191C1A) : Color(hex: 0xF5EFE6))
                    .frame(height: 6)
                    .overlay(Capsule().stroke(palette.line, lineWidth: 1))

                // Filled track
                Capsule()
                    .fill(palette.signal)
                    .frame(width: max(6, xPos + knobSize / 2), height: 6)

                // Knob
                Circle()
                    .fill(palette.signal)
                    .frame(width: knobSize, height: knobSize)
                    .overlay(Circle().stroke(palette.ink.opacity(0.45), lineWidth: 1))
                    .offset(x: xPos)
            }
            .frame(height: geo.size.height)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { drag in
                        let ratio = (drag.location.x - knobSize / 2) / trackWidth
                        value = min(max(ratio, 0), 1)
                    }
            )
        }
        .frame(height: 18)
    }
}
