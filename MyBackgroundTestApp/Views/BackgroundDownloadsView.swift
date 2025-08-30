import SwiftUI
import SwiftData

struct BackgroundDownloadsView: View {
    @Environment(\.modelContext) private var modelContext
    @StateObject private var downloadManager = BackgroundDownloadManager.shared
    @State private var urlText = ""
    @State private var fileName = ""
    @State private var showingAlert = false
    @State private var alertMessage = ""
    @State private var showingInstructions = false
    
    let sampleURLs = [
        ("Small Image", "https://picsum.photos/200/300", "sample_image.jpg"),
        ("Large Image", "https://picsum.photos/4000/3000", "large_image.jpg"),
        ("JSON Data", "https://jsonplaceholder.typicode.com/posts", "posts.json"),
        ("Lorem Text", "https://loripsum.net/api/10/long/plaintext", "lorem.txt")
    ]
    
    var body: some View {
        NavigationView {
            VStack {
                ScrollView {
                    VStack(spacing: 20) {
                        VStack(alignment: .leading, spacing: 10) {
                            Text("Add Download")
                                .font(.headline)
                            
                            TextField("URL", text: $urlText)
                                .textFieldStyle(RoundedBorderTextFieldStyle())
                                .autocapitalization(.none)
                                .disableAutocorrection(true)
                            
                            TextField("File Name", text: $fileName)
                                .textFieldStyle(RoundedBorderTextFieldStyle())
                            
                            Button(action: startCustomDownload) {
                                Label("Start Download", systemImage: "arrow.down.circle.fill")
                                    .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(.borderedProminent)
                            .disabled(urlText.isEmpty || fileName.isEmpty)
                        }
                        .padding()
                        .background(Color.gray.opacity(0.1))
                        .cornerRadius(10)
                        
                        VStack(alignment: .leading, spacing: 10) {
                            Text("Sample Downloads")
                                .font(.headline)
                            
                            ForEach(sampleURLs, id: \.0) { sample in
                                Button(action: {
                                    startSampleDownload(url: sample.1, fileName: sample.2)
                                }) {
                                    HStack {
                                        Image(systemName: "doc.text")
                                            .foregroundColor(.blue)
                                        VStack(alignment: .leading) {
                                            Text(sample.0)
                                                .font(.subheadline)
                                            Text(sample.2)
                                                .font(.caption)
                                                .foregroundColor(.secondary)
                                        }
                                        Spacer()
                                        Image(systemName: "arrow.down.circle")
                                            .foregroundColor(.blue)
                                    }
                                    .padding()
                                    .background(Color.blue.opacity(0.1))
                                    .cornerRadius(8)
                                }
                                .buttonStyle(PlainButtonStyle())
                            }
                        }
                        .padding()
                        .background(Color.gray.opacity(0.1))
                        .cornerRadius(10)
                        
                        if !downloadManager.activeDownloads.isEmpty {
                            VStack(alignment: .leading, spacing: 10) {
                                Text("Active Downloads")
                                    .font(.headline)
                                
                                ForEach(Array(downloadManager.activeDownloads.values), id: \.id) { download in
                                    DownloadProgressView(
                                        download: download,
                                        progress: downloadManager.downloadProgress[download.id] ?? 0,
                                        onCancel: {
                                            downloadManager.cancelDownload(taskId: download.id)
                                            Task {
                                                await logEvent(
                                                    type: .urlSessionDownload,
                                                    status: .cancelled,
                                                    details: "User cancelled download: \(download.fileName)"
                                                )
                                            }
                                        }
                                    )
                                }
                            }
                            .padding()
                            .background(Color.orange.opacity(0.1))
                            .cornerRadius(10)
                        }
                    }
                    .padding()
                }
                
                Divider()
                
                EventHistoryView(eventType: .urlSessionDownload)
                    .frame(maxHeight: 300)
            }
            .navigationTitle("Background Downloads")
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button(action: { showingInstructions = true }) {
                        Image(systemName: "questionmark.circle")
                    }
                }
            }
            .sheet(isPresented: $showingInstructions) {
                InstructionsView(
                    title: "How to Test Background Downloads",
                    instructions: backgroundDownloadsInstructions
                )
            }
            .alert("Download", isPresented: $showingAlert) {
                Button("OK") { }
            } message: {
                Text(alertMessage)
            }
        }
    }
    
    private func startCustomDownload() {
        guard let url = URL(string: urlText) else {
            alertMessage = "Invalid URL"
            showingAlert = true
            
            Task {
                await logEvent(
                    type: .urlSessionDownload,
                    status: .failed,
                    details: "Invalid URL entered: \(urlText)"
                )
            }
            return
        }
        
        Task {
            await downloadManager.startDownload(url: url, fileName: fileName)
            
            await logEvent(
                type: .urlSessionDownload,
                status: .scheduled,
                details: "User started download: \(fileName) from \(url.host ?? "unknown")"
            )
            
            alertMessage = "Download started: \(fileName)"
            showingAlert = true
            urlText = ""
            fileName = ""
        }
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
    
    private func startSampleDownload(url: String, fileName: String) {
        guard let downloadURL = URL(string: url) else {
            alertMessage = "Invalid URL"
            showingAlert = true
            return
        }
        
        Task {
            await downloadManager.startDownload(url: downloadURL, fileName: fileName)
            
            await logEvent(
                type: .urlSessionDownload,
                status: .scheduled,
                details: "Sample download started: \(fileName)"
            )
            
            alertMessage = "Download started: \(fileName)"
            showingAlert = true
        }
    }
}

