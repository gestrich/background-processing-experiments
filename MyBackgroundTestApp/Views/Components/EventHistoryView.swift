import SwiftUI
import SwiftData

struct EventHistoryView: View {
    @Query private var events: [BackgroundEvent]
    let eventType: BackgroundEventType?
    
    init(eventType: BackgroundEventType? = nil) {
        self.eventType = eventType
        
        if let eventType = eventType {
            let typeString = eventType.rawValue
            _events = Query(
                filter: #Predicate<BackgroundEvent> { event in
                    event.eventTypeString == typeString
                },
                sort: \BackgroundEvent.timestamp,
                order: .reverse
            )
        } else {
            _events = Query(
                sort: \BackgroundEvent.timestamp,
                order: .reverse
            )
        }
    }
    
    var body: some View {
        List {
            if events.isEmpty {
                ContentUnavailableView(
                    "No Events",
                    systemImage: "clock.arrow.circlepath",
                    description: Text("Background events will appear here")
                )
            } else {
                ForEach(events) { event in
                    EventRowView(event: event)
                }
            }
        }
    }
}

struct EventRowView: View {
    let event: BackgroundEvent
    
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Image(systemName: event.eventType.systemImage)
                    .foregroundColor(.accentColor)
                
                Text(event.eventType.rawValue)
                    .font(.headline)
                
                Spacer()
                
                StatusBadge(status: event.status)
            }
            
            Text(event.details)
                .font(.caption)
                .foregroundColor(.secondary)
                .lineLimit(2)
            
            HStack {
                Text(event.timestamp.formatted(date: .abbreviated, time: .standard))
                    .font(.caption2)
                    .foregroundColor(.secondary)
                
                if let duration = event.duration {
                    Spacer()
                    Text("Duration: \(String(format: "%.2fs", duration))")
                        .font(.caption2)
                        .foregroundColor(.secondary)
                }
            }
        }
        .padding(.vertical, 4)
    }
}

struct StatusBadge: View {
    let status: EventStatus
    
    var body: some View {
        Text(status.rawValue)
            .font(.caption)
            .padding(.horizontal, 8)
            .padding(.vertical, 2)
            .background(Color(status.color).opacity(0.2))
            .foregroundColor(Color(status.color))
            .cornerRadius(4)
    }
}
