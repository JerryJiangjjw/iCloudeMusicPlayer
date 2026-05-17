import SwiftUI
import UniformTypeIdentifiers

struct ContentView: View {
    @EnvironmentObject private var player: AudioPlayerModel
    @State private var isImporterPresented = false

    var body: some View {
        NavigationStack {
            ZStack {
                AppBackground()

                ScrollView {
                    VStack(spacing: 20) {
                        LibraryStatusBar {
                            isImporterPresented = true
                        }

                        PlayerHero()

                        TrackLibraryView()
                    }
                    .padding(.horizontal, 20)
                    .padding(.vertical, 18)
                    .frame(maxWidth: 1080)
                    .frame(maxWidth: .infinity)
                }
            }
            .navigationTitle("iCloud Music")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: primaryToolbarPlacement) {
                    Button {
                        isImporterPresented = true
                    } label: {
                        Label("选择音乐", systemImage: "folder.badge.plus")
                    }
                }
            }
            .fileImporter(
                isPresented: $isImporterPresented,
                allowedContentTypes: [.folder, .audio],
                allowsMultipleSelection: true
            ) { result in
                switch result {
                case .success(let urls):
                    player.openSelection(urls: urls)
                case .failure(let error):
                    player.errorMessage = error.localizedDescription
                }
            }
            .alert("无法播放", isPresented: errorPresented) {
                Button("好", role: .cancel) {
                    player.errorMessage = nil
                }
            } message: {
                Text(player.errorMessage ?? "")
            }
        }
    }

    private var errorPresented: Binding<Bool> {
        Binding(
            get: { player.errorMessage != nil },
            set: { if !$0 { player.errorMessage = nil } }
        )
    }
}

private struct AppBackground: View {
    var body: some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color(red: 0.97, green: 0.99, blue: 1.00),
                    Color(red: 0.91, green: 0.97, blue: 0.99),
                    Color(red: 1.00, green: 0.95, blue: 0.91)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            LinearGradient(
                colors: [
                    Color.white.opacity(0.82),
                    .clear,
                    Color.accentColor.opacity(0.18)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .blendMode(.overlay)

            AngularGradient(
                colors: [
                    Color.cyan.opacity(0.16),
                    Color.indigo.opacity(0.10),
                    Color.orange.opacity(0.14),
                    Color.mint.opacity(0.13),
                    Color.cyan.opacity(0.16)
                ],
                center: .center
            )
            .blur(radius: 70)
            .opacity(0.62)
            .blendMode(.softLight)

            Rectangle()
                .fill(.ultraThinMaterial)
                .opacity(0.38)
        }
        .ignoresSafeArea()
    }
}

private struct LibraryStatusBar: View {
    @EnvironmentObject private var player: AudioPlayerModel
    let openFolder: () -> Void

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 14) {
                folderIdentity

                Spacer(minLength: 16)

                HStack(spacing: 8) {
                    StatusChip(title: "\(player.tracks.count)", subtitle: "歌曲", systemImage: "music.note.list")
                    StatusChip(title: currentStatus, subtitle: "状态", systemImage: player.isPlaying ? "waveform" : "pause.fill")
                }

                openButton
            }

            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 12) {
                    folderIdentity
                    Spacer()
                    openButton
                }

                HStack(spacing: 8) {
                    StatusChip(title: "\(player.tracks.count)", subtitle: "歌曲", systemImage: "music.note.list")
                    StatusChip(title: currentStatus, subtitle: "状态", systemImage: player.isPlaying ? "waveform" : "pause.fill")
                }
            }
        }
        .liquidPanel(padding: 14, prominence: .quiet)
    }

    private var folderIdentity: some View {
        HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(.ultraThinMaterial)
                    .liquidRim(cornerRadius: 8)
                Image("BrandMark")
                    .resizable()
                    .interpolation(.high)
                    .scaledToFill()
                    .frame(width: 36, height: 36)
                    .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
            }
            .frame(width: 46, height: 46)
            .shadow(color: Color.accentColor.opacity(0.16), radius: 10, x: 0, y: 6)

            VStack(alignment: .leading, spacing: 3) {
                Text(player.currentFolderTitle)
                    .font(.headline)
                    .lineLimit(1)
                Text(player.currentURL?.deletingLastPathComponent().lastPathComponent ?? "iCloud Drive")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
    }

    private var openButton: some View {
        Button(action: openFolder) {
            Label("选择音乐", systemImage: "folder.badge.plus")
                .labelStyle(.titleAndIcon)
        }
        .buttonStyle(LiquidCapsuleButtonStyle(isProminent: true))
        .controlSize(.regular)
    }

    private var currentStatus: String {
        if player.isPlaying { return "播放中" }
        if player.currentURL != nil { return "已暂停" }
        if !player.tracks.isEmpty { return "待播放" }
        return "待选择"
    }
}

