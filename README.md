# iCloud Music Player

原生 SwiftUI 音乐播放器，包含 iOS/iPadOS 与 macOS 两个 target。它通过系统文件选择器打开 iCloud Drive 中的音频文件，并用 `AVPlayer` 播放。

## 生成工程

```sh
xcodegen generate
open iCloudMusicPlayer.xcodeproj
```

## 支持范围

- iPhone、iPad：从系统文件选择器选择 iCloud Drive、文件 App 或本机音频文件。
- Mac：从打开面板选择用户授权的音频文件。
- 支持最近播放记录，使用 security-scoped bookmark 在 macOS 保持访问权限。

## 注意

该应用播放用户从 iCloud Drive / 文件 App 选择的音频文件，不直接读取 Apple Music 订阅曲库或受 DRM 保护的音乐。
