import SwiftUI
import AVFoundation
import MediaPlayer
import SwiftData

struct BackgroundAudioView: View {
    @Environment(\.modelContext) private var modelContext
    @StateObject private var audioManager = BackgroundAudioManager()
    @State private var showingAlert = false
    @State private var alertMessage = ""
    @State private var showingInstructions = false
    @State private var selectedDuration: TimeInterval = 60
    
    var body: some View {
        NavigationView {
            VStack {
                ScrollView {
                    VStack(spacing: 20) {
                        VStack(alignment: .leading, spacing: 15) {
                            Text("Audio Playback Status")
                                .font(.headline)
                            
                            HStack {
                                Image(systemName: audioManager.isPlaying ? "speaker.wave.3.fill" : "speaker.slash.fill")
                                    .font(.largeTitle)
                                    .foregroundColor(audioManager.isPlaying ? .green : .gray)
                                
                                VStack(alignment: .leading) {
                                    Text(audioManager.isPlaying ? "Playing" : "Stopped")
                                        .font(.headline)
                                    Text(audioManager.currentTrackName)
                                        .font(.caption)
                                        .foregroundColor(.secondary)
                                }
                                
                                Spacer()
                            }
                            .padding()
                            .background(audioManager.isPlaying ? Color.green.opacity(0.1) : Color.gray.opacity(0.1))
                            .cornerRadius(10)
                            
                            if audioManager.isPlaying {
                                VStack(alignment: .leading, spacing: 10) {
                                    Text("Playback Time")
                                        .font(.caption)
                                        .foregroundColor(.secondary)
                                    
                                    ProgressView(value: audioManager.playbackProgress)
                                    
                                    HStack {
                                        Text(formatTime(audioManager.currentTime))
                                            .font(.caption)
                                        Spacer()
                                        Text(formatTime(audioManager.duration))
                                            .font(.caption)
                                    }
                                }
                                .padding()
                                .background(Color.blue.opacity(0.1))
                                .cornerRadius(10)
                            }
                        }
                        
                        VStack(alignment: .leading, spacing: 10) {
                            Text("Tone Duration")
                                .font(.headline)
                            
                            Picker("Duration", selection: $selectedDuration) {
                                Text("30 seconds").tag(TimeInterval(30))
                                Text("1 minute").tag(TimeInterval(60))
                                Text("2 minutes").tag(TimeInterval(120))
                                Text("5 minutes").tag(TimeInterval(300))
                                Text("10 minutes").tag(TimeInterval(600))
                            }
                            .pickerStyle(SegmentedPickerStyle())
                            
                            Text("Selected: \(formatTime(selectedDuration))")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                        .padding()
                        .background(Color.gray.opacity(0.1))
                        .cornerRadius(10)
                        
                        VStack(alignment: .leading, spacing: 10) {
                            Text("Background Audio Controls")
                                .font(.headline)
                            
                            HStack(spacing: 15) {
                                Button(action: {
                                    audioManager.playAudio(duration: selectedDuration)
                                    Task {
                                        await logEvent(
                                            type: .audioPlayback,
                                            status: .running,
                                            details: "User started audio playback for \(Int(selectedDuration)) seconds"
                                        )
                                    }
                                    
                                    // Start periodic logging
                                    audioManager.startPeriodicLogging { message in
                                        Task {
                                            await self.logEvent(
                                                type: .audioPlayback,
                                                status: .running,
                                                details: message
                                            )
                                        }
                                    }
                                }) {
                                    Label("Play", systemImage: "play.fill")
                                        .frame(maxWidth: .infinity)
                                }
                                .buttonStyle(.borderedProminent)
                                .disabled(audioManager.isPlaying)
                                
                                Button(action: {
                                    audioManager.pauseAudio()
                                    Task {
                                        await logEvent(
                                            type: .audioPlayback,
                                            status: .scheduled,
                                            details: "User paused audio playback"
                                        )
                                    }
                                }) {
                                    Label("Pause", systemImage: "pause.fill")
                                        .frame(maxWidth: .infinity)
                                }
                                .buttonStyle(.bordered)
                                .disabled(!audioManager.isPlaying)
                            }
                            
                            Button(action: {
                                audioManager.stopAudio()
                                audioManager.stopPeriodicLogging()
                                Task {
                                    await logEvent(
                                        type: .audioPlayback,
                                        status: .completed,
                                        details: "User stopped audio playback"
                                    )
                                }
                            }) {
                                Label("Stop", systemImage: "stop.fill")
                                    .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(.bordered)
                            .foregroundColor(.red)
                            .disabled(!audioManager.isPlaying)
                        }
                        .padding()
                        .background(Color.gray.opacity(0.1))
                        .cornerRadius(10)
                        
                        VStack(alignment: .leading, spacing: 10) {
                            Text("Background Capabilities")
                                .font(.headline)
                            
                            FeatureRow(
                                title: "Continue Playing",
                                description: "Audio continues when app goes to background",
                                isEnabled: true
                            )
                            
                            FeatureRow(
                                title: "Lock Screen Controls",
                                description: "Control playback from lock screen",
                                isEnabled: audioManager.isPlaying
                            )
                            
                            FeatureRow(
                                title: "Interruption Handling",
                                description: "Resume after phone calls",
                                isEnabled: true
                            )
                        }
                        .padding()
                        .background(Color.gray.opacity(0.1))
                        .cornerRadius(10)
                        
                        Text("Note: Play audio and then minimize the app to test background playback. You can control playback from the lock screen or Control Center.")
                            .font(.caption)
                            .foregroundColor(.secondary)
                            .padding()
                            .background(Color.yellow.opacity(0.1))
                            .cornerRadius(10)
                    }
                    .padding()
                }
                
                Divider()
                
                EventHistoryView(eventType: .audioPlayback)
                    .frame(maxHeight: 200)
            }
            .navigationTitle("Background Audio")
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button(action: { showingInstructions = true }) {
                        Image(systemName: "questionmark.circle")
                    }
                }
            }
            .sheet(isPresented: $showingInstructions) {
                InstructionsView(
                    title: "How to Test Background Audio",
                    instructions: backgroundAudioInstructions
                )
            }
            .alert("Audio", isPresented: $showingAlert) {
                Button("OK") { }
            } message: {
                Text(alertMessage)
            }
            .onAppear {
                audioManager.setupAudioSession()
            }
        }
    }
    