private struct PlayerHero: View {
    @EnvironmentObject private var player: AudioPlayerModel

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .center, spacing: 26) {
                AlbumArtwork(isPlaying: player.isPlaying, trackNumber: currentTrackNumber)
                heroDetails
            }

            VStack(spacing: 20) {
                AlbumArtwork(isPlaying: player.isPlaying, trackNumber: currentTrackNumber)
                heroDetails
            }
        }
        .liquidPanel(padding: 22, prominence: .hero)
        .overlay(alignment: .topTrailing) {
            NowPlayingPill(isPlaying: player.isPlaying)
                .padding(16)
        }
        .shadow(color: Color.accentColor.opacity(0.14), radius: 28, x: 0, y: 18)
        .shadow(color: .black.opacity(0.10), radius: 16, x: 0, y: 8)
    }

    private var heroDetails: some View {
        VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 8) {
                Text(trackPositionText)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)

                Text(player.currentTitle)
                    .font(.system(size: 40, weight: .bold, design: .rounded))
                    .lineLimit(2)
                    .minimumScaleFactor(0.62)

                HStack(spacing: 8) {
                    MetadataPill(systemImage: "folder.fill", text: player.currentFolderTitle)
                    if let currentURL = player.currentURL {
                        MetadataPill(systemImage: "doc.fill", text: currentURL.pathExtension.uppercased())
                    }
                }
            }

            PlayerProgress()

            TransportControls()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var trackPositionText: String {
        guard let index = player.currentTrackIndex else { return "准备播放" }
        return "第 \(index + 1) 首 / 共 \(player.tracks.count) 首"
    }

    private var currentTrackNumber: Int? {
        guard let index = player.currentTrackIndex else { return nil }
        return index + 1
    }
}

private struct AlbumArtwork: View {
    let isPlaying: Bool
    let trackNumber: Int?

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [
                            Color(red: 0.02, green: 0.08, blue: 0.13),
                            Color(red: 0.10, green: 0.52, blue: 0.67),
                            Color(red: 0.90, green: 0.62, blue: 0.28),
                            Color(red: 0.86, green: 0.18, blue: 0.36)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .overlay(.ultraThinMaterial.opacity(0.18))
                .liquidRim(cornerRadius: 8)

            Circle()
                .strokeBorder(.white.opacity(0.20), lineWidth: 16)
                .frame(width: 126, height: 126)

            Circle()
                .strokeBorder(.black.opacity(0.18), lineWidth: 1)
                .frame(width: 96, height: 96)

            Circle()
                .fill(.black.opacity(0.30))
                .frame(width: 50, height: 50)

            if isPlaying {
                EqualizerMark()
            } else {
                Image(systemName: "music.note")
                    .font(.system(size: 30, weight: .bold))
                    .foregroundStyle(.white)
            }

            VStack {
                HStack {
                    if let trackNumber {
                        Text(String(format: "%02d", trackNumber))
                            .font(.caption.monospacedDigit().weight(.bold))
                            .foregroundStyle(.white.opacity(0.88))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 5)
                            .background(.ultraThinMaterial, in: Capsule())
                            .overlay {
                                Capsule()
                                    .stroke(.white.opacity(0.32), lineWidth: 1)
                            }
                    }
                    Spacer()
                }
                Spacer()
            }
            .padding(12)
        }
        .overlay(alignment: .topLeading) {
            LinearGradient(
                colors: [.white.opacity(0.62), .white.opacity(0.10), .clear],
                startPoint: .topLeading,
                endPoint: .center
            )
            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        }
        .frame(width: 202, height: 202)
        .shadow(color: .black.opacity(0.24), radius: 24, x: 0, y: 14)
        .accessibilityHidden(true)
    }
}

private struct EqualizerMark: View {
    var body: some View {
        HStack(alignment: .center, spacing: 4) {
            ForEach([18.0, 29.0, 22.0, 34.0], id: \.self) { height in
                Capsule()
                    .fill(.white)
                    .frame(width: 5, height: height)
            }
        }
    }
}

