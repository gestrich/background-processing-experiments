import Foundation
import BackgroundTasks
import SwiftData
import UIKit

@MainActor
class BackgroundTaskManager: ObservableObject {
    static let shared = BackgroundTaskManager()
    
    private init() {}
    
    func scheduleAppRefresh(delay: TimeInterval = 15 * 60) async throws {
        let request = BGAppRefreshTaskRequest(identifier: "com.app.refresh")
        request.earliestBeginDate = Date(timeIntervalSinceNow: delay)
        
        try BGTaskScheduler.shared.submit(request)
    }
    
    func scheduleBackgroundProcessing(delay: TimeInterval = 5 * 60) async throws {
        let request = BGProcessingTaskRequest(identifier: "com.app.processing")
        request.earliestBeginDate = Date(timeIntervalSinceNow: delay)
        request.requiresNetworkConnectivity = false
        request.requiresExternalPower = false
        
        try BGTaskScheduler.shared.submit(request)
    }
    
    func executeAppRefresh(task: BGAppRefreshTask) async {
        let startTime = Date()
        
        await logEvent(
            type: .appRefresh,
            status: .running,
            details: "App refresh task started"
        )
        
        task.expirationHandler = {
            Task {
                await self.logEvent(
                    type: .appRefresh,
                    status: .expired,
                    details: "Task expired before completion"
                )
            }
        }
        
        do {
            try await performRefreshWork()
            
            let duration = Date().timeIntervalSince(startTime)
            await logEvent(
                type: .appRefresh,
                status: .completed,
                details: "App refresh completed successfully",
                duration: duration
            )
            
            task.setTaskCompleted(success: true)
            
            try await scheduleAppRefresh()
            
        } catch {
            await logEvent(
                type: .appRefresh,
                status: .failed,
                details: "App refresh failed: \(error.localizedDescription)"
            )
            task.setTaskCompleted(success: false)
        }
    }
    
    func executeBackgroundProcessing(task: BGProcessingTask) async {
        let startTime = Date()
        
        await logEvent(
            type: .backgroundProcessing,
            status: .running,
            details: "Background processing started"
        )
        
        task.expirationHandler = {
            Task {
                await self.logEvent(
                    type: .backgroundProcessing,
                    status: .expired,
                    details: "Processing task expired"
                )
            }
        }
        
        do {
            try await performProcessingWork()
            
            let duration = Date().timeIntervalSince(startTime)
            await logEvent(
                type: .backgroundProcessing,
                status: .completed,
                details: "Processing completed successfully",
                duration: duration
            )
            
            task.setTaskCompleted(success: true)
            
        } catch {
            await logEvent(
                type: .backgroundProcessing,
                status: .failed,
                details: "Processing failed: \(error.localizedDescription)"
            )
            task.setTaskCompleted(success: false)
        }
    }
    
    func handleSilentPush(userInfo: [AnyHashable: Any]) async {
        await logEvent(
            type: .silentPush,
            status: .completed,
            details: "Silent push received with payload: \(userInfo)"
        )
        
        sendLocalNotification(
            title: "Silent Push Received",
            body: "Background content fetch completed"
        )
    }
    
    private func performRefreshWork() async throws {
        try await Task.sleep(nanoseconds: 2_000_000_000)
        
        sendLocalNotification(
            title: "App Refresh Complete",
            body: "Background refresh executed at \(Date().formatted())"
        )
    }
    
    private func performProcessingWork() async throws {
        for i in 1...10 {
            try await Task.sleep(nanoseconds: 1_000_000_000)
            print("Processing step \(i)/10")
        }
        
        sendLocalNotification(
            title: "Processing Complete",
            body: "Background processing finished at \(Date().formatted())"
        )
    }
    
    private func logEvent(
        type: BackgroundEventType,
        status: EventStatus,
        details: String,
        duration: TimeInterval? = nil,
        metadata: [String: String] = [:]
    ) async {
        guard let container = try? ModelContainer(for: BackgroundEvent.self) else { return }
        
        let context = ModelContext(container)
        let event = BackgroundEvent(
            eventType: type,
            status: status,
            details: details,
            duration: duration,
            metadata: metadata
        )
        
        context.insert(event)
        try? context.save()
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