    private func formatTime(_ time: TimeInterval) -> String {
        guard time.isFinite && !time.isNaN && time >= 0 else {
            return "00:00"
        }
        let minutes = Int(time) / 60
        let seconds = Int(time) % 60
        return String(format: "%02d:%02d", minutes, seconds)
    }
    
    private func logEvent(
        type: BackgroundEventType,
        status: EventStatus,
        details: String
    ) async {
        let event = BackgroundEvent(
            eventType: type,
            status: status,
            details: details
        )
        
        await MainActor.run {
            modelContext.insert(event)
            try? modelContext.save()
        }
    }
}

let backgroundAudioInstructions = """
🎵 **Testing Steps:**

1️⃣ **Basic Playback Test**
   • Tap "Play" button
   • Verify "Playing" status shows
   • See progress bar moving
   • Watch time counter update

2️⃣ **Background Playback Test** 🎯
   • Start playing audio
   • Press Home button to minimize
   • Audio should CONTINUE playing! 
   • Open Control Center - see controls
   • Lock screen - see controls there too

3️⃣ **Lock Screen Controls Test** 📱
   While audio playing & phone locked:
   • Use lock screen pause/play buttons
   • Swipe notification for full controls
   • Skip forward/backward if available
   • Volume controls work
   • Return to app - UI is updated

4️⃣ **Interruption Test** 📞
   • Play audio
   • Have someone call you
   • Audio pauses for call
   • Resumes after call ends
   • Also test with:
     - Siri activation
     - Other audio apps
     - Alarms

5️⃣ **Control Center Test** 🎛️
   • Swipe for Control Center
   • See app name & track info
   • Use play/pause controls
   • Scrub through track

🔍 **What to Check:**
   ✓ Green indicator when playing
   ✓ Audio doesn't stop when minimized
   ✓ Lock screen shows track name
   ✓ History logs all events
   ✓ Resume after interruptions

🎯 **Advanced Tests:**
• AirPods: Connect & disconnect
• CarPlay: Test if available
• Bluetooth: Switch devices
• Multiple apps: Start other audio

⚠️ **Troubleshooting:**
• No lock screen controls? Check audio session
• Audio stops? Verify background mode enabled
• No sound? Check device volume & mute switch
"""

