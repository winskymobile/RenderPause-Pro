import SwiftUI

struct RecentActivity: View {
    let entries: [LogEntry]
    let count: Int
    private static let rowHeight: CGFloat = 27.5

    var body: some View {
        VStack(spacing: 5) {
            HStack {
                Text("最近活动")
                    .font(.system(size: 14, weight: .semibold))
                Spacer()
                Text("今日 \(count) 次")
                    .font(.system(size: 11.5).monospacedDigit())
                    .foregroundStyle(Color(.forestSecondary))
            }
            .frame(height: 20)
            GeometryReader { area in
                let capacity = max(0, Int(area.size.height / Self.rowHeight))
                if entries.isEmpty {
                    HStack(spacing: 7) {
                        Image(.forestHistory)
                        Text("暂无活动").font(.system(size: 12))
                    }
                    .foregroundStyle(Color(.forestSecondary))
                    .frame(maxWidth: .infinity)
                    .frame(height: 61)
                } else {
                    VStack(spacing: 0) {
                        ForEach(entries.prefix(capacity)) { entry in
                            activityRow(entry)
                                .frame(height: Self.rowHeight)
                        }
                    }
                }
            }
        }
    }

    private func activityRow(_ entry: LogEntry) -> some View {
        let item = ActivityPresentation(entry)
        let error = entry.event == "error"
        return HStack(spacing: 5) {
            Text(entry.date, format: .verbatim(
                "\(hour: .twoDigits(clock: .twentyFourHour, hourCycle: .zeroBased)):\(minute: .twoDigits)",
                locale: .current, timeZone: .current, calendar: .current
            ))
                .monospacedDigit()
                .minimumScaleFactor(0.9)
                .frame(width: 33, alignment: .leading)
            Group {
                if entry.event == "restored" {
                    Circle().strokeBorder(Color(.forestSecondary), lineWidth: 1)
                } else {
                    Circle().fill(Color(error ? .forestDanger : .forestAccent))
                }
            }
            .frame(width: 5.5, height: 5.5)
            .frame(width: 10)
            Text(entry.displayName)
                .font(.system(size: 12))
                .foregroundStyle(Color(.forestText))
                .frame(maxWidth: .infinity, alignment: .leading)
            Text(item.event)
                .foregroundStyle(Color(error ? .forestDanger : .forestSecondary))
                .frame(width: error ? 24 : 37, alignment: .leading)
            Text(item.reason)
                .minimumScaleFactor(0.87)
                .frame(width: error ? 48 : 35, alignment: .trailing)
        }
        .font(.system(size: 11.5))
        .foregroundStyle(Color(.forestMetadata))
        .lineLimit(1)
        .help("\(entry.displayName) · \(item.event) · \(item.reason)")
        .accessibilityElement(children: .combine)
    }
}

struct ActivityPresentation {
    let event: String
    let reason: String

    init(_ entry: LogEntry) {
        switch entry.event {
        case "optimized": event = "已优化"
        case "restored": event = "已恢复"
        case "error": event = "错误"
        default: event = entry.event
        }

        switch entry.reason {
        case "activated": reason = "激活"
        case "already_hidden": reason = "已隐藏"
        case "hide_failed": reason = "隐藏失败"
        case "minimize_failed": reason = "最小化失败"
        case "app_quit": reason = "退出"
        case "disabled": reason = "已关闭"
        case "manual": reason = "手动"
        case let value where value.hasPrefix("background+"):
            reason = String(value.dropFirst("background".count))
        case let value where value.contains("accessibility") || value.contains("ax_not") || value.contains("not_trusted"):
            reason = "需授权"
        default: reason = entry.reason
        }
    }
}
