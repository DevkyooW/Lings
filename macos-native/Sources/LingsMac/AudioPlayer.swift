import Foundation
import AVFoundation
import Combine

@MainActor
final class AudioPlayerEngine: ObservableObject {
    @Published var activeItemId: Int64?
    @Published var activeName: String = "—"
    @Published var activeMeta: String = "—"
    @Published var isPlaying: Bool = false
    @Published var currentTime: Double = 0
    @Published var duration: Double = 0
    @Published var volume: Float = 0.8 {
        didSet { player?.volume = volume }
    }
    @Published var autoPlay: Bool = false

    var onTrackEnded: (() -> Void)?

    private var player: AVPlayer?
    private var timeObserver: Any?
    private var endObserver: NSObjectProtocol?

    func play(item: AudioItem) {
        guard item.pathExists else { return }

        if activeItemId == item.id, let player = player {
            if isPlaying {
                player.pause()
                isPlaying = false
            } else {
                if duration > 0 && currentTime >= duration - 0.05 {
                    player.seek(to: .zero)
                }
                player.play()
                isPlaying = true
            }
            return
        }

        stop(clearDisplay: false)

        let url = URL(fileURLWithPath: item.path)
        let playerItem = AVPlayerItem(url: url)
        let newPlayer = AVPlayer(playerItem: playerItem)
        newPlayer.volume = volume

        self.player = newPlayer
        self.activeItemId = item.id
        self.activeName = item.name
        self.activeMeta = "\(item.ext.uppercased()) · \(item.library)"
        self.currentTime = 0
        self.duration = item.duration

        let interval = CMTime(seconds: 0.1, preferredTimescale: 600)
        timeObserver = newPlayer.addPeriodicTimeObserver(forInterval: interval, queue: .main) { [weak self] time in
            Task { @MainActor in
                guard let self = self else { return }
                let secs = CMTimeGetSeconds(time)
                if secs.isFinite && secs >= 0 {
                    self.currentTime = secs
                }
                if let dur = self.player?.currentItem?.duration {
                    let d = CMTimeGetSeconds(dur)
                    if d.isFinite && d > 0 {
                        self.duration = d
                    }
                }
            }
        }

        endObserver = NotificationCenter.default.addObserver(
            forName: .AVPlayerItemDidPlayToEndTime,
            object: playerItem,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                guard let self = self else { return }
                self.isPlaying = false
                if self.autoPlay {
                    self.onTrackEnded?()
                }
            }
        }

        newPlayer.play()
        isPlaying = true
    }

    func togglePlay(fallbackItem: AudioItem?) {
        if let player = player, activeItemId != nil {
            if isPlaying {
                player.pause()
                isPlaying = false
            } else {
                if duration > 0 && currentTime >= duration - 0.05 {
                    player.seek(to: .zero)
                }
                player.play()
                isPlaying = true
            }
        } else if let item = fallbackItem {
            play(item: item)
        }
    }

    func seek(to fraction: Double) {
        guard let player = player, duration > 0 else { return }
        let target = CMTime(seconds: duration * min(max(fraction, 0), 1), preferredTimescale: 600)
        player.seek(to: target, toleranceBefore: .zero, toleranceAfter: .zero)
        currentTime = duration * min(max(fraction, 0), 1)
    }

    func stop(clearDisplay: Bool = true) {
        if let obs = timeObserver, let player = player {
            player.removeTimeObserver(obs)
        }
        timeObserver = nil
        if let endObs = endObserver {
            NotificationCenter.default.removeObserver(endObs)
        }
        endObserver = nil
        player?.pause()
        player?.replaceCurrentItem(with: nil)
        player = nil
        isPlaying = false
        if clearDisplay {
            activeItemId = nil
            activeName = "—"
            activeMeta = "—"
            currentTime = 0
            duration = 0
        }
    }
}
