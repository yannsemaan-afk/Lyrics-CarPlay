import ActivityKit
import SwiftUI
import WidgetKit

@main
struct LyricsWidgetBundle: WidgetBundle {
    var body: some Widget {
        LyricsLiveActivity()
    }
}

struct LyricsLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: LyricsAttributes.self) { context in
            LyricsView(state: context.state)
                .activityBackgroundTint(.black)
                .activitySystemActionForegroundColor(.white)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.bottom) {
                    LyricsView(state: context.state)
                }
            } compactLeading: {
                Image(systemName: "music.note")
            } compactTrailing: {
                Text(context.state.title)
                    .lineLimit(1)
                    .frame(maxWidth: 64)
            } minimal: {
                Image(systemName: "music.note")
            }
        }
        // .small is the size CarPlay (and Apple Watch) use for Live Activities.
        .supplementalActivityFamilies([.small, .medium])
    }
}

struct LyricsView: View {
    let state: LyricsAttributes.ContentState
    @Environment(\.activityFamily) private var family

    var body: some View {
        switch family {
        case .small:
            // CarPlay: one big, glanceable line.
            VStack(alignment: .leading, spacing: 2) {
                Text(state.line)
                    .font(.headline)
                    .lineLimit(3)
                    .minimumScaleFactor(0.6)
                if !state.nextLine.isEmpty {
                    Text(state.nextLine)
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.55))
                        .lineLimit(1)
                }
            }
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        default:
            // Lock Screen / expanded Dynamic Island.
            VStack(alignment: .leading, spacing: 6) {
                if !state.title.isEmpty {
                    Text("\(state.title) · \(state.artist)")
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.6))
                        .lineLimit(1)
                }
                Text(state.line)
                    .font(.title3.bold())
                    .lineLimit(2)
                    .minimumScaleFactor(0.7)
                if !state.nextLine.isEmpty {
                    Text(state.nextLine)
                        .font(.subheadline)
                        .foregroundStyle(.white.opacity(0.55))
                        .lineLimit(1)
                }
            }
            .foregroundStyle(.white)
            .padding()
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}
