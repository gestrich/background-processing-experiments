import Foundation
import SwiftData

@Model
final class BackgroundEvent: Identifiable {
    @Attribute(.unique) var id: UUID
    var eventType: BackgroundEventType
    var eventTypeString: String  // Add this for filtering
    var timestamp: Date
    var status: EventStatus
    var details: String
    var duration: TimeInterval?
    var metadata: [String: String]
    
    init(
        eventType: BackgroundEventType,
        status: EventStatus,
        details: String,
        duration: TimeInterval? = nil,
        metadata: [String: String] = [:]
    ) {
        self.id = UUID()
        self.eventType = eventType
        self.eventTypeString = eventType.rawValue  // Store the string value
        self.timestamp = Date()
        self.status = status
        self.details = details
        self.duration = duration
        self.metadata = metadata
    }
}

enum BackgroundEventType: String, Codable, CaseIterable {
    case appRefresh = "App Refresh"
    case backgroundProcessing = "Background Processing"
    case urlSessionDownload = "URL Session Download"
    case urlSessionUpload = "URL Session Upload"
    case locationUpdate = "Location Update"
    case significantLocationChange = "Significant Location Change"
    case regionMonitoring = "Region Monitoring"
    case silentPush = "Silent Push"
    case audioPlayback = "Audio Playback"
    case audioSession = "Audio Session"
    
    var systemImage: String {
        switch self {
        case .appRefresh:
            return "arrow.clockwise"
        case .backgroundProcessing:
            return "gearshape.2"
        case .urlSessionDownload:
            return "arrow.down.circle"
        case .urlSessionUpload:
            return "arrow.up.circle"
        case .locationUpdate, .significantLocationChange:
            return "location"
        case .regionMonitoring:
            return "map"
        case .silentPush:
            return "bell"
        case .audioPlayback, .audioSession:
            return "speaker.wave.2"
        }
    }
}

enum EventStatus: String, Codable, CaseIterable {
    case scheduled = "Scheduled"
    case running = "Running"
    case completed = "Completed"
    case failed = "Failed"
    case cancelled = "Cancelled"
    case expired = "Expired"
    
    var color: String {
        switch self {
        case .scheduled:
            return "blue"
        case .running:
            return "orange"
        case .completed:
            return "green"
        case .failed:
            return "red"
        case .cancelled:
            return "gray"
        case .expired:
            return "yellow"
        }
    }
}