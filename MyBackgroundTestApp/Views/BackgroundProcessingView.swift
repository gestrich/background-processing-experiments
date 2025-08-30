import SwiftUI
import BackgroundTasks
import SwiftData

struct BackgroundProcessingView: View {
    @Environment(\.modelContext) private var modelContext
    @StateObject private var taskManager = BackgroundTaskManager.shared
    @State private var nextScheduledDate: Date?
    @State private var isScheduling = false
    @State private var processingType = ProcessingType.databaseCleanup
    @State private var showingAlert = false
    @State private var alertMessage = ""
    @State private var isProcessing = false
    @State private var progress: Double = 0
    @State private var showingInstructions = false
    
    enum ProcessingType: String, CaseIterable {
        case databaseCleanup = "Database Cleanup"
        case fileProcessing = "File Processing"
        case dataSync = "Data Sync"
        case mlTraining = "ML Model Training"
        
        var description: String {
            switch self {
            case .databaseCleanup:
                return "Clean up old records and optimize database"
            case .fileProcessing:
                return "Process large files in background"
            case .dataSync:
                return "Sync data with remote server"
            case .mlTraining:
                return "Train machine learning model"
            }
        }
        
        var estimatedDuration: String {
            switch self {
            case .databaseCleanup:
                return "~30 seconds"
            case .fileProcessing:
                return "~1 minute"
            case .dataSync:
                return "~45 seconds"
            case .mlTraining:
                return "~2 minutes"
            }
        }
    }
    
    var body: some View {
        NavigationView {
            VStack {
                ScrollView {
                    VStack(spacing: 20) {
                        StatusCard(
                            title: "Background Processing Status",
                            nextScheduled: nextScheduledDate
                        )
                        
                        if isProcessing {
                            ProgressView(value: progress) {
                                Text("Processing... \(Int(progress * 100))%")
                                    .font(.caption)
                            }
                            .padding()
                            .background(Color.orange.opacity(0.1))
                            .cornerRadius(10)
                        }
                        
                        VStack(alignment: .leading, spacing: 15) {
                            Text("Processing Type")
                                .font(.headline)
                            
                            ForEach(ProcessingType.allCases, id: \.self) { type in
                                ProcessingTypeCard(
                                    type: type,
                                    isSelected: processingType == type,
                                    action: { processingType = type }
                                )
                            }
                        }
                        .padding()
                        .background(Color.gray.opacity(0.1))
                        .cornerRadius(10)
                        
                        HStack(spacing: 15) {
                            Button(action: scheduleProcessing) {
                                Label("Schedule Task", systemImage: "gearshape.2")
                                    .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(.borderedProminent)
                            .disabled(isScheduling || isProcessing)
                            
                            Button(action: cancelAllTasks) {
                                Label("Cancel All", systemImage: "xmark.circle")
                                    .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(.bordered)
                            .foregroundColor(.red)
                            .disabled(isProcessing)
                        }
                        
                        Button(action: simulateProcessing) {
                            Label("Simulate Now (Debug)", systemImage: "play.circle")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.bordered)
                        .disabled(isProcessing)
                    }
                    .padding()
                }
                
                Divider()
                
                EventHistoryView(eventType: .backgroundProcessing)
                    .frame(maxHeight: 300)
            }
            .navigationTitle("Background Processing")
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button(action: { showingInstructions = true }) {
                        Image(systemName: "questionmark.circle")
                    }
                }
            }
            .sheet(isPresented: $showingInstructions) {
                InstructionsView(
                    title: "How to Test Background Processing",
                    instructions: backgroundProcessingInstructions
                )
            }
            .alert("Background Processing", isPresented: $showingAlert) {
                Button("OK") { }
            } message: {
                Text(alertMessage)
            }
            .onAppear {
                checkPendingTasks()
            }
        }
    }
    
    private func scheduleProcessing() {
        isScheduling = true
        
        Task {
            do {
                try await taskManager.scheduleBackgroundProcessing(delay: 5 * 60)
                nextScheduledDate = Date().addingTimeInterval(5 * 60)
                
                // Log the scheduling event
                await logEvent(
                    type: .backgroundProcessing,
                    status: .scheduled,
                    details: "Processing task '\(processingType.rawValue)' scheduled for \(nextScheduledDate?.formatted() ?? "")"
                )
                
                alertMessage = "Processing task scheduled for \(nextScheduledDate?.formatted() ?? "")"
                showingAlert = true
            } catch {
                // Log the failure
                await logEvent(
                    type: .backgroundProcessing,
                    status: .failed,
                    details: "Failed to schedule '\(processingType.rawValue)': \(error.localizedDescription)"
                )
                
                alertMessage = "Failed to schedule: \(error.localizedDescription)"
                showingAlert = true
            }
            
            isScheduling = false
        }
    }
    