struct FeatureRow: View {
    let title: String
    let description: String
    let isEnabled: Bool
    
    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.subheadline)
                    .fontWeight(.medium)
                Text(description)
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            
            Spacer()
            
            Image(systemName: isEnabled ? "checkmark.circle.fill" : "circle")
                .foregroundColor(isEnabled ? .green : .gray)
        }
        .padding(.vertical, 4)
    }
}

@MainActor
class BackgroundAudioManager: NSObject, ObservableObject {
    @Published var isPlaying = false
    @Published var currentTime: TimeInterval = 0.0
    @Published var duration: TimeInterval = 0.0
    @Published var playbackProgress: Double = 0.0
    @Published var currentTrackName = "Sample Audio Track"
    
    private var audioPlayer: AVAudioPlayer?
    private var timer: Timer?
    private var periodicLogTimer: Timer?
    private var logCallback: ((String) -> Void)?
    private var backgroundTaskCount = 0
    
    override init() {
        super.init()
    }
    
    func setupAudioSession() {
        do {
            try AVAudioSession.sharedInstance().setCategory(.playback, mode: .default)
            try AVAudioSession.sharedInstance().setActive(true)
            
            setupRemoteTransportControls()
            setupNowPlaying()
            
        } catch {
            print("Failed to setup audio session: \(error)")
        }
    }
    
    func playAudio(duration: TimeInterval = 30) {
        // Create a simple tone programmatically since we don't have an audio file
        createAndPlayTone(duration: duration)
    }
    
    func startPeriodicLogging(callback: @escaping (String) -> Void) {
        logCallback = callback
        backgroundTaskCount = 0
        
        // Log every 30 seconds
        periodicLogTimer?.invalidate()
        periodicLogTimer = Timer.scheduledTimer(withTimeInterval: 30.0, repeats: true) { _ in
            self.backgroundTaskCount += 1
            let message = "Background audio active - checkpoint #\(self.backgroundTaskCount) at \(Date().formatted(date: .omitted, time: .standard))"
            callback(message)
            print("📍 \(message)")
        }
    }
    
    func stopPeriodicLogging() {
        periodicLogTimer?.invalidate()
        periodicLogTimer = nil
        logCallback = nil
        backgroundTaskCount = 0
    }
    
    func pauseAudio() {
        playerNode?.pause()
        audioPlayer?.pause()
        isPlaying = false
        timer?.invalidate()
        
        updateNowPlaying()
        // Don't log here - let the view handle logging
    }
    
    func stopAudio() {
        playerNode?.stop()
        audioEngine?.stop()
        audioPlayer?.stop()
        
        audioPlayer = nil
        audioEngine = nil
        playerNode = nil
        
        isPlaying = false
        currentTime = 0
        playbackProgress = 0
        timer?.invalidate()
        
        // Stop periodic logging
        stopPeriodicLogging()
        
        MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
        // Don't log here - let the view handle logging
    }
    
    private func startTimer() {
        timer?.invalidate()
        currentTime = 0
        timer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { _ in
            self.updatePlaybackProgress()
        }
    }
    
    private func updatePlaybackProgress() {
        if isPlaying {
            currentTime += 0.1
            if currentTime > duration {
                currentTime = 0 // Loop back to start
            }
            playbackProgress = duration > 0 ? currentTime / duration : 0
        } else if let player = audioPlayer {
            currentTime = player.currentTime
            playbackProgress = duration > 0 ? currentTime / duration : 0
        }
    }
    
