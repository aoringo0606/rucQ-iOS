import SwiftUI

struct RoomStatusSheet: View {
    let camp: Camp
    let room: Room
    @Environment(\.dismiss) private var dismiss
    @State private var status: RoomStatus.Kind?
    @State private var word = ""
    @State private var showHistory = false

    private var logs: Remote<[RoomStatusLog]> { Store.shared.statusLogs(room.id) }
    private var isWordTooLong: Bool { word.count > 64 }
    private var isDisabled: Bool {
        isWordTooLong || (status == room.status.type && word == room.status.topic)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            GlassIconButton(systemName: "xmark") { dismiss() }
                .padding(.horizontal, 16)
                .padding(.top, 14)
                .accessibilityIdentifier("closeRoomStatus")
            ScrollView {
                VStack(spacing: 16) {
                    Text(room.name).font(.reddit(24, .bold)).tracking(2.4).foregroundStyle(RucQColor.primary)
                    HStack(spacing: 8) {
                        ForEach(room.members, id: \.id) { Avatar(userId: $0.id, size: 30) }
                    }
                    HStack(spacing: 32) {
                        radio("アクティブ", .active, RucQColor.green)
                        radio("休憩中", .inactive, RucQColor.red)
                    }
                    ZStack(alignment: .topLeading) {
                        TextField("", text: $word, axis: .vertical)
                            .font(.mplus(15))
                            .lineLimit(3, reservesSpace: true)
                            .padding(.horizontal, 12)
                            .padding(.top, 18)
                            .padding(.bottom, 12)
                            .frame(height: 100, alignment: .top)
                            .overlay(RoundedRectangle(cornerRadius: 6).stroke(isWordTooLong ? RucQColor.red : RucQColor.fieldBorder))
                            .accessibilityIdentifier("roomTopic")
                        Text("ひとこと")
                            .font(.mplus(11))
                            .foregroundStyle(isWordTooLong ? RucQColor.red : RucQColor.label)
                            .padding(.horizontal, 4)
                            .background(.white)
                            .offset(x: 7, y: -7)
                    }
                    if isWordTooLong {
                        Text("ひとことが長すぎます").font(.mplus(12)).foregroundStyle(RucQColor.red)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    if let list = logs.value, !list.isEmpty {
                        Button { withAnimation { showHistory.toggle() } } label: {
                            HStack {
                                HStack(spacing: 8) {
                                    MDIIcon("history", size: 20)
                                    Text("履歴を見る").font(.mplus(14, .bold))
                                }
                                Spacer()
                                MDIIcon(showHistory ? "chevron-up" : "chevron-down", size: 22)
                            }
                            .padding(.horizontal, 4)
                            .padding(.top, 12)
                            .padding(.bottom, 8)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("showHistory")
                        if showHistory {
                            VStack(spacing: 0) {
                                ForEach(Array(list.enumerated()), id: \.offset) { _, log in
                                    HStack(spacing: 0) {
                                        Text(DateText.historyStamp(log.updatedAt))
                                            .font(.reddit(12, .semibold))
                                            .foregroundStyle(RucQColor.gray666)
                                        HStack(spacing: 6) {
                                            Circle().fill(roomStatusColor(log.type)).frame(width: 10, height: 10)
                                            Text(statusLabel(log.type)).font(.mplus(13, .bold))
                                        }
                                        .padding(.leading, 12)
                                        Spacer(minLength: 8)
                                        Text(log.topic).font(.mplus(13)).lineLimit(1)
                                    }
                                    .padding(.horizontal, 4)
                                    .padding(.vertical, 8)
                                }
                            }
                        }
                    }
                    Button { update() } label: {
                        Text("更新")
                            .font(.mplus(14, .bold))
                            .tracking(1.4)
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                            .background(isDisabled ? Color(hex: 0xFFB06B) : RucQColor.primary, in: RoundedRectangle(cornerRadius: 5))
                    }
                    .buttonStyle(FlatButtonStyle())
                    .disabled(isDisabled)
                    .accessibilityIdentifier("updateRoomStatus")
                }
                .padding(.horizontal, 24)
                .padding(.top, 4)
                .padding(.bottom, 24)
            }
        }
        .padding(.top, 16)
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .presentationBackground(.white)
        .onAppear {
            status = room.status.type
            word = room.status.topic
        }
        .task { await logs.load(campEnded: camp.isEnded()) }
    }

    private func statusLabel(_ t: RoomStatus.Kind?) -> String {
        switch t {
        case .active: "アクティブ"
        case .inactive: "休憩中"
        case nil: "未設定"
        }
    }

    private func radio(_ label: String, _ value: RoomStatus.Kind, _ color: Color) -> some View {
        Button { status = value } label: {
            HStack(spacing: 8) {
                ZStack {
                    Circle().stroke(status == value ? color : RucQColor.gray666, lineWidth: 2).frame(width: 18, height: 18)
                    if status == value { Circle().fill(color).frame(width: 10, height: 10) }
                }
                .frame(width: 20, height: 20)
                Text(label).font(.mplus(15)).foregroundStyle(.black)
            }
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("radio-\(value.rawValue)")
    }

    private func update() {
        SendQueue.shared.enqueue(.roomStatus(campId: camp.id, roomId: room.id, status: RoomStatus(type: status, topic: word)))
        dismiss()
    }
}
