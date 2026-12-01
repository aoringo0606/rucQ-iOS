import SwiftUI

struct RoomsView: View {
    let camp: Camp
    @State private var selected: Room?
    private var store: Store { .shared }

    var body: some View {
        let remote = store.roomGroups(camp.id)
        ScrollView {
            VStack(spacing: 24) {
                if remote.showsStale { StaleBadge(fetchedAt: remote.fetchedAt) }
                if remote.showsRetry {
                    RetryView { Task { await remote.load(force: true) } }
                } else if let groups = remote.value {
                    if groups.isEmpty {
                        EmptyStateView(icon: "view-grid", message: "\(camp.name)の部屋割は未定です")
                    }
                    ForEach(groups) { group in
                        VStack(spacing: 16) {
                            VStack(spacing: 6) {
                                Text(group.name).font(.mplus(15, .bold))
                                Rectangle().fill(.black).frame(width: 240, height: 1)
                            }
                            let cols = max(1, min(group.rooms.count, 2))
                            Grid(horizontalSpacing: 16, verticalSpacing: 16) {
                                ForEach(Array(stride(from: 0, to: group.rooms.count, by: cols)), id: \.self) { start in
                                    SwiftUI.GridRow {
                                        ForEach(group.rooms[start..<min(start + cols, group.rooms.count)]) { room in
                                            Button { selected = room } label: { RoomCard(room: displayed(room)) }
                                                .buttonStyle(.plain)
                                                .accessibilityIdentifier("room-\(room.name)")
                                        }
                                    }
                                }
                            }
                        }
                    }
                } else {
                    LoadingWithText(message: "部屋割を読み込み中…")
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 24)
            .padding(.bottom, 24)
        }
        .refreshable { await remote.load(force: true) }
        .task(id: camp.id) {
            await remote.load(campEnded: camp.isEnded())
            guard !camp.isEnded() else { return }
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(30))
                if Task.isCancelled { break }
                await remote.load()
            }
        }
        .sheet(item: $selected) { room in
            RoomStatusSheet(camp: camp, room: displayed(room))
        }
    }

    private func displayed(_ room: Room) -> Room {
        var r = room
        if let pending = SendQueue.shared.pendingRoomStatus(room.id) { r.status = pending }
        return r
    }
}

struct RoomCard: View {
    let room: Room

    var body: some View {
        let me = Session.shared.userId ?? ""
        let isMine = room.members.contains { $0.id == me }
        let ids = isMine ? [me] + room.members.map(\.id).filter { $0 != me } : room.members.map(\.id)
        VStack(spacing: 8) {
            Text(room.name)
                .font(.reddit(20, .bold))
                .tracking(2)
                .foregroundStyle(isMine ? .white : RucQColor.primary)
            Spacer(minLength: 0)
            FlowLayout(spacing: 7, centered: true) {
                ForEach(ids, id: \.self) { id in
                    Avatar(userId: id, size: 26, border: isMine && id == me ? .white : nil)
                }
            }
            Spacer(minLength: 0)
            Rectangle().fill(isMine ? Color.white : RucQColor.primary).frame(height: 1)
            HStack(spacing: 6) {
                Circle()
                    .fill(roomStatusColor(room.status.type))
                    .overlay(Circle().stroke(.white, lineWidth: 1.5))
                    .frame(width: 10, height: 10)
                Text(room.status.topic.isEmpty ? "未設定" : room.status.topic)
                    .font(.mplus(11, .bold))
                    .foregroundStyle(isMine ? .white : .black)
                    .lineLimit(1)
                Spacer(minLength: 0)
            }
        }
        .padding(.top, 12)
        .padding(.horizontal, 8)
        .padding(.bottom, 8)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(isMine ? RucQColor.primary : RucQColor.primaryLight, in: RoundedRectangle(cornerRadius: 6))
        .shadow(color: .black.opacity(0.12), radius: 1, x: 0, y: 2)
        .contentShape(Rectangle())
    }
}