    private func setupRemoteTransportControls() {
        let commandCenter = MPRemoteCommandCenter.shared()
        
        commandCenter.playCommand.addTarget { _ in
            self.playAudio()
            return .success
        }
        
        commandCenter.pauseCommand.addTarget { _ in
            self.pauseAudio()
            return .success
        }
        
        commandCenter.stopCommand.addTarget { _ in
            self.stopAudio()
            return .success
        }
    }
    
    private func setupNowPlaying() {
        var nowPlayingInfo = [String: Any]()
        nowPlayingInfo[MPMediaItemPropertyTitle] = currentTrackName
        nowPlayingInfo[MPMediaItemPropertyArtist] = "Background Test App"
        nowPlayingInfo[MPNowPlayingInfoPropertyElapsedPlaybackTime] = 0
        nowPlayingInfo[MPNowPlayingInfoPropertyPlaybackRate] = 0
        
        MPNowPlayingInfoCenter.default().nowPlayingInfo = nowPlayingInfo
    }
    
    private func updateNowPlaying() {
        var nowPlayingInfo = MPNowPlayingInfoCenter.default().nowPlayingInfo ?? [String: Any]()
        
        nowPlayingInfo[MPNowPlayingInfoPropertyElapsedPlaybackTime] = currentTime
        nowPlayingInfo[MPMediaItemPropertyPlaybackDuration] = duration
        nowPlayingInfo[MPNowPlayingInfoPropertyPlaybackRate] = isPlaying ? 1.0 : 0.0
        
        MPNowPlayingInfoCenter.default().nowPlayingInfo = nowPlayingInfo
    }
    
    private func createAndPlayTone(duration: TimeInterval) {
        // Use AVAudioEngine to generate and play a tone
        let audioEngine = AVAudioEngine()
        let playerNode = AVAudioPlayerNode()
        let mixer = audioEngine.mainMixerNode
        
        audioEngine.attach(playerNode)
        audioEngine.connect(playerNode, to: mixer, format: mixer.outputFormat(forBus: 0))
        
        // Create a simple tone buffer
        let sampleRate = Float(mixer.outputFormat(forBus: 0).sampleRate)
        let frequency: Float = 440.0 // A4 note
        let amplitude: Float = 0.5
        let toneDuration = Float(duration)
        
        let frameCount = AVAudioFrameCount(sampleRate * toneDuration)
        
        guard let buffer = AVAudioPCMBuffer(pcmFormat: mixer.outputFormat(forBus: 0), frameCapacity: frameCount) else {
            print("Failed to create audio buffer")
            return
        }
        
        buffer.frameLength = frameCount
        
        // Generate sine wave
        let channels = Int(mixer.outputFormat(forBus: 0).channelCount)
        for frame in 0..<Int(frameCount) {
            let value = sinf(2.0 * Float.pi * frequency * Float(frame) / sampleRate) * amplitude
            for channel in 0..<channels {
                buffer.floatChannelData?[channel][frame] = value
            }
        }
        
        do {
            try audioEngine.start()
            
            playerNode.scheduleBuffer(buffer, at: nil, options: .loops, completionHandler: nil)
            playerNode.play()
            
            isPlaying = true
            self.duration = duration
            currentTime = 0
            
            startTimer()
            updateNowPlaying()
            
            // Store the engine and player so they don't get deallocated
            self.audioEngine = audioEngine
            self.playerNode = playerNode
            
            print("✅ Audio tone playing with AVAudioEngine")
            
        } catch {
            print("Failed to start audio engine: \(error)")
        }
    }
    
    private var audioEngine: AVAudioEngine?
    private var playerNode: AVAudioPlayerNode?
    
}

extension BackgroundAudioManager: AVAudioPlayerDelegate {
    nonisolated func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        Task { @MainActor in
            self.stopAudio()
            print("Audio playback finished")
        }
    }
    
    nonisolated func audioPlayerDecodeErrorDidOccur(_ player: AVAudioPlayer, error: Error?) {
        Task { @MainActor in
            print("Audio decode error: \(error?.localizedDescription ?? "Unknown")")
        }
    }
}
