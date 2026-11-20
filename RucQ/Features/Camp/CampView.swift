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
            Tab(value: CampTab.guide) {
                page("合宿のしおり") { GuidebookView(camp: camp) }
            } label: {
                Label("Guide", systemImage: "book").environment(\.symbolVariants, .none)
            }
            Tab(value: CampTab.schedule) {
                page("スケジュール") { ScheduleView(camp: camp) }
            } label: {
                Label("Schedule", systemImage: "clock").environment(\.symbolVariants, .none)
            }
            Tab(value: CampTab.room) {
                page("部屋情報") { RoomsView(camp: camp) }
            } label: {
                Label("Room", systemImage: "square.grid.2x2").environment(\.symbolVariants, .none)
            }
            Tab(value: CampTab.activity) {
                page("アクティビティ") { ActivitiesView(camp: camp, onOpenRollCall: { rollCallId = $0 }) }
            } label: {
                Label("Activity", systemImage: "envelope").environment(\.symbolVariants, .none)
            }
            Tab(value: CampTab.user) {
                page("ユーザー情報") { UserInfoView(camp: camp) }
            } label: {
                Label("User", systemImage: "person.crop.circle").environment(\.symbolVariants, .none)
            }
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
        .safeAreaBar(edge: .top) {
            NavHeader(title: title, isArchived: camp.isEnded(), onBackToTop: onBackToTop)
        }
    }
}

enum CampTab: Hashable { case guide, schedule, room, activity, user }

private struct IdentifiedInt: Identifiable, Hashable { let id: Int }
