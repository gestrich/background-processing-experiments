import Foundation
import SwiftData
import UIKit

@MainActor
class BackgroundDownloadManager: NSObject, ObservableObject {
    static let shared = BackgroundDownloadManager()
    
    @Published var activeDownloads: [String: DownloadTask] = [:]
    @Published var downloadProgress: [String: Double] = [:]
    
    private var backgroundSession: URLSession!
    private var backgroundCompletionHandler: (() -> Void)?
    
    struct DownloadTask {
        let id: String
        let url: URL
        let fileName: String
        var progress: Double = 0
        var isCompleted: Bool = false
        var error: Error?
    }
    
    override init() {
        super.init()
        
        let config = URLSessionConfiguration.background(withIdentifier: "com.app.background.download")
        config.isDiscretionary = false
        config.sessionSendsLaunchEvents = true
        
        backgroundSession = URLSession(configuration: config, delegate: self, delegateQueue: nil)
    }
    
    func startDownload(url: URL, fileName: String) async {
        let taskId = UUID().uuidString
        let downloadTask = DownloadTask(id: taskId, url: url, fileName: fileName)
        
        activeDownloads[taskId] = downloadTask
        
        let task = backgroundSession.downloadTask(with: url)
        task.taskDescription = taskId
        task.resume()
    }
    
    func cancelDownload(taskId: String) {
        backgroundSession.getAllTasks { tasks in
            if let task = tasks.first(where: { $0.taskDescription == taskId }) {
                task.cancel()
                
                Task {
                    await self.logEvent(
                        type: .urlSessionDownload,
                        status: .cancelled,
                        details: "Download cancelled"
                    )
                }
            }
        }
        
        activeDownloads.removeValue(forKey: taskId)
        downloadProgress.removeValue(forKey: taskId)
    }
    
    func handleEventsForBackgroundURLSession(identifier: String, completionHandler: @escaping () -> Void) {
        backgroundCompletionHandler = completionHandler
    }
    
    private func logEvent(
        type: BackgroundEventType,
        status: EventStatus,
        details: String,
        duration: TimeInterval? = nil
    ) async {
        guard let container = try? ModelContainer(for: BackgroundEvent.self) else { return }
        
        let context = ModelContext(container)
        let event = BackgroundEvent(
            eventType: type,
            status: status,
            details: details,
            duration: duration
        )
        
        context.insert(event)
        try? context.save()
    }
}

extension BackgroundDownloadManager: URLSessionDownloadDelegate {
    
    nonisolated func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask, didFinishDownloadingTo location: URL) {
        guard let taskId = downloadTask.taskDescription,
              let documentsPath = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first else {
            return
        }
        
        Task { @MainActor in
            if let download = activeDownloads[taskId] {
                let destinationURL = documentsPath.appendingPathComponent(download.fileName)
                
                do {
                    if FileManager.default.fileExists(atPath: destinationURL.path) {
                        try FileManager.default.removeItem(at: destinationURL)
                    }
                    try FileManager.default.moveItem(at: location, to: destinationURL)
                    
                    activeDownloads[taskId]?.isCompleted = true
                    
                    await logEvent(
                        type: .urlSessionDownload,
                        status: .completed,
                        details: "Downloaded \(download.fileName) successfully"
                    )
                    
                    sendLocalNotification(
                        title: "Download Complete",
                        body: "\(download.fileName) has been downloaded"
                    )
                    
                } catch {
                    activeDownloads[taskId]?.error = error
                    
                    await logEvent(
                        type: .urlSessionDownload,
                        status: .failed,
                        details: "Failed to save \(download.fileName): \(error.localizedDescription)"
                    )
                }
            }
        }
    }
    
    nonisolated func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask, didWriteData bytesWritten: Int64, totalBytesWritten: Int64, totalBytesExpectedToWrite: Int64) {
        guard let taskId = downloadTask.taskDescription else { return }
        
        let progress = Double(totalBytesWritten) / Double(totalBytesExpectedToWrite)
        
        Task { @MainActor in
            downloadProgress[taskId] = progress
            activeDownloads[taskId]?.progress = progress
        }
    }
    
    nonisolated func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        guard let taskId = task.taskDescription else { return }
        
        if let error = error {
            Task { @MainActor in
                activeDownloads[taskId]?.error = error
                
                await logEvent(
                    type: .urlSessionDownload,
                    status: .failed,
                    details: "Download failed: \(error.localizedDescription)"
                )
            }
        }
        
        Task { @MainActor in
            activeDownloads.removeValue(forKey: taskId)
            downloadProgress.removeValue(forKey: taskId)
        }
    }
    
    nonisolated func urlSessionDidFinishEvents(forBackgroundURLSession session: URLSession) {
        Task { @MainActor in
            backgroundCompletionHandler?()
            backgroundCompletionHandler = nil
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
}