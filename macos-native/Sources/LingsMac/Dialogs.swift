import SwiftUI

struct MetadataEditorSheet: View {
    @ObservedObject var state: AppState
    let item: AudioItem
    let palette: RetroPalette

    @State private var catId: String
    @State private var category: String
    @State private var subCategory: String
    @State private var fxName: String
    @State private var userCategory: String
    @State private var vendorCategory: String
    @State private var creatorId: String
    @State private var sourceId: String
    @State private var ucsLibrary: String
    @State private var userData: String
    @State private var description: String
    @State private var tags: String
    @State private var rating: Double

    init(state: AppState, item: AudioItem, palette: RetroPalette) {
        self.state = state
        self.item = item
        self.palette = palette
        _catId = State(initialValue: item.ucs.catId)
        _category = State(initialValue: item.ucs.category)
        _subCategory = State(initialValue: item.ucs.subCategory)
        _fxName = State(initialValue: item.ucs.fxName)
        _userCategory = State(initialValue: item.ucs.userCategory)
        _vendorCategory = State(initialValue: item.ucs.vendorCategory)
        _creatorId = State(initialValue: item.ucs.creatorId)
        _sourceId = State(initialValue: item.ucs.sourceId)
        _ucsLibrary = State(initialValue: item.ucs.ucsLibrary)
        _userData = State(initialValue: item.ucs.userData)
        _description = State(initialValue: item.description)
        _tags = State(initialValue: item.tags)
        _rating = State(initialValue: item.rating)
    }

    var body: some View {
        let t = state.l10n
        VStack(spacing: 0) {
            // Header
            HStack {
                Text(t.metadata.uppercased())
                    .font(RetroFonts.mono(14, weight: .bold))
                    .tracking(1.2)
                    .foregroundColor(palette.ink)
                Spacer()
                Button("×") { state.editingItem = nil }
                    .buttonStyle(.plain)
                    .font(RetroFonts.mono(18, weight: .bold))
                    .foregroundColor(palette.muted)
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 12)
            .background(palette.dialogHeader)
            .overlay(Rectangle().frame(height: 2).foregroundColor(palette.brown), alignment: .bottom)

            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    // File hero
                    HStack(spacing: 12) {
                        Text("♫")
                            .font(.system(size: 24))
                            .foregroundColor(palette.signal)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(item.displayTitle)
                                .font(RetroFonts.mono(13, weight: .bold))
                                .foregroundColor(palette.ink)
                                .lineLimit(1)
                            Text(item.path)
                                .font(RetroFonts.mono(10))
                                .foregroundColor(palette.muted)
                                .lineLimit(1)
                                .truncationMode(.middle)
                        }
                    }

                    Text("UCS 8.2.1 · iXML / ASWG")
                        .font(RetroFonts.mono(10, weight: .semibold))
                        .foregroundColor(palette.isDark ? Color(hex: 0xC8DCCF) : Color(hex: 0x3A4F44))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(palette.isDark ? Color(hex: 0x344039) : Color(hex: 0xD5DED7))
                        .overlay(Rectangle().stroke(palette.formatBadgeBorder, lineWidth: 1))

                    // UCS 2-column grid
                    LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 10) {
                        retroField(t.catId, text: $catId)
                        retroField(t.category, text: $category)
                        retroField(t.subCategory, text: $subCategory)
                        retroField(t.fxName, text: $fxName)
                        retroField(t.userCategory, text: $userCategory)
                        retroField(t.vendorCategory, text: $vendorCategory)
                        retroField(t.creatorId, text: $creatorId)
                        retroField(t.sourceId, text: $sourceId)
                        retroField(t.ucsLibrary, text: $ucsLibrary)
                        retroField(t.userData, text: $userData)
                    }

                    // Description
                    VStack(alignment: .leading, spacing: 4) {
                        Text(t.description)
                            .font(RetroFonts.mono(11))
                            .foregroundColor(palette.muted)
                        TextEditor(text: $description)
                            .font(RetroFonts.mono(12))
                            .frame(height: 64)
                            .scrollContentBackground(.hidden)
                            .padding(4)
                            .background(palette.inputBg)
                            .overlay(Rectangle().stroke(palette.inputBorder, lineWidth: 1.5))
                    }

