import ActivityKit
import SwiftUI
import WidgetKit

// The airway routine and the night recording as Live Activities: one card on the Lock Screen (also shown large in
// StandBy), and the pill at the top of the screen in the Dynamic Island. Times count on the phone by themselves,
// so the app only sends a change when the move or phase changes.

struct LungsBadge: View {
  var size: CGFloat = 24
  var body: some View {
    ZStack {
      Circle().fill(BS.blue)
      Image(systemName: "lungs.fill").font(.system(size: size * 0.5, weight: .semibold)).foregroundStyle(.white)
    }
    .frame(width: size, height: size)
  }
}

struct RoutineLiveActivity: Widget {
  var body: some WidgetConfiguration {
    ActivityConfiguration(for: BSRoutineAttributes.self) { context in
      RoutineCard(state: context.state)
        .padding(16)
        .activityBackgroundTint(Color.black.opacity(0.6))
        .activitySystemActionForegroundColor(.white)
    } dynamicIsland: { context in
      DynamicIsland {
        DynamicIslandExpandedRegion(.leading) {
          LungsBadge(size: 40)
        }
        DynamicIslandExpandedRegion(.trailing) {
          Text(timerInterval: Date()...max(Date(), context.state.endsAt), countsDown: true)
            .font(.title3.monospacedDigit().bold())
            .foregroundStyle(BS.sky)
            .multilineTextAlignment(.trailing)
            .frame(maxWidth: 76)
        }
        DynamicIslandExpandedRegion(.center) {
          VStack(alignment: .leading, spacing: 2) {
            Text(context.state.move).font(.headline).lineLimit(1)
            Text(detail(context.state)).font(.caption).foregroundStyle(.secondary).lineLimit(1)
          }
        }
        DynamicIslandExpandedRegion(.bottom) {
          ProgressView(value: Double(max(0, context.state.index - 1)), total: Double(max(1, context.state.total)))
            .tint(BS.sky)
            .padding(.top, 6)
        }
      } compactLeading: {
        HStack(spacing: 4) {
          LungsBadge(size: 22)
          Text(context.state.paused ? "Paused" : context.state.phase).font(.caption2.weight(.semibold)).lineLimit(1)
        }
      } compactTrailing: {
        Text(timerInterval: Date()...max(Date(), context.state.endsAt), countsDown: true)
          .monospacedDigit()
          .foregroundStyle(BS.sky)
          .frame(maxWidth: 46)
      } minimal: {
        LungsBadge(size: 22)
      }
    }
  }

  func detail(_ s: BSRoutineAttributes.ContentState) -> String {
    "Move \(s.index) of \(s.total) · rep \(s.rep) of \(s.reps)" + (s.paused ? " · paused" : "")
  }
}

struct RoutineCard: View {
  let state: BSRoutineAttributes.ContentState
  var body: some View {
    VStack(alignment: .leading, spacing: 10) {
      HStack(spacing: 8) {
        LungsBadge(size: 24)
        Text("Airway routine · move \(state.index) of \(state.total)").font(.subheadline.weight(.semibold)).foregroundStyle(.white.opacity(0.8))
        Spacer()
        Text(timerInterval: Date()...max(Date(), state.endsAt), countsDown: true)
          .font(.subheadline.monospacedDigit().weight(.semibold))
          .foregroundStyle(.white.opacity(0.8))
          .multilineTextAlignment(.trailing)
          .frame(maxWidth: 70)
      }
      VStack(alignment: .leading, spacing: 2) {
        Text(state.move).font(.title2.bold()).foregroundStyle(.white)
        Text(state.paused ? "Paused · rep \(state.rep) of \(state.reps)" : "\(state.phase) · rep \(state.rep) of \(state.reps)")
          .font(.subheadline).foregroundStyle(.white.opacity(0.75))
      }
      ProgressView(value: Double(max(0, state.index - 1)), total: Double(max(1, state.total))).tint(BS.sky)
    }
  }
}

struct RecordLiveActivity: Widget {
  var body: some WidgetConfiguration {
    ActivityConfiguration(for: BSRecordAttributes.self) { context in
      HStack(spacing: 14) {
        ZStack {
          Circle().fill(BS.indigo)
          Image(systemName: "moon.fill").foregroundStyle(.white)
        }
        .frame(width: 44, height: 44)
        VStack(alignment: .leading, spacing: 2) {
          HStack(spacing: 6) {
            Circle().fill(Color.red).frame(width: 8, height: 8)
            Text("Recording your sleep").font(.subheadline.weight(.semibold)).foregroundStyle(.white.opacity(0.85))
          }
          Text(context.attributes.start, style: .timer).font(.title.monospacedDigit().bold()).foregroundStyle(.white)
          Text(context.state.note).font(.caption).foregroundStyle(.white.opacity(0.7))
        }
        Spacer()
      }
      .padding(16)
      .activityBackgroundTint(Color.black.opacity(0.6))
      .activitySystemActionForegroundColor(.white)
    } dynamicIsland: { context in
      DynamicIsland {
        DynamicIslandExpandedRegion(.leading) {
          Image(systemName: "moon.fill").font(.title2).foregroundStyle(Color(red: 0.725, green: 0.702, blue: 1.0))
        }
        DynamicIslandExpandedRegion(.trailing) {
          Text(context.attributes.start, style: .timer).font(.title3.monospacedDigit().bold()).frame(maxWidth: 90)
        }
        DynamicIslandExpandedRegion(.center) {
          Text("Recording your sleep").font(.headline)
        }
        DynamicIslandExpandedRegion(.bottom) {
          Text(context.state.note).font(.caption).foregroundStyle(.secondary)
        }
      } compactLeading: {
        HStack(spacing: 4) {
          Circle().fill(Color.red).frame(width: 7, height: 7)
          Image(systemName: "moon.fill").foregroundStyle(Color(red: 0.725, green: 0.702, blue: 1.0))
        }
      } compactTrailing: {
        Text(context.attributes.start, style: .timer).monospacedDigit().frame(maxWidth: 64)
      } minimal: {
        Image(systemName: "moon.fill").foregroundStyle(Color(red: 0.725, green: 0.702, blue: 1.0))
      }
    }
  }
}
