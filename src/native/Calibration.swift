import SwiftUI

// Lives in a dedicated helper. None of these utterances enter the conversation.
final class Calibration: NSObject, ObservableObject, NSWindowDelegate {
  private var window: NSWindow?
  let path: String
  let first: Bool
  var begin: () -> Void = {}
  var resetCapture: () -> Void = {}
  private var profile = VoiceProfile()
  @Published var index = -1
  @Published var takes = [VoiceSample]()
  @Published var status = ""
  @Published var feedback = ""
  @Published var busy = false
  var collecting: Bool { VoiceProfile.phrases.indices.contains(index) }
  var count: Int { profile.samples.count }
  init(path: String, first: Bool) {
    self.path = path
    self.first = first
  }
  func show() {
    let panel = NSWindow(
      contentRect: NSRect(x: 0, y: 0, width: 480, height: 340),
      styleMask: [.titled, .closable], backing: .buffered, defer: false)
    panel.isReleasedWhenClosed = false
    panel.title = "Voice Bridge"
    panel.delegate = self
    panel.contentView = NSHostingView(rootView: SetupView(model: self))
    panel.center()
    panel.level = .floating
    window = panel
    NSApp.activate(ignoringOtherApps: true)
    panel.makeKeyAndOrderFront(nil)
  }
  func windowWillClose(_ notification: Notification) { emit("setup", "cancelled") }
  func start() {
    index = 0
    begin()
  }
  func next(skip: Bool) {
    if !skip { profile.samples[VoiceProfile.phrases[index]] = takes }
    takes = []
    feedback = ""
    index += 1
    if skip || !collecting { resetCapture() }
  }
  func retry() {
    takes = []
    feedback = ""
    resetCapture()
  }
  func accept(_ sample: VoiceSample?, transcript: String) {
    busy = false
    status = "Listening"
    guard collecting else { return }
    let phrase = VoiceProfile.phrases[index]
    guard let sample, VoiceProfile.plausible(transcript, for: phrase) else {
      let heard = String(transcript.prefix(34))
      feedback =
        heard.isEmpty
        ? "Try again in a quiet place." : "Heard “\(heard)” · Say just the command again."
      return
    }
    guard takes.allSatisfy({ sample.distance(to: $0) < 0.38 }) else {
      feedback = "That sounded different. Try again at your usual pace."
      return
    }
    takes.append(sample)
    feedback = "Captured · Say it again after a short pause."
    if takes.count == 3 { next(skip: false) }
  }
  func save(skip: Bool) {
    do {
      if !skip || (first && !FileManager.default.fileExists(atPath: path)) {
        try (skip ? VoiceProfile() : profile).save(path)
      }
      emit("setup", skip ? (first ? "skipped" : "cancelled") : "saved")
    } catch {
      emit("error", "Could not save the local voice profile.")
    }
  }
}

private struct SetupView: View {
  @ObservedObject var model: Calibration
  var body: some View {
    VStack(spacing: 14) {
      Spacer(minLength: 0)
      if model.index < 0 {
        Image(systemName: "waveform").font(.system(size: 38)).foregroundStyle(Color.accentColor)
        Text("Personalize voice commands").font(.title.bold())
        Text(
          "Say each of five commands three times. Use your usual microphone and speak naturally.")
        Text(
          "Practice stays out of chat. Only sound features and hashes of recognized phrases are saved on this Mac. No recordings are kept."
        ).foregroundStyle(.secondary)
      } else if model.collecting {
        Text(
          "Command \(model.index+1) of \(VoiceProfile.phrases.count)   ·   Take \(model.takes.count+1) of 3"
        )
        .foregroundStyle(.secondary)
        ProgressView(
          value: Double(model.index * 3 + model.takes.count),
          total: Double(VoiceProfile.phrases.count * 3))
        Text(VoiceProfile.phrases[model.index]).font(.system(size: 36, weight: .semibold))
        Label(model.status, systemImage: "mic.fill").foregroundStyle(Color.accentColor)
        Text(
          model.feedback.isEmpty
            ? "Say the phrase once, then wait for the next prompt." : model.feedback
        )
        .frame(height: 42)
      } else {
        Image(systemName: "checkmark.circle").font(.system(size: 40)).foregroundStyle(
          Color.accentColor)
        Text("\(model.count) of \(VoiceProfile.phrases.count) commands trained").font(.title.bold())
        Text("Say trained commands on their own. Other speech still uses the regular recognizer.")
        if !model.first {
          Text("Saving replaces your previous profile.").foregroundStyle(.secondary)
        }
      }
      Spacer(minLength: 0)
      Divider()
      HStack {
        Button(model.first ? "Skip setup" : "Cancel") { model.save(skip: true) }
        Spacer()
        if model.index < 0 {
          Button("Begin") { model.start() }.keyboardShortcut(.defaultAction)
        } else if model.collecting {
          Button("Start over") { model.retry() }.disabled(model.busy || model.takes.isEmpty)
          Button("Skip command") { model.next(skip: true) }.disabled(model.busy)
        } else {
          Button(model.first ? "Save and continue" : "Save profile") { model.save(skip: false) }
            .disabled(model.count == 0).keyboardShortcut(.defaultAction)
        }
      }
    }.multilineTextAlignment(.center).padding(26).frame(width: 480, height: 340)
  }
}