private struct PlayerProgress: View {
    @EnvironmentObject private var player: AudioPlayerModel

    var body: some View {
        VStack(spacing: 7) {
            Slider(
                value: Binding(
                    get: { player.currentTime },
                    set: { player.seek(to: $0) }
                ),
                in: 0...max(player.duration, 1)
            )
            .disabled(player.currentURL == nil)

            HStack {
                Text(format(player.currentTime))
                Spacer()
                Text(format(player.duration))
            }
            .font(.caption.monospacedDigit())
            .foregroundStyle(.secondary)
        }
    }
}

private struct TransportControls: View {
    @EnvironmentObject private var player: AudioPlayerModel

    var body: some View {
        HStack(spacing: 16) {
            Button {
                player.playPrevious()
            } label: {
                Image(systemName: "backward.end.fill")
                    .font(.system(size: 18, weight: .bold))
                    .frame(width: 48, height: 48)
            }
            .buttonStyle(LiquidIconButtonStyle())
            .disabled(!player.canPlayPrevious)

            Button {
                player.playPause()
            } label: {
                Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                    .font(.system(size: 27, weight: .bold))
                    .frame(width: 70, height: 70)
                    .contentShape(Circle())
            }
            .buttonStyle(LiquidPlayButtonStyle())
            .clipShape(Circle())
            .disabled(!player.canStartPlayback)
            .keyboardShortcut(.space, modifiers: [])

            Button {
                player.playNext()
            } label: {
                Image(systemName: "forward.end.fill")
                    .font(.system(size: 18, weight: .bold))
                    .frame(width: 48, height: 48)
            }
            .buttonStyle(LiquidIconButtonStyle())
            .disabled(!player.canPlayNext)

            Button {
                player.toggleSingleTrackLoop()
            } label: {
                Image(systemName: "repeat.1")
                    .font(.system(size: 17, weight: .bold))
                    .frame(width: 42, height: 42)
            }
            .buttonStyle(LiquidIconButtonStyle(isActive: player.isSingleTrackLoopEnabled))
            .help("单曲循环")
        }
    }
}

private struct TrackLibraryView: View {
    @EnvironmentObject private var player: AudioPlayerModel

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .top, spacing: 18) {
                CurrentDirectoryPanel()
                    .frame(maxWidth: .infinity)

                if !player.recentFolders.isEmpty {
                    RecentFoldersPanel()
                        .frame(width: 300)
                }
            }

            VStack(spacing: 18) {
                CurrentDirectoryPanel()

                if !player.recentFolders.isEmpty {
                    RecentFoldersPanel()
                }
            }
        }
    }
}

private struct CurrentDirectoryPanel: View {
    @EnvironmentObject private var player: AudioPlayerModel

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: "当前目录", detail: "\(player.tracks.count) 首")

            if player.tracks.isEmpty {
                EmptyLibraryView()
            } else {
                LazyVStack(spacing: 6) {
                    ForEach(Array(player.tracks.enumerated()), id: \.element.id) { index, track in
                        TrackRow(
                            index: index,
                            track: track,
                            isCurrent: player.currentTrackIndex == index,
                            isPlaying: player.isPlaying && player.currentTrackIndex == index
                        ) {
                            player.playTrack(track)
                        }
                    }
                }
            }
        }
        .liquidPanel(padding: 16, prominence: .standard)
    }
}

private struct RecentFoldersPanel: View {
    @EnvironmentObject private var player: AudioPlayerModel

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: "最近目录", detail: "\(player.recentFolders.count)")

            LazyVStack(spacing: 6) {
                ForEach(player.recentFolders) { folder in
                    RecentFolderRow(folder: folder)
                }
            }
        }
        .liquidPanel(padding: 16, prominence: .standard)
    }
}

private struct SectionHeader: View {
    let title: String
    let detail: String

    var body: some View {
        HStack {
            Text(title)
                .font(.headline)
            Spacer()
            Text(detail)
                .font(.caption.weight(.medium))
                .foregroundStyle(.secondary)
        }
    }
}

private struct EmptyLibraryView: View {
    var body: some View {
        ContentUnavailableView(
            "还没有音乐",
            systemImage: "music.note.list",
            description: Text("选择 iCloud Drive 里的音乐目录，或直接选择音频文件。")
        )
        .frame(maxWidth: .infinity)
        .padding(.vertical, 34)
    }
}