                    HStack(spacing: 12) {
                        retroField(t.tags, text: $tags)
                        VStack(alignment: .leading, spacing: 4) {
                            Text("\(t.rating): ★ \(String(format: "%.1f", rating))")
                                .font(RetroFonts.mono(11))
                                .foregroundColor(palette.muted)
                            HStack(spacing: 8) {
                                Slider(value: $rating, in: 0...5, step: 0.5)
                                    .tint(palette.signal)
                            }
                            .padding(.vertical, 4)
                        }
                    }
                }
                .padding(18)
            }

            // Footer actions
            HStack {
                Spacer()
                Button(t.cancel) { state.editingItem = nil }
                    .buttonStyle(RetroButtonStyle(palette: palette))
                Button(t.save) {
                    let ucs = UcsMeta(
                        catId: catId.trimmingCharacters(in: .whitespacesAndNewlines),
                        category: category.trimmingCharacters(in: .whitespacesAndNewlines),
                        subCategory: subCategory.trimmingCharacters(in: .whitespacesAndNewlines),
                        userCategory: userCategory.trimmingCharacters(in: .whitespacesAndNewlines),
                        vendorCategory: vendorCategory.trimmingCharacters(in: .whitespacesAndNewlines),
                        fxName: fxName.trimmingCharacters(in: .whitespacesAndNewlines),
                        creatorId: creatorId.trimmingCharacters(in: .whitespacesAndNewlines),
                        sourceId: sourceId.trimmingCharacters(in: .whitespacesAndNewlines),
                        userData: userData.trimmingCharacters(in: .whitespacesAndNewlines),
                        ucsLibrary: ucsLibrary.trimmingCharacters(in: .whitespacesAndNewlines)
                    )
                    state.saveMetadata(item: item, description: description, rating: rating, tags: tags, ucs: ucs)
                }
                .buttonStyle(RetroButtonStyle(palette: palette, primary: true))
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 12)
            .background(palette.dialogFooter)
            .overlay(Rectangle().frame(height: 2).foregroundColor(palette.line), alignment: .top)
        }
        .frame(width: 600, height: 590)
        .background(palette.dialogBg)
        .overlay(Rectangle().stroke(palette.brown, lineWidth: 2))
    }

    private func retroField(_ label: String, text: Binding<String>) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label)
                .font(RetroFonts.mono(11))
                .foregroundColor(palette.muted)
            TextField("", text: text)
                .textFieldStyle(.plain)
                .font(RetroFonts.mono(12))
                .foregroundColor(palette.ink)
                .padding(.horizontal, 8)
                .padding(.vertical, 6)
                .background(palette.inputBg)
                .overlay(Rectangle().stroke(palette.inputBorder, lineWidth: 1.5))
        }
    }
}

struct SettingsSheet: View {
    @ObservedObject var state: AppState
    let palette: RetroPalette