let backgroundDownloadsInstructions = """
📥 **Testing Steps:**

1️⃣ **Quick Test with Samples**
   • Tap "Small Image" sample
   • Watch progress indicator
   • Should complete quickly
   • Check for notification

2️⃣ **Background Continuation Test** 🎯
   • Tap "Large Image" sample
   • IMMEDIATELY minimize app (swipe up)
   • Wait 10-20 seconds
   • You'll get "Download Complete" notification
   • Return to app - check history

3️⃣ **Multiple Downloads Test**
   • Start 2-3 sample downloads
   • See multiple progress bars
   • Minimize app
   • All should complete in background
   • Check notifications for each

4️⃣ **Cancel Test**
   • Start "Large Image" download
   • Tap red ❌ to cancel
   • Verify it disappears
   • History shows "cancelled" status

5️⃣ **Force Quit Test** 💪
   • Start large download
   • Swipe up and remove app
   • Downloads STILL continue!
   • Reopen app later to see completed

📊 **What to Check:**
   ✓ Downloads continue when suspended
   ✓ Progress updates accurately
   ✓ Files save to Documents folder
   ✓ Network interruption recovery
   ✓ Multiple concurrent downloads

🎯 **Sample URLs Explained:**
• Small Image: Quick test (~200KB)
• Large Image: Background test (~5MB)
• JSON Data: Text file test
• Lorem Text: Plain text test

⚠️ **Important:**
• Downloads survive app termination
• System manages network/power efficiently
• Files saved in app's Documents directory
"""

struct DownloadProgressView: View {
    let download: BackgroundDownloadManager.DownloadTask
    let progress: Double
    let onCancel: () -> Void
    
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(download.fileName)
                    .font(.subheadline)
                    .lineLimit(1)
                
                Spacer()
                
                Button(action: onCancel) {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundColor(.red)
                }
            }
            
            ProgressView(value: progress) {
                Text("\(Int(progress * 100))%")
                    .font(.caption)
            }
            
            if let error = download.error {
                Text("Error: \(error.localizedDescription)")
                    .font(.caption)
                    .foregroundColor(.red)
            }
        }
        .padding()
        .background(Color.white)
        .cornerRadius(8)
    }
}