private struct TrackRow: View {
    let index: Int
    let track: Track
    let isCurrent: Bool
    let isPlaying: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(isCurrent ? Color.accentColor.opacity(0.20) : Color.secondary.opacity(0.08))
                    Image(systemName: isPlaying ? "speaker.wave.2.fill" : "music.note")
                        .foregroundStyle(isCurrent ? Color.accentColor : Color.secondary)
                }
                .frame(width: 44, height: 44)
                .liquidRim(cornerRadius: 8)

                VStack(alignment: .leading, spacing: 3) {
                    Text(track.title)
                        .font(.body.weight(isCurrent ? .semibold : .regular))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                    Text(track.url.deletingLastPathComponent().lastPathComponent)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }

                Spacer(minLength: 12)

                VStack(alignment: .trailing, spacing: 4) {
                    Text(track.url.pathExtension.uppercased())
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(isCurrent ? Color.accentColor : Color.secondary)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(Color.secondary.opacity(0.10), in: Capsule())

                    Text(String(format: "%02d", index + 1))
                        .font(.caption.monospacedDigit().weight(.medium))
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.horizontal, 11)
            .padding(.vertical, 9)
            .background(rowBackground, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .stroke(isCurrent ? Color.accentColor.opacity(0.36) : .white.opacity(0.16), lineWidth: 1)
            }
            .shadow(color: isCurrent ? Color.accentColor.opacity(0.12) : .clear, radius: 12, x: 0, y: 6)
            .contentShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    private var rowBackground: some ShapeStyle {
        isCurrent ? AnyShapeStyle(.ultraThinMaterial) : AnyShapeStyle(Color.white.opacity(0.10))
    }
}

private struct RecentFolderRow: View {
    @EnvironmentObject private var player: AudioPlayerModel
    let folder: RecentFolder

    var body: some View {
        Button {
            player.reopen(folder: folder)
        } label: {
            HStack(spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(.ultraThinMaterial)
                        .liquidRim(cornerRadius: 8)
                    Image(systemName: "folder.fill")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(.tint)
                }
                .frame(width: 38, height: 38)

                Text(folder.title)
                    .font(.body)
                    .foregroundStyle(.primary)
                    .lineLimit(1)

                Spacer()

                Image(systemName: "chevron.right")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.tertiary)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .background(.ultraThinMaterial.opacity(0.55), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .stroke(.white.opacity(0.16), lineWidth: 1)
            }
            .contentShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        }
        .buttonStyle(.plain)
        .contextMenu {
            Button(role: .destructive) {
                player.removeRecentFolder(folder)
            } label: {
                Label("移除", systemImage: "trash")
            }
        }
    }
}

private struct StatusChip: View {
    let title: String
    let subtitle: String
    let systemImage: String

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: systemImage)
                .font(.caption.weight(.bold))
                .foregroundStyle(.tint)
                .frame(width: 18)

            VStack(alignment: .leading, spacing: 0) {
                Text(title)
                    .font(.caption.weight(.bold))
                    .lineLimit(1)
                Text(subtitle)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
        .liquidRim(cornerRadius: 8)
    }
}

private struct MetadataPill: View {
    let systemImage: String
    let text: String

    var body: some View {
        Label {
            Text(text.isEmpty ? "音频" : text)
                .lineLimit(1)
        } icon: {
            Image(systemName: systemImage)
        }
        .font(.caption.weight(.semibold))
        .foregroundStyle(.secondary)
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(.ultraThinMaterial, in: Capsule())
        .overlay {
            Capsule()
                .stroke(.white.opacity(0.28), lineWidth: 1)
        }
    }
}

private struct NowPlayingPill: View {
    let isPlaying: Bool

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: isPlaying ? "waveform" : "pause.fill")
            Text(isPlaying ? "正在播放" : "播放器")
        }
        .font(.caption.weight(.bold))
        .foregroundStyle(.secondary)
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(.ultraThinMaterial, in: Capsule())
        .overlay {
            Capsule()
                .stroke(.white.opacity(0.30), lineWidth: 1)
        }
    }
}

private enum LiquidPanelProminence {
    case quiet
    case standard
    case hero
}

