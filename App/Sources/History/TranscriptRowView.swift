import Foundation
import SwiftUI
import WorkToolsCore

struct TranscriptRowView: View {
    let transcript: Transcript

    /// 时长文案。不足 1 小时显示 `mm:ss`（28:04），
    /// 超过 1 小时显示 `h:mm:ss`（1:02:33）——见设计稿第 10 屏表格。
    private var durationText: String {
        let total = Int(transcript.sourceDuration.rounded())
        let hours = total / 3600
        let minutes = (total % 3600) / 60
        let seconds = total % 60
        if hours > 0 {
            return String(format: "%d:%02d:%02d", hours, minutes, seconds)
        }
        return String(format: "%02d:%02d", minutes, seconds)
    }

    /// 时间文案。今天 / 昨天显示时刻，其余只显示月日
    /// （今天 14:32 / 昨天 20:05 / 12月15日）——见设计稿第 10 屏表格。
    private var timeText: String {
        let created = transcript.createdAt
        let calendar = Calendar.current

        let clock = DateFormatter()
        clock.locale = Locale(identifier: "zh_Hans_CN")
        clock.dateFormat = "HH:mm"

        if calendar.isDateInToday(created) {
            return "今天 " + clock.string(from: created)
        }
        if calendar.isDateInYesterday(created) {
            return "昨天 " + clock.string(from: created)
        }

        let monthDay = DateFormatter()
        monthDay.locale = Locale(identifier: "zh_Hans_CN")
        monthDay.dateFormat = "M月d日"
        return monthDay.string(from: created)
    }

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "doc.text.fill")
                .font(.system(size: 18, weight: .medium))
                .foregroundStyle(Theme.primary)
                .frame(width: 40, height: 40)
                .background(Theme.primarySoft)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

            VStack(alignment: .leading, spacing: 2) {
                Text(transcript.title)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(Theme.textPrimary)
                    .lineLimit(1)
                Text("\(durationText) · \(transcript.segments.count) 条")
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.textSecondary)
            }

            Spacer(minLength: 8)

            // 行尾的箭头由 List 里的 NavigationLink 自带（系统 disclosure indicator），
            // 这里不再手画一个，避免出现两个箭头。与 SettingsView 的行保持一致。
            Text(timeText)
                .font(.system(size: 13))
                .foregroundStyle(Theme.textMuted)
                .lineLimit(1)
        }
        .padding(.vertical, 12)
        .padding(.horizontal, 16)
        .contentShape(Rectangle())
    }
}
