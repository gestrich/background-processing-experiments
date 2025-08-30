import SwiftUI
import BackgroundTasks
import SwiftData

struct BackgroundFetchView: View {
    @Environment(\.modelContext) private var modelContext
    @StateObject private var taskManager = BackgroundTaskManager.shared
    @State private var nextScheduledDate: Date?
    @State private var isScheduling = false
    @State private var selectedInterval: TimeInterval = 15 * 60
    @State private var showingAlert = false
    @State private var alertMessage = ""
    @State private var showingInstructions = false
    
    let intervals: [(String, TimeInterval)] = [
        ("15 minutes", 15 * 60),
        ("30 minutes", 30 * 60),
        ("1 hour", 60 * 60),
        ("2 hours", 2 * 60 * 60),
        ("4 hours", 4 * 60 * 60)
    ]
    
    var body: some View {
        NavigationView {
            VStack {
                VStack(spacing: 20) {
                    StatusCard(
                        title: "App Refresh Status",
                        nextScheduled: nextScheduledDate
                    )
                    
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Schedule Interval")
                            .font(.headline)
                        
                        Picker("Interval", selection: $selectedInterval) {
                            ForEach(intervals, id: \.1) { interval in
                                Text(interval.0).tag(interval.1)
                            }
                        }
                        .pickerStyle(SegmentedPickerStyle())
                    }
                    .padding()
                    .background(Color.gray.opacity(0.1))
                    .cornerRadius(10)
                    
                    HStack(spacing: 15) {
                        Button(action: scheduleRefresh) {
                            Label("Schedule Refresh", systemImage: "clock.arrow.circlepath")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent)
                        .disabled(isScheduling)
                        
                        Button(action: cancelAllTasks) {
                            Label("Cancel All", systemImage: "xmark.circle")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.bordered)
                        .foregroundColor(.red)
                    }
                    
                    Button(action: simulateBackgroundFetch) {
                        Label("Simulate Now (Debug)", systemImage: "play.circle")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                }
                .padding()
                
                Divider()
                
                EventHistoryView(eventType: .appRefresh)
            }
            .navigationTitle("Background Fetch")
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button(action: { showingInstructions = true }) {
                        Image(systemName: "questionmark.circle")
                    }
                }
            }
            .sheet(isPresented: $showingInstructions) {
                InstructionsView(
                    title: "How to Test Background Fetch",
                    instructions: backgroundFetchInstructions
                )
            }
            .alert("Background Fetch", isPresented: $showingAlert) {
                Button("OK") { }
            } message: {
                Text(alertMessage)
            }
            .onAppear {
                checkPendingTasks()
            }
        }
    }
    
    private func scheduleRefresh() {
        isScheduling = true
        
        Task {
            do {
                try await taskManager.scheduleAppRefresh(delay: selectedInterval)
                nextScheduledDate = Date().addingTimeInterval(selectedInterval)
                
                // Log the scheduling event
                await logEvent(
                    type: .appRefresh,
                    status: .scheduled,
                    details: "App refresh scheduled for \(nextScheduledDate?.formatted() ?? "") with \(Int(selectedInterval/60)) minute interval"
                )
                
                alertMessage = "App refresh scheduled for \(nextScheduledDate?.formatted() ?? "")"
                showingAlert = true
            } catch {
                // Log the failure
                await logEvent(
                    type: .appRefresh,
                    status: .failed,
                    details: "Failed to schedule: \(error.localizedDescription)"
                )
                
                alertMessage = "Failed to schedule: \(error.localizedDescription)"
                showingAlert = true
            }
            
            isScheduling = false
        }
    }
    
    private func cancelAllTasks() {
        BGTaskScheduler.shared.cancel(taskRequestWithIdentifier: "com.app.refresh")
        nextScheduledDate = nil
        
        Task {
            await logEvent(
                type: .appRefresh,
                status: .cancelled,
                details: "All app refresh tasks cancelled by user"
            )
        }
        
        alertMessage = "All refresh tasks cancelled"
        showingAlert = true
    }
    
    private func simulateBackgroundFetch() {
        #if DEBUG
        Task {
            alertMessage = "Simulating background fetch..."
            showingAlert = true
            
            // Directly simulate the work that would be done in a background fetch
            await simulateBackgroundFetchWork()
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
    
    #if DEBUG
    private func simulateBackgroundFetchWork() async {
        // Log the start of simulation
        await logEvent(
            type: .appRefresh,
            status: .running,
            details: "Simulated background fetch started"
        )
        
        // Simulate some work
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        
        // Log completion
        await logEvent(
            type: .appRefresh,
            status: .completed,
            details: "Simulated background fetch completed",
            duration: 2.0
        )
        
        // Send notification
        let content = UNMutableNotificationContent()
        content.title = "Background Fetch Simulated"
        content.body = "Test fetch completed at \(Date().formatted())"
        content.sound = .default
        
        let request = UNNotificationRequest(
            identifier: UUID().uuidString,
            content: content,
            trigger: nil
        )
        
        try! await UNUserNotificationCenter.current().add(request)
    }
    #endif
    
    private func checkPendingTasks() {
        BGTaskScheduler.shared.getPendingTaskRequests { requests in
            if let refreshRequest = requests.first(where: { $0.identifier == "com.app.refresh" }) {
                nextScheduledDate = refreshRequest.earliestBeginDate
            }
        }
    }
}

let backgroundFetchInstructions = """
📱 **Testing Steps:**

1️⃣ **Schedule a Task**
   • Select "15 minutes" interval
   • Tap "Schedule Refresh"
   • Verify "Next scheduled" time appears

2️⃣ **Quick Test (Debug Mode)**
   • Tap "Simulate Now (Debug)"
   • Watch for notification
   • Check history for new event

3️⃣ **Real Background Test**
   • Schedule a 15-minute refresh
   • Lock your device (don't just minimize)
   • Wait 15-30 minutes
   • Look for "App Refresh Complete" notification

4️⃣ **What to Check**
   ✓ History persists after restart
   ✓ Timestamps are accurate
   ✓ Duration is recorded
   ✓ Status changes from scheduled → running → completed

⚠️ **Important Notes:**
• iOS decides when to actually run tasks
• Best tested overnight or when device is idle
• Check Settings > General > Background App Refresh is ON
• Tasks run more frequently when device is charging
"""

struct StatusCard: View {
    let title: String
    let nextScheduled: Date?
    
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .font(.headline)
            
            HStack {
                Image(systemName: "clock")
                    .foregroundColor(.blue)
                
                if let date = nextScheduled {
                    VStack(alignment: .leading) {
                        Text("Next scheduled:")
                            .font(.caption)
                            .foregroundColor(.secondary)
                        Text(date.formatted(date: .abbreviated, time: .standard))
                            .font(.subheadline)
                    }
                } else {
                    Text("No tasks scheduled")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
            }
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.blue.opacity(0.1))
        .cornerRadius(10)
    }
}