private extension View {
    func liquidPanel(padding: CGFloat, prominence: LiquidPanelProminence) -> some View {
        let shadowOpacity: Double = prominence == .hero ? 0.13 : 0.07
        let materialOpacity: Double = prominence == .quiet ? 0.72 : 0.86

        return self
            .padding(padding)
            .background(.regularMaterial.opacity(materialOpacity), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            .liquidRim(cornerRadius: 8)
            .overlay(alignment: .topLeading) {
                LinearGradient(
                    colors: [.white.opacity(0.54), .white.opacity(0.16), .clear],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                .allowsHitTesting(false)
            }
            .shadow(color: .black.opacity(shadowOpacity), radius: prominence == .hero ? 24 : 16, x: 0, y: prominence == .hero ? 14 : 8)
    }

    func liquidRim(cornerRadius: CGFloat) -> some View {
        self
            .overlay {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(
                        LinearGradient(
                            colors: [
                                .white.opacity(0.72),
                                .white.opacity(0.18),
                                .black.opacity(0.10)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 1
                    )
            }
    }
}

private struct LiquidCapsuleButtonStyle: ButtonStyle {
    let isProminent: Bool

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.callout.weight(.semibold))
            .foregroundStyle(isProminent ? .white : .primary)
            .padding(.horizontal, 14)
            .padding(.vertical, 9)
            .background {
                Capsule()
                    .fill(isProminent ? AnyShapeStyle(Color.accentColor.gradient) : AnyShapeStyle(.ultraThinMaterial))
                    .overlay {
                        Capsule()
                            .fill(.white.opacity(configuration.isPressed ? 0.18 : 0.08))
                    }
            }
            .overlay {
                Capsule()
                    .stroke(.white.opacity(0.36), lineWidth: 1)
            }
            .shadow(color: Color.accentColor.opacity(isProminent ? 0.24 : 0), radius: 12, x: 0, y: 7)
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.snappy(duration: 0.18), value: configuration.isPressed)
    }
}

private struct LiquidIconButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled
    var isActive = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(isActive ? Color.accentColor : Color.primary.opacity(isEnabled ? 0.78 : 0.28))
            .background {
                Circle()
                    .fill(.ultraThinMaterial)
                    .overlay {
                        Circle()
                            .fill(isActive ? Color.accentColor.opacity(0.16) : Color.white.opacity(0.08))
                    }
            }
            .overlay {
                Circle()
                    .stroke(.white.opacity(isEnabled ? 0.36 : 0.14), lineWidth: 1)
            }
            .shadow(color: isActive ? Color.accentColor.opacity(0.18) : .black.opacity(0.06), radius: 10, x: 0, y: 6)
            .opacity(isEnabled ? 1 : 0.52)
            .scaleEffect(configuration.isPressed ? 0.94 : 1)
            .animation(.snappy(duration: 0.16), value: configuration.isPressed)
    }
}

private struct LiquidPlayButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(.white)
            .background {
                Circle()
                    .fill(Color.accentColor.gradient)
                    .overlay {
                        Circle()
                            .fill(.white.opacity(configuration.isPressed ? 0.22 : 0.10))
                    }
                    .overlay(alignment: .topLeading) {
                        Circle()
                            .fill(.white.opacity(0.24))
                            .scaleEffect(0.52)
                            .offset(x: -14, y: -14)
                            .blur(radius: 7)
                    }
            }
            .overlay {
                Circle()
                    .stroke(.white.opacity(0.48), lineWidth: 1)
            }
            .shadow(color: Color.accentColor.opacity(isEnabled ? 0.36 : 0), radius: 22, x: 0, y: 12)
            .opacity(isEnabled ? 1 : 0.52)
            .scaleEffect(configuration.isPressed ? 0.95 : 1)
            .animation(.snappy(duration: 0.16), value: configuration.isPressed)
    }
}

private func format(_ seconds: Double) -> String {
    guard seconds.isFinite, seconds > 0 else { return "0:00" }
    let totalSeconds = Int(seconds.rounded())
    return "\(totalSeconds / 60):\(String(format: "%02d", totalSeconds % 60))"
}

private var platformBackground: Color {
    #if os(macOS)
    Color(nsColor: .windowBackgroundColor)
    #else
    Color(uiColor: .systemBackground)
    #endif
}

private var primaryToolbarPlacement: ToolbarItemPlacement {
    #if os(macOS)
    return .primaryAction
    #else
    return .topBarTrailing
    #endif
}