    var body: some View {
        let t = state.l10n
        VStack(spacing: 0) {
            HStack {
                Text("⚙ \(t.settings.uppercased())")
                    .font(RetroFonts.mono(14, weight: .bold))
                    .foregroundColor(palette.ink)
                Spacer()
                Button("×") { state.showSettings = false }
                    .buttonStyle(.plain)
                    .font(RetroFonts.mono(18, weight: .bold))
                    .foregroundColor(palette.muted)
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 12)
            .background(palette.dialogHeader)
            .overlay(Rectangle().frame(height: 2).foregroundColor(palette.brown), alignment: .bottom)

            VStack(spacing: 0) {
                // Scan lock setting
                HStack(spacing: 16) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(t.tr("扫描期间不允许其他操作", "Block other actions while scanning"))
                            .font(RetroFonts.mono(12, weight: .semibold))
                            .foregroundColor(palette.ink)
                        Text(t.tr("开启后，需要等待扫描完成或取消。", "When enabled, wait for completion or cancel the scan."))
                            .font(RetroFonts.mono(10))
                            .foregroundColor(palette.muted)
                    }
                    Spacer()
                    RetroCheckbox(checked: state.scanLocked, palette: palette) {
                        state.scanLocked.toggle()
                    }
                }
                .padding(.vertical, 14)
                .overlay(Rectangle().frame(height: 1).foregroundColor(palette.line), alignment: .bottom)

                // DB path & Export
                HStack(spacing: 16) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(t.tr("数据库备份", "Database backup"))
                            .font(RetroFonts.mono(12, weight: .semibold))
                            .foregroundColor(palette.ink)
                        Text(state.dbPathDisplay)
                            .font(RetroFonts.mono(10))
                            .foregroundColor(palette.muted)
                            .lineLimit(1)
                            .truncationMode(.middle)
                    }
                    Spacer()
                    Button("⇩ \(t.tr("导出数据库", "Export DB"))") {
                        state.exportDatabase()
                    }
                    .buttonStyle(RetroButtonStyle(palette: palette, compact: true))
                }
                .padding(.vertical, 14)
                .overlay(Rectangle().frame(height: 1).foregroundColor(palette.line), alignment: .bottom)

                // Clear results (danger)
                HStack(spacing: 16) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(t.tr("清除扫描结果", "Clear scan results"))
                            .font(RetroFonts.mono(12, weight: .bold))
                            .foregroundColor(palette.dangerText)
                        Text(t.tr("清除全部目录登记和数据库记录，不删除实际文件。", "Remove all libraries and database records. Files on disk remain untouched."))
                            .font(RetroFonts.mono(10))
                            .foregroundColor(palette.muted)
                    }
                    Spacer()
                    Button("× \(t.tr("清除", "Clear"))") {
                        state.clearAllScanResults()
                    }
                    .buttonStyle(RetroButtonStyle(palette: palette, compact: true, shadowColor: palette.dangerBorder))
                }
                .padding(12)
                .background(palette.dangerBg)
                .overlay(Rectangle().stroke(palette.dangerBorder, lineWidth: 1))
                .padding(.top, 14)
            }
            .padding(18)

            Spacer()
        }
        .frame(width: 540, height: 320)
        .background(palette.dialogBg)
        .overlay(Rectangle().stroke(palette.brown, lineWidth: 2))
    }
}

struct CopyResultSheet: View {
    @ObservedObject var state: AppState
    let result: CopyResult
    let palette: RetroPalette

    @State private var logText: String? = nil
    @State private var logConsumed: Bool = false

    var body: some View {
        let t = state.l10n
        VStack(spacing: 0) {
            HStack {
                Text(t.tr("复制完成", "COPY COMPLETE"))
                    .font(RetroFonts.mono(14, weight: .bold))
                    .foregroundColor(palette.ink)
                Spacer()
                Button("×") { closeSheet() }
                    .buttonStyle(.plain)
                    .font(RetroFonts.mono(18, weight: .bold))
                    .foregroundColor(palette.muted)
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 12)
            .background(palette.dialogHeader)
            .overlay(Rectangle().frame(height: 2).foregroundColor(palette.brown), alignment: .bottom)

            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 14) {
                    statBox(value: "\(result.success)", label: t.tr("成功", "Succeeded"), accent: palette.oliveDot)
                    statBox(value: "\(result.failed)", label: t.tr("失败", "Failed"), accent: palette.signal)
                }

                Text(t.tr(
                    "简要原因: 读写失败 \(result.ioErrors) / 文件重复 \(result.duplicates) / 其他错误 \(result.otherErrors)",
                    "Summary: I/O failure \(result.ioErrors) / duplicate \(result.duplicates) / other error \(result.otherErrors)"
                ))
                .font(RetroFonts.mono(11))
                .foregroundColor(palette.muted)

                if let logText = logText {
                    ScrollView {
                        Text(logText)
                            .font(RetroFonts.mono(10))
                            .foregroundColor(palette.ink)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .textSelection(.enabled)
                            .padding(8)
                    }
                    .frame(height: 150)
                    .background(palette.inputBg)
                    .overlay(Rectangle().stroke(palette.inputBorder, lineWidth: 1))
                }
            }
            .padding(18)

