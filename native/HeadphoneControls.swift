import AppKit
import CoreMotion
import MediaPlayer

// One instance per matched audio route. All state changes are on the main queue.
final class HeadphoneControls {
  private let presses: Bool
  private var targets: [(MPRemoteCommand, Any)] = []
  private var motion: CMHeadphoneMotionManager?
  private var detector = TiltDetector()
  private var lastPress = -Double.infinity
  private let handle: (String) -> Void

  init(mode: String, handle: @escaping (String) -> Void) {
    self.handle = handle
    presses = mode == "presses" || mode == "both"
    if mode == "tilts" || mode == "both" { startMotion() }
  }

  private func registerMediaCommands() {
    let center = MPRemoteCommandCenter.shared()
    let bindings = [
      (center.togglePlayPauseCommand, "toggle"),
      (center.playCommand, "play"), (center.pauseCommand, "pause"),
      (center.nextTrackCommand, "next"), (center.previousTrackCommand, "previous"),
    ]
    for (command, name) in bindings {
      command.isEnabled = true
      let target = command.addTarget { [weak self] _ in
        DispatchQueue.main.async { [weak self] in
          guard let self, !self.targets.isEmpty else { return }
          // Ignore duplicate reports of a single resolved media command.
          let now = ProcessInfo.processInfo.systemUptime
          guard now - self.lastPress >= 0.18 else { return }
          self.lastPress = now
          self.handle(name)
        }
        return .success
      }
      targets.append((command, target))
    }
    emit("controls", "Media commands registered")
  }

  // Avoid taking media focus while listening or when Music is open.
  func yieldToMusic() {
    if !targets.isEmpty && musicOpen { releaseMedia() }
  }
  private var musicOpen: Bool {
    !NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.Music").isEmpty
  }
  func playback(_ playing: Bool) {
    guard presses else { return }
    if musicOpen {
      releaseMedia()
      return
    }
    if playing && targets.isEmpty { registerMediaCommands() }
    guard !targets.isEmpty else { return }
    let center = MPNowPlayingInfoCenter.default()
    // Never expose the transcript in Control Center or on the lock screen.
    center.nowPlayingInfo = [
      MPMediaItemPropertyTitle: "Research Voice Bridge",
      MPNowPlayingInfoPropertyPlaybackRate: playing ? 1.0 : 0.0,
    ]
    center.playbackState = playing ? .playing : .paused
  }

  private func startMotion() {
    let manager = CMHeadphoneMotionManager()
    let auth = CMHeadphoneMotionManager.authorizationStatus()
    guard auth != .denied && auth != .restricted else {
      emit("controls", "Motion permission denied. Check Privacy & Security.")
      return
    }
    guard manager.isDeviceMotionAvailable else {
      emit("controls", "Headphone motion unavailable. Check headphones and restart voice mode.")
      return
    }
    motion = manager
    manager.startDeviceMotionUpdates(to: .main) { [weak self] sample, error in
      guard let self, self.motion != nil else { return }
      if let error {
        self.motion?.stopDeviceMotionUpdates()
        self.motion = nil
        emit("controls", "Motion unavailable: " + error.localizedDescription)
        return
      }
      guard let sample else { return }
      let g = sample.gravity
      if let event = self.detector.sample(x: g.x, y: g.y, z: g.z, time: sample.timestamp) {
        self.handle(event)
      }
    }
    emit("controls", "Headphone motion requested")
  }

  func detach() {
    motion?.stopDeviceMotionUpdates()
    motion = nil
    releaseMedia()
  }
  func releaseMedia() {
    guard !targets.isEmpty else { return }
    for (command, target) in targets {
      command.removeTarget(target)
      command.isEnabled = false
    }
    targets.removeAll()
    MPNowPlayingInfoCenter.default().playbackState = .stopped
    MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
  }
}
