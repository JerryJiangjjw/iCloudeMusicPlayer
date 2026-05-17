import AVFoundation
import Foundation
import UniformTypeIdentifiers

#if os(iOS)
import MediaPlayer
#endif

struct Track: Identifiable, Equatable {
    let url: URL

    var id: String { url.path }
    var title: String { url.deletingPathExtension().lastPathComponent }
}

struct RecentFolder: Identifiable, Codable, Equatable {
    let id: UUID
    let title: String
    let bookmarkData: Data

    init(id: UUID = UUID(), title: String, bookmarkData: Data) {
        self.id = id
        self.title = title
        self.bookmarkData = bookmarkData
    }
}

@MainActor
final class AudioPlayerModel: ObservableObject {
    @Published private(set) var currentTitle = "未选择音乐"
    @Published private(set) var currentURL: URL?
    @Published private(set) var currentFolderTitle = "未选择目录"
    @Published private(set) var isPlaying = false
    @Published private(set) var duration: Double = 0
    @Published private(set) var currentTime: Double = 0
    @Published private(set) var tracks: [Track] = []
    @Published private(set) var currentTrackIndex: Int?
    @Published private(set) var recentFolders: [RecentFolder] = []
    @Published var isSingleTrackLoopEnabled = false
    @Published var errorMessage: String?

    private var player: AVPlayer?
    private var timeObserver: Any?
    private var endObserver: NSObjectProtocol?
    private var securityScopedFolderURL: URL?
    private var securityScopedFileURLs: [URL] = []
    private let recentFoldersKey = "recentFolders"

    #if os(iOS)
    private var remoteCommandTargets: [Any] = []
    #endif

    init() {
        loadRecentFolders()
        configureAudioSession()
        configureRemoteCommandCenter()
    }

    var canPlayPrevious: Bool {
        guard let currentTrackIndex else { return false }
        return currentTrackIndex > 0
    }

    var canPlayNext: Bool {
        guard let currentTrackIndex else { return false }
        return currentTrackIndex < tracks.count - 1
    }

    var canStartPlayback: Bool {
        currentURL != nil || !tracks.isEmpty
    }

    func openSelection(urls: [URL]) {
        guard !urls.isEmpty else { return }

        if urls.count == 1, isDirectory(urls[0]) {
            openFolder(url: urls[0])
            return
        }

        openFiles(urls: urls.filter { !isDirectory($0) })
    }

    func openFolder(url: URL) {
        errorMessage = nil

        Task {
            do {
                let folderURL = try prepareFolderAccess(url)
                let scannedTracks = try await scanTracks(in: folderURL)

                guard !scannedTracks.isEmpty else {
                    await MainActor.run {
                        tracks = []
                        currentTrackIndex = nil
                        currentURL = nil
                        currentTitle = "未找到音乐"
                        currentFolderTitle = folderURL.lastPathComponent
                        resetPlayback()
                        errorMessage = "这个目录里没有找到可播放的音频文件。"
                        saveRecentFolder(folderURL)
                    }
                    return
                }

                await MainActor.run {
                    tracks = scannedTracks
                    currentTrackIndex = nil
                    currentURL = nil
                    currentTitle = "选择歌曲开始播放"
                    currentTime = 0
                    duration = 0
                    currentFolderTitle = folderURL.lastPathComponent
                    resetPlayback()
                    saveRecentFolder(folderURL)
                }
            } catch {
                await MainActor.run {
                    errorMessage = error.localizedDescription
                }
            }
        }
    }

    func openFiles(urls: [URL]) {
        errorMessage = nil

        do {
            let audioURLs = try prepareFileAccess(urls)
            guard !audioURLs.isEmpty else {
                errorMessage = "没有找到可播放的音频文件。"
                return
            }

            tracks = audioURLs
                .sorted { $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent) == .orderedAscending }
                .map(Track.init(url:))
            currentTrackIndex = nil
            currentURL = nil
            currentTitle = "选择歌曲开始播放"
            currentFolderTitle = audioURLs.count == 1 ? "单个文件" : "已选择 \(audioURLs.count) 个文件"
            currentTime = 0
            duration = 0
            resetPlayback()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func playTrack(_ track: Track) {
        guard let index = tracks.firstIndex(of: track) else { return }
        playTrack(at: index)
    }

    func playPrevious() {
        guard let currentTrackIndex, currentTrackIndex > 0 else { return }
        playTrack(at: currentTrackIndex - 1)
    }

    func playNext() {
        guard let currentTrackIndex, currentTrackIndex < tracks.count - 1 else { return }
        playTrack(at: currentTrackIndex + 1)
    }

    func playPause() {
        guard let player else {
            if !tracks.isEmpty {
                playTrack(at: currentTrackIndex ?? 0)
            }
            return
        }
        if isPlaying {
            player.pause()
            isPlaying = false
        } else {
            configureAudioSession()
            player.play()
            isPlaying = true
        }
        updateNowPlayingInfo()
    }

    func seek(to value: Double) {
        guard let player else { return }
        let time = CMTime(seconds: value, preferredTimescale: 600)
        player.seek(to: time)
        currentTime = value
        updateNowPlayingInfo()
    }

    func reopen(folder: RecentFolder) {
        do {
            var isStale = false
            let url = try URL(
                resolvingBookmarkData: folder.bookmarkData,
                options: bookmarkResolveOptions,
                relativeTo: nil,
                bookmarkDataIsStale: &isStale
            )
            openFolder(url: url)
        } catch {
            errorMessage = "无法重新打开这个目录，请重新从 iCloud Drive 选择。"
        }
    }

    func removeRecentFolder(_ folder: RecentFolder) {
        recentFolders.removeAll { $0.id == folder.id }
        persistRecentFolders()
    }

    func toggleSingleTrackLoop() {
        isSingleTrackLoopEnabled.toggle()
    }

    private func playTrack(at index: Int) {
        guard tracks.indices.contains(index) else { return }
        currentTrackIndex = index

        Task {
            do {
                let playableURL = try await prepareForPlayback(tracks[index].url)
                await MainActor.run {
                    startPlayback(from: playableURL)
                }
            } catch {
                await MainActor.run {
                    errorMessage = error.localizedDescription
                }
            }
        }
    }

    private func startPlayback(from url: URL) {
        configureAudioSession()

        if let timeObserver, let player {
            player.removeTimeObserver(timeObserver)
            self.timeObserver = nil
        }
        if let endObserver {
            NotificationCenter.default.removeObserver(endObserver)
            self.endObserver = nil
        }

        currentURL = url
        currentTitle = url.deletingPathExtension().lastPathComponent
        currentTime = 0
        duration = 0
        updateRemoteCommandAvailability()

        let item = AVPlayerItem(url: url)
        let player = AVPlayer(playerItem: item)
        self.player = player

        timeObserver = player.addPeriodicTimeObserver(
            forInterval: CMTime(seconds: 0.5, preferredTimescale: 600),
            queue: .main
        ) { [weak self] time in
            guard let self else { return }
            Task { @MainActor in
                let oldDuration = self.duration
                self.currentTime = time.seconds.isFinite ? time.seconds : 0
                if let itemDuration = self.player?.currentItem?.duration.seconds,
                   itemDuration.isFinite,
                   itemDuration > 0 {
                    self.duration = itemDuration
                }
                if oldDuration != self.duration {
                    self.updateNowPlayingInfo()
                }
            }
        }

        endObserver = NotificationCenter.default.addObserver(
            forName: .AVPlayerItemDidPlayToEndTime,
            object: item,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                guard let self else { return }
                if self.isSingleTrackLoopEnabled {
                    self.player?.seek(to: .zero)
                    self.player?.play()
                    self.currentTime = 0
                    self.isPlaying = true
                    self.updateNowPlayingInfo()
                } else if self.canPlayNext {
                    self.playNext()
                } else {
                    self.isPlaying = false
                    self.currentTime = 0
                    self.updateNowPlayingInfo()
                }
            }
        }

        player.play()
        isPlaying = true
        updateNowPlayingInfo()
    }

    private func prepareFolderAccess(_ url: URL) throws -> URL {
        stopFileAccess()
        securityScopedFolderURL?.stopAccessingSecurityScopedResource()
        if url.startAccessingSecurityScopedResource() {
            securityScopedFolderURL = url
        } else {
            securityScopedFolderURL = nil
        }

        var isDirectory: ObjCBool = false
        guard FileManager.default.fileExists(atPath: url.path, isDirectory: &isDirectory),
              isDirectory.boolValue else {
            throw PlayerError.notAFolder
        }
        return url
    }

    private func prepareFileAccess(_ urls: [URL]) throws -> [URL] {
        securityScopedFolderURL?.stopAccessingSecurityScopedResource()
        securityScopedFolderURL = nil
        stopFileAccess()

        var playableURLs: [URL] = []
        for url in urls {
            if url.startAccessingSecurityScopedResource() {
                securityScopedFileURLs.append(url)
            }

            let values = try url.resourceValues(forKeys: [.isRegularFileKey, .typeIdentifierKey])
            guard values.isRegularFile == true,
                  isAudioFile(url, typeIdentifier: values.typeIdentifier) else {
                continue
            }
            playableURLs.append(url)
        }

        return playableURLs
    }

    private func resetPlayback() {
        let oldPlayer = player
        oldPlayer?.pause()
        player = nil
        if let timeObserver, let oldPlayer {
            oldPlayer.removeTimeObserver(timeObserver)
            self.timeObserver = nil
        }
        if let endObserver {
            NotificationCenter.default.removeObserver(endObserver)
            self.endObserver = nil
        }
        isPlaying = false
        clearNowPlayingInfo()
    }

    private func stopFileAccess() {
        securityScopedFileURLs.forEach { $0.stopAccessingSecurityScopedResource() }
        securityScopedFileURLs.removeAll()
    }

    private func prepareForPlayback(_ url: URL) async throws -> URL {
        try await downloadIfNeeded(url)
        return url
    }

    private func scanTracks(in folderURL: URL) async throws -> [Track] {
        try await Task.detached(priority: .userInitiated) {
            let keys: Set<URLResourceKey> = [
                .isDirectoryKey,
                .isRegularFileKey,
                .isHiddenKey,
                .typeIdentifierKey
            ]
            let options: FileManager.DirectoryEnumerationOptions = [
                .skipsHiddenFiles,
                .skipsPackageDescendants
            ]

            guard let enumerator = FileManager.default.enumerator(
                at: folderURL,
                includingPropertiesForKeys: Array(keys),
                options: options
            ) else {
                throw PlayerError.folderScanFailed
            }

            var results: [Track] = []
            while let fileURL = enumerator.nextObject() as? URL {
                let values = try fileURL.resourceValues(forKeys: keys)
                if values.isHidden == true || values.isDirectory == true {
                    continue
                }
                guard values.isRegularFile == true, isAudioFile(fileURL, typeIdentifier: values.typeIdentifier) else {
                    continue
                }
                results.append(Track(url: fileURL))
            }

            return results.sorted {
                $0.url.lastPathComponent.localizedStandardCompare($1.url.lastPathComponent) == .orderedAscending
            }
        }.value
    }

    private func downloadIfNeeded(_ url: URL) async throws {
        let values = try url.resourceValues(forKeys: [
            .isUbiquitousItemKey,
            .ubiquitousItemDownloadingStatusKey
        ])

        guard values.isUbiquitousItem == true else { return }

        let status = values.ubiquitousItemDownloadingStatus
        if status == .current || status == .downloaded { return }

        try FileManager.default.startDownloadingUbiquitousItem(at: url)
        try await waitForICloudDownload(url)
    }

    private func waitForICloudDownload(_ url: URL) async throws {
        for _ in 0..<120 {
            let values = try url.resourceValues(forKeys: [.ubiquitousItemDownloadingStatusKey])
            if values.ubiquitousItemDownloadingStatus == .current ||
                values.ubiquitousItemDownloadingStatus == .downloaded {
                return
            }
            try await Task.sleep(for: .seconds(0.5))
        }
        throw PlayerError.iCloudDownloadTimedOut
    }

    private func saveRecentFolder(_ url: URL) {
        do {
            let bookmark = try url.bookmarkData(options: bookmarkCreateOptions)
            let folder = RecentFolder(title: url.lastPathComponent, bookmarkData: bookmark)
            recentFolders.removeAll { $0.title == folder.title }
            recentFolders.insert(folder, at: 0)
            recentFolders = Array(recentFolders.prefix(10))
            persistRecentFolders()
        } catch {
            errorMessage = "已能播放，但无法保存最近目录。"
        }
    }

    private func loadRecentFolders() {
        guard let data = UserDefaults.standard.data(forKey: recentFoldersKey) else { return }
        recentFolders = (try? JSONDecoder().decode([RecentFolder].self, from: data)) ?? []
    }

    private func persistRecentFolders() {
        guard let data = try? JSONEncoder().encode(recentFolders) else { return }
        UserDefaults.standard.set(data, forKey: recentFoldersKey)
    }

    private func configureAudioSession() {
        #if os(iOS)
        do {
            try AVAudioSession.sharedInstance().setCategory(.playback, mode: .default)
            try AVAudioSession.sharedInstance().setActive(true)
        } catch {
            errorMessage = "无法配置音频播放会话。"
        }
        #endif
    }