            HStack {
                Button("▤ \(t.tr("打开日志", "Open log"))") {
                    if !logConsumed {
                        logText = LingsDatabase.takeCopyLog(path: result.logPath) ?? t.tr("日志不可用", "Log unavailable")
                        logConsumed = true
                    }
                }
                .buttonStyle(RetroButtonStyle(palette: palette, compact: true))
                .disabled(logConsumed)
                .opacity(logConsumed ? 0.5 : 1)

                Spacer()

                Button(t.tr("完成", "Done")) { closeSheet() }
                    .buttonStyle(RetroButtonStyle(palette: palette, primary: true))
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 12)
            .background(palette.dialogFooter)
            .overlay(Rectangle().frame(height: 2).foregroundColor(palette.line), alignment: .top)
        }
        .frame(width: 480)
        .background(palette.dialogBg)
        .overlay(Rectangle().stroke(palette.brown, lineWidth: 2))
    }

    private func statBox(value: String, label: String, accent: Color) -> some View {
        VStack(spacing: 4) {
            Text(value)
                .font(RetroFonts.mono(24, weight: .bold))
                .foregroundColor(accent)
            Text(label)
                .font(RetroFonts.mono(11))
                .foregroundColor(palette.muted)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .background(palette.inputBg)
        .overlay(Rectangle().stroke(palette.line, lineWidth: 1.5))
    }

    private func closeSheet() {
        if !logConsumed {
            _ = LingsDatabase.takeCopyLog(path: result.logPath)
            logConsumed = true
        }
        state.copyResult = nil
    }
}

struct AboutSheet: View {
    @ObservedObject var state: AppState
    let palette: RetroPalette

    var body: some View {
        let t = state.l10n
        VStack(spacing: 0) {
            HStack(spacing: 14) {
                ZStack {
                    RoundedRectangle(cornerRadius: 2)
                        .fill(palette.caramel)
                        .frame(width: 40, height: 36)
                        .offset(x: 3, y: 3)
                    RoundedRectangle(cornerRadius: 2)
                        .fill(palette.paper)
                        .frame(width: 40, height: 36)
                        .overlay(RoundedRectangle(cornerRadius: 2).stroke(palette.ink, lineWidth: 2))
                    Text("♫")
                        .font(.system(size: 20, weight: .bold))
                        .foregroundColor(palette.ink)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text("LINGS")
                        .font(RetroFonts.mono(18, weight: .bold))
                        .foregroundColor(palette.ink)
                    Text("macOS NATIVE EDITION · v0.1.0")
                        .font(RetroFonts.mono(10, weight: .semibold))
                        .foregroundColor(palette.muted)
                }
                Spacer()
                Button("×") { state.showAbout = false }
                    .buttonStyle(.plain)
                    .font(RetroFonts.mono(18, weight: .bold))
                    .foregroundColor(palette.muted)
            }
            .padding(18)
            .background(palette.dialogHeader)
            .overlay(Rectangle().frame(height: 2).foregroundColor(palette.brown), alignment: .bottom)

            VStack(alignment: .leading, spacing: 10) {
                Text(t.tr(
                    "原生 macOS 音效库管理器 · 支持 UCS 8.2.1 与 WAV iXML/ASWG 元数据读写。",
                    "Native macOS sound effects library manager · UCS 8.2.1 & WAV iXML/ASWG."
                ))
                .font(RetroFonts.mono(11))
                .foregroundColor(palette.ink)

                Text(t.tr(
                    "采用纯原生 SwiftUI + CoreAudio + SQLite3 构建（无 WebView），流式读取 WAV 分块与虚拟化列表，保持极低内存占用。",
                    "Built with native SwiftUI + CoreAudio + SQLite3 (zero WebView), streaming WAV chunk I/O and virtualized rows for ultra-low memory footprint."
                ))
                .font(RetroFonts.mono(10))
                .foregroundColor(palette.muted)

                Text("Apache License 2.0 · Based on DevkyooW/Lings")
                    .font(RetroFonts.mono(10, weight: .medium))
                    .foregroundColor(palette.isDark ? Color(hex: 0xC8DCCF) : Color(hex: 0x3A4F44))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 5)
                    .background(palette.isDark ? Color(hex: 0x344039) : Color(hex: 0xD5DED7))
                    .overlay(Rectangle().stroke(palette.formatBadgeBorder, lineWidth: 1))
            }
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)

            HStack {
                Spacer()
                Button(t.tr("关闭", "Close")) { state.showAbout = false }
                    .buttonStyle(RetroButtonStyle(palette: palette, primary: true))
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 12)
            .background(palette.dialogFooter)
            .overlay(Rectangle().frame(height: 2).foregroundColor(palette.line), alignment: .top)
        }
        .frame(width: 480)
        .background(palette.dialogBg)
        .overlay(Rectangle().stroke(palette.brown, lineWidth: 2))
    }
}
