import Foundation
import Testing
@testable import RucQ

@MainActor struct LogicTests {
    private func camp(_ start: String, _ end: String) -> Camp {
        Camp(id: 1, displayId: "c", name: "c", guidebook: "", isDraft: false, isRegistrationOpen: true,
             isPaymentOpen: true, dateStart: start, dateEnd: end)
    }

    private func jst(_ s: String) -> Date {
        let f = ISO8601DateFormatter()
        return f.date(from: s)!
    }

    @Test func layoutSeparatesDaysAndGroups() {
        let c = camp("2027-03-05", "2027-03-07")
        let events: [CampEvent] = [
            .official(OfficialEvent(id: 1, name: "集合・出発", description: "", location: "最寄り駅",
                                    timeStart: jst("2027-03-05T09:00:00+09:00"), timeEnd: jst("2027-03-05T10:00:00+09:00"))),
            .duration(DurationEvent(id: 2, name: "ボードゲーム大会", description: "", location: "大広間",
                                    timeStart: jst("2027-03-05T19:00:00+09:00"), timeEnd: jst("2027-03-05T21:00:00+09:00"),
                                    organizerId: "alice", displayColor: .blue)),
            .duration(DurationEvent(id: 4, name: "重なり", description: "", location: "x",
                                    timeStart: jst("2027-03-05T20:00:00+09:00"), timeEnd: jst("2027-03-05T22:00:00+09:00"),
                                    organizerId: "bob", displayColor: .red)),
            .moment(MomentEvent(id: 3, name: "夕食", description: "", location: "",
                                time: jst("2027-03-06T18:00:00+09:00"))),
        ]
        let days = EventLayout.layout(events: events, camp: c)
        #expect(days.count == 3)
        #expect(days[0].groups.count == 5)
        let overlap = days[0].groups[3]
        #expect(overlap.columns == 2)
        #expect(Set(overlap.durationEvents.map(\.column)) == [0, 1])
        #expect(days[1].groups.flatMap(\.rows).contains { $0.stampAlign == .center })
        #expect(days[2].groups.isEmpty)
    }
}