    private func configureRemoteCommandCenter() {
        #if os(iOS)
        UIApplication.shared.beginReceivingRemoteControlEvents()

        let commandCenter = MPRemoteCommandCenter.shared()

        remoteCommandTargets.append(commandCenter.playCommand.addTarget { [weak self] _ in
            Task { @MainActor in
                guard let self, !self.isPlaying else { return }
                self.playPause()
            }
            return .success
        })

        remoteCommandTargets.append(commandCenter.pauseCommand.addTarget { [weak self] _ in
            Task { @MainActor in
                guard let self, self.isPlaying else { return }
                self.playPause()
            }
            return .success
        })

        remoteCommandTargets.append(commandCenter.togglePlayPauseCommand.addTarget { [weak self] _ in
            Task { @MainActor in
                self?.playPause()
            }
            return .success
        })

        remoteCommandTargets.append(commandCenter.previousTrackCommand.addTarget { [weak self] _ in
            Task { @MainActor in
                self?.playPrevious()
            }
            return .success
        })

        remoteCommandTargets.append(commandCenter.nextTrackCommand.addTarget { [weak self] _ in
            Task { @MainActor in
                self?.playNext()
            }
            return .success
        })

        remoteCommandTargets.append(commandCenter.changePlaybackPositionCommand.addTarget { [weak self] event in
            guard let event = event as? MPChangePlaybackPositionCommandEvent else {
                return .commandFailed
            }
            Task { @MainActor in
                self?.seek(to: event.positionTime)
            }
            return .success
        })

        commandCenter.stopCommand.isEnabled = false
        updateRemoteCommandAvailability()
        #endif
    }

    private func updateRemoteCommandAvailability() {
        #if os(iOS)
        let commandCenter = MPRemoteCommandCenter.shared()
        commandCenter.playCommand.isEnabled = true
        commandCenter.pauseCommand.isEnabled = true
        commandCenter.togglePlayPauseCommand.isEnabled = true
        commandCenter.previousTrackCommand.isEnabled = canPlayPrevious
        commandCenter.nextTrackCommand.isEnabled = canPlayNext
        commandCenter.changePlaybackPositionCommand.isEnabled = currentURL != nil
        #endif
    }

    private func updateNowPlayingInfo() {
        #if os(iOS)
        guard currentURL != nil else {
            clearNowPlayingInfo()
            return
        }

        var info: [String: Any] = [
            MPMediaItemPropertyTitle: currentTitle,
            MPMediaItemPropertyAlbumTitle: currentFolderTitle,
            MPNowPlayingInfoPropertyElapsedPlaybackTime: currentTime,
            MPNowPlayingInfoPropertyPlaybackRate: isPlaying ? 1.0 : 0.0,
            MPNowPlayingInfoPropertyDefaultPlaybackRate: 1.0
        ]

        if duration > 0 {
            info[MPMediaItemPropertyPlaybackDuration] = duration
        }

        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
        updateRemoteCommandAvailability()
        #endif
    }

    private func clearNowPlayingInfo() {
        #if os(iOS)
        MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
        updateRemoteCommandAvailability()
        #endif
    }
}

private enum PlayerError: LocalizedError {
    case folderScanFailed
    case iCloudDownloadTimedOut
    case notAFolder

    var errorDescription: String? {
        switch self {
        case .folderScanFailed:
            "无法读取这个目录。"
        case .iCloudDownloadTimedOut:
            "iCloud 文件下载超时，请确认网络可用后重试。"
        case .notAFolder:
            "请选择一个目录。"
        }
    }
}

private func isDirectory(_ url: URL) -> Bool {
    var isDirectory: ObjCBool = false
    return FileManager.default.fileExists(atPath: url.path, isDirectory: &isDirectory) && isDirectory.boolValue
}

private func isAudioFile(_ url: URL, typeIdentifier: String?) -> Bool {
    if let typeIdentifier,
       let type = UTType(typeIdentifier),
       type.conforms(to: .audio) {
        return true
    }

    guard let type = UTType(filenameExtension: url.pathExtension) else {
        return false
    }
    return type.conforms(to: .audio)
}

private var bookmarkCreateOptions: URL.BookmarkCreationOptions {
    #if os(macOS)
    return [.withSecurityScope]
    #else
    return []
    #endif
}

private var bookmarkResolveOptions: URL.BookmarkResolutionOptions {
    #if os(macOS)
    return [.withSecurityScope]
    #else
    return []
    #endif
}
