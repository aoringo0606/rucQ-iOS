import SwiftUI

@main
struct RucQApp: App {
    var body: some Scene {
        WindowGroup {
            RootView()
        }
    }
}

struct RootView: View {
    enum Route: Equatable {
        case top
        case camp(Camp, CampTab)
    }

    @State private var route: Route?
    @State private var cameBack = false
    @Environment(\.scenePhase) private var scenePhase
    private let store = Store.shared
    private let session = Session.shared
    private let queue = SendQueue.shared

    var body: some View {
        ZStack {
            switch route {
            case .none:
                BackgroundPattern(variant: .primary)
            case .top:
                TopView(onOpen: { camp in route = .camp(camp, .user) }, onRetry: { Task { await bootstrap() } })
                    .transition(.opacity)
            case let .camp(camp, tab):
                CampView(camp: camp, initialTab: tab, onBackToTop: {
                    cameBack = true
                    route = .top
                })
                .id(camp.id)
                .transition(.opacity)
            }
        }
        .animation(.default, value: route)
        .task { await bootstrap() }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                queue.kick()
                Task { await store.prefetch() }
            }
        }
        .sheet(isPresented: Binding(get: { session.needsLogin }, set: { session.needsLogin = $0 })) {
            LoginView {
                session.needsLogin = false
                queue.kick()
                Task { await bootstrap() }
            }
        }
        .alert(
            queue.failureMessage ?? "",
            isPresented: Binding(get: { queue.failureMessage != nil }, set: { if !$0 { queue.failureMessage = nil } })
        ) {
            Button("OK", role: .cancel) {}
        }
    }

    private func bootstrap() async {
        decideRoute()
        await session.ensureUserId()
        await store.camps.load()
        if let latest = store.latestCamp {
            await store.me(latest.id).load()
        }
        decideRoute()
        queue.kick()
    }

    private func decideRoute() {
        guard store.camps.value != nil || store.camps.phase == .failed else { return }
        switch route {
        case .none, .top:
            if !cameBack, let latest = store.latestCamp, !latest.isEnded() {
                route = .camp(latest, .guide)
            } else if route == nil {
                route = .top
            }
        case .camp:
            break
        }
    }
}
