import SwiftUI

struct CampView: View {
    let camp: Camp
    let onBackToTop: () -> Void
    @State private var tab: CampTab
    @State private var rollCallId: Int?

    init(camp: Camp, initialTab: CampTab, onBackToTop: @escaping () -> Void) {
        self.camp = camp
        self.onBackToTop = onBackToTop
        _tab = State(initialValue: initialTab)
    }

    var body: some View {
        TabView(selection: $tab) {
            page("合宿のしおり") { GuidebookView(camp: camp) }
                .tabItem { Label("Guide", systemImage: "book").environment(\.symbolVariants, .none) }
                .tag(CampTab.guide)
            page("スケジュール") { ScheduleView(camp: camp) }
                .tabItem { Label("Schedule", systemImage: "clock").environment(\.symbolVariants, .none) }
                .tag(CampTab.schedule)
            page("部屋情報") { RoomsView(camp: camp) }
                .tabItem { Label("Room", systemImage: "square.grid.2x2").environment(\.symbolVariants, .none) }
                .tag(CampTab.room)
            page("アクティビティ") { ActivitiesView(camp: camp, onOpenRollCall: { rollCallId = $0 }) }
                .tabItem { Label("Activity", systemImage: "envelope").environment(\.symbolVariants, .none) }
                .tag(CampTab.activity)
            page("ユーザー情報") { UserInfoView(camp: camp) }
                .tabItem { Label("User", systemImage: "person.crop.circle").environment(\.symbolVariants, .none) }
                .tag(CampTab.user)
        }
        .tint(RucQColor.tabTint)
        .fullScreenCover(item: Binding(get: { rollCallId.map(IdentifiedInt.init) }, set: { rollCallId = $0?.id })) { item in
            RollCallView(camp: camp, rollCallId: item.id) {
                rollCallId = nil
                tab = .activity
            }
        }
        .task {
            await Store.shared.me(camp.id).load(campEnded: camp.isEnded())
        }
    }

    private func page<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        ZStack {
            BackgroundPattern(variant: .light)
            content()
        }
        .topBar {
            NavHeader(title: title, isArchived: camp.isEnded(), onBackToTop: onBackToTop)
        }
    }
}

enum CampTab: Hashable { case guide, schedule, room, activity, user }

private struct IdentifiedInt: Identifiable, Hashable { let id: Int }
