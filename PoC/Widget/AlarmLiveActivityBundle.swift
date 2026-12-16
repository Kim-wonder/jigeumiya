import ActivityKit
import AlarmKit
import SwiftUI
import WidgetKit

@main
struct AlarmLiveActivityBundle: WidgetBundle {
    var body: some Widget {
        AlarmLiveActivity()
    }
}

/// 스누즈 카운트다운 중 잠금화면과 다이내믹 아일랜드에 보이는 화면.
struct AlarmLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: AlarmAttributes<PoCAlarmMetadata>.self) { context in
            HStack {
                Text(context.attributes.presentation.alert.title)
                    .font(.headline)
                Spacer()
                CountdownText(state: context.state)
                    .font(.title2.monospacedDigit().bold())
            }
            .padding()
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Image(systemName: "alarm.fill")
                }
                DynamicIslandExpandedRegion(.trailing) {
                    CountdownText(state: context.state)
                        .monospacedDigit()
                }
                DynamicIslandExpandedRegion(.bottom) {
                    Text(context.attributes.presentation.alert.title)
                }
            } compactLeading: {
                Image(systemName: "alarm.fill")
            } compactTrailing: {
                CountdownText(state: context.state)
                    .monospacedDigit()
                    .frame(maxWidth: 44)
            } minimal: {
                Image(systemName: "alarm.fill")
            }
        }
    }
}

private struct CountdownText: View {
    let state: AlarmPresentationState

    var body: some View {
        switch state.mode {
        case .countdown(let countdown):
            Text(timerInterval: Date.now...countdown.fireDate, countsDown: true)
        case .paused:
            Text("일시정지")
        default:
            Text("알람")
        }
    }
}
