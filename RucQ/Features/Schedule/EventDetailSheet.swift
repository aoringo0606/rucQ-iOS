import SwiftUI

struct EventDetailSheet: View {
    let event: CampEvent
    let canEdit: Bool
    let onEdit: () -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var height: CGFloat = 320

    private var isMoment: Bool { event.isMoment }
    private var textColor: Color { isMoment ? .black : .white }

    private var timeText: String {
        if isMoment { return DateText.timeNoPad(event.startTime) }
        return "\(DateText.timeNoPad(event.startTime)) - \(DateText.timeNoPad(event.endTime))"
    }

    private var organizer: String {
        if case let .duration(d) = event { return d.organizerId }
        return "traP"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                GlassIconButton(systemName: "xmark") { dismiss() }
                    .accessibilityIdentifier("closeEventDetail")
                Spacer()
                if canEdit, case .duration = event {
                    GlassIconButton(systemName: "square.and.pencil", color: event.color, action: onEdit)
                        .accessibilityIdentifier("editEvent")
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 2)
            .padding(.bottom, 4)

            VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 8) {
                    Text(event.name)
                        .font(.mplus(24, .bold))
                        .tracking(0.48)
                    HStack(spacing: 6) {
                        Text("\(DateText.dayNoPad(event.startTime)) (\(DateText.weekday(event.startTime)))")
                        Text(timeText)
                    }
                    .font(.reddit(14, .bold))
                    HStack(spacing: 4) {
                        MDIIcon("map-marker-outline", size: 16, color: textColor)
                        Text(event.location).font(.mplus(14, .bold))
                    }
                }
                .foregroundStyle(textColor)
                .padding(20)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(event.color, in: RoundedRectangle(cornerRadius: 6))

                MarkdownView(event.description, bodySize: 15, lineHeight: 1.6)
                    .padding(.horizontal, 4)

                HStack(spacing: 10) {
                    Text("主催").font(.mplus(12, .bold)).foregroundStyle(RucQColor.organizerLabel)
                    Avatar(userId: organizer, size: 26)
                    Text("@\(organizer)").font(.mplus(15, .medium))
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .background(RucQColor.organizerBackground, in: RoundedRectangle(cornerRadius: 5))
            }
            .padding(.horizontal, 16)
            .padding(.top, 6)
            .padding(.bottom, 44)
        }
        .padding(.top, 16)
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height = $0 }
        .presentationDetents([.height(height)])
        .presentationDragIndicator(.visible)
        .presentationBackground(.white)
    }
}