    private func cancelAllTasks() {
        BGTaskScheduler.shared.cancel(taskRequestWithIdentifier: "com.app.processing")
        nextScheduledDate = nil
        
        Task {
            await logEvent(
                type: .backgroundProcessing,
                status: .cancelled,
                details: "All processing tasks cancelled by user"
            )
        }
        
        alertMessage = "All processing tasks cancelled"
        showingAlert = true
    }
    
    private func simulateProcessing() {
        #if DEBUG
        Task {
            isProcessing = true
            progress = 0
            
            alertMessage = "Starting \(processingType.rawValue)..."
            showingAlert = true
            
            let startTime = Date()
            
            // Log start
            await logEvent(
                type: .backgroundProcessing,
                status: .running,
                details: "Simulated \(processingType.rawValue) started"
            )
            
            // Simulate processing work
            for i in 1...10 {
                try? await Task.sleep(nanoseconds: 500_000_000)
                progress = Double(i) / 10.0
            }
            
            let duration = Date().timeIntervalSince(startTime)
            
            // Log completion
            await logEvent(
                type: .backgroundProcessing,
                status: .completed,
                details: "Simulated \(processingType.rawValue) completed",
                duration: duration
            )
            
            // Send notification
            sendLocalNotification(
                title: "Processing Complete",
                body: "\(processingType.rawValue) finished at \(Date().formatted())"
            )
            
            isProcessing = false
            progress = 0
        }
        #else
        alertMessage = "Debug feature only available in development"
        showingAlert = true
        #endif
    }
    
    private func logEvent(
        type: BackgroundEventType,
        status: EventStatus,
        details: String,
        duration: TimeInterval? = nil
    ) async {
        let event = BackgroundEvent(
            eventType: type,
            status: status,
            details: details,
            duration: duration
        )
        
        await MainActor.run {
            modelContext.insert(event)
            try? modelContext.save()
        }
    }
    
    private func sendLocalNotification(title: String, body: String) {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        
        let request = UNNotificationRequest(
            identifier: UUID().uuidString,
            content: content,
            trigger: nil
        )
        
        UNUserNotificationCenter.current().add(request)
    }
    
    private func checkPendingTasks() {
        BGTaskScheduler.shared.getPendingTaskRequests { requests in
            if let processingRequest = requests.first(where: { $0.identifier == "com.app.processing" }) {
                nextScheduledDate = processingRequest.earliestBeginDate
            }
        }
    }
}

let backgroundProcessingInstructions = """
⚙️ **Testing Steps:**

1️⃣ **Select Processing Type**
   • Choose "Database Cleanup" or other type
   • Each has different duration
   • Tap "Schedule Task"

2️⃣ **Quick Test (Debug Mode)**
   • Select any type
   • Tap "Simulate Now (Debug)"
   • Watch progress bar fill (0-100%)
   • Takes ~5 seconds to complete

3️⃣ **Real Background Test**
   • Schedule a task
   • Plug device into power 🔌
   • Lock the screen
   • iOS prefers running when charging
   • Check history next morning

4️⃣ **What to Check**
   ✓ Progress bar animates smoothly
   ✓ Different types log correctly
   ✓ Duration matches expected time
   ✓ "Expired" status if system kills task

💡 **Pro Tips:**
• Background processing gets more time than fetch
• Can run up to several minutes
• Best tested overnight while charging
• System prefers WiFi + Power connected
• May not run if battery < 20%

⚡ **Testing Different Types:**
• Database Cleanup: ~30 seconds
• File Processing: ~1 minute
• Data Sync: ~45 seconds
• ML Training: ~2 minutes
"""

struct ProcessingTypeCard: View {
    let type: BackgroundProcessingView.ProcessingType
    let isSelected: Bool
    let action: () -> Void
    
    var body: some View {
        Button(action: action) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text(type.rawValue)
                        .font(.subheadline)
                        .fontWeight(.semibold)
                    Text(type.description)
                        .font(.caption)
                        .foregroundColor(.secondary)
                    Text("Duration: \(type.estimatedDuration)")
                        .font(.caption2)
                        .foregroundColor(.blue)
                }
                
                Spacer()
                
                if isSelected {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundColor(.blue)
                }
            }
            .padding()
            .background(isSelected ? Color.blue.opacity(0.1) : Color.clear)
            .cornerRadius(8)
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .stroke(isSelected ? Color.blue : Color.gray.opacity(0.3), lineWidth: 1)
            )
        }
        .buttonStyle(PlainButtonStyle())
    }
}
