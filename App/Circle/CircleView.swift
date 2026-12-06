import SwiftUI
import WirdCore

struct CircleView: View {
    @Environment(AppModel.self) private var model
    @Binding var pendingJoinCode: String?
    @State private var creating = false
    @State private var joining = false

    var body: some View {
        NavigationStack {
            ScrollView {
                if let circle = model.circles.primary {
                    CircleDetail(circle: circle)
                } else {
                    emptyState
                }
            }
            .scrollIndicators(.hidden)
            .background(Palette.paper.ignoresSafeArea())
            .sheet(isPresented: $creating) { CreateCircleSheet() }
            .sheet(isPresented: $joining) { JoinCircleSheet(code: pendingJoinCode ?? "") }
            .onChange(of: pendingJoinCode) { _, code in if code != nil { joining = true } }
        }
    }

    private var emptyState: some View {
        VStack(spacing: 0) {
            ZStack {
                SkyBackground(phase: .dusk)
                JuzMiniGrid().padding(28)
            }
            .frame(height: 300)
            .clipShape(RoundedRectangle(cornerRadius: Metrics.heroRadius, style: .continuous))
            .padding(.top, 12)

            Text(Copy.Circle.createTitle).font(Typo.display(30)).foregroundStyle(Palette.ink).padding(.top, 26)
            Text(Copy.Circle.createBody)
                .font(Typo.body).foregroundStyle(Palette.ink2)
                .multilineTextAlignment(.center).lineSpacing(4)
                .padding(.top, 8).padding(.horizontal, 12)
            Button(Copy.Circle.createButton) { creating = true }
                .buttonStyle(PrimaryButtonStyle())
                .padding(.top, 26)
            Button(Copy.Circle.joinButton) { joining = true }
                .buttonStyle(QuietButtonStyle())
                .padding(.top, 6)
        }
        .padding(.horizontal, Metrics.gutter)
    }
}

/// Decorative 6×5 grid for the empty state.
private struct JuzMiniGrid: View {
    var body: some View {
        let lit: Set<Int> = [1, 2, 3, 7, 8, 13, 14, 15, 19, 25, 26]
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 7), count: 6), spacing: 7) {
            ForEach(1...30, id: \.self) { j in
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(lit.contains(j) ? Palette.member(j / 6) : .white.opacity(0.1))
                    .aspectRatio(1, contentMode: .fit)
                    .overlay(Text(j.ar).font(Typo.display(15)).foregroundStyle(.white.opacity(lit.contains(j) ? 1 : 0.5)))
            }
        }
    }
}

struct CircleDetail: View {
    @Environment(AppModel.self) private var model
    let circle: ReadingCircle

    private func colorIndex(_ memberID: String?) -> Int {
        circle.members.firstIndex { $0.id == memberID } ?? 0
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 4) {
                Text(Copy.Circle.title).font(Typo.caption).foregroundStyle(Palette.ink2)
                Text(circle.name).font(Typo.display(32)).foregroundStyle(Palette.ink)
                HStack(spacing: 8) {
                    Text("\(Copy.Circle.members(circle.members.count, CircleService.memberLimit(premium: model.isPremium))) · \(Copy.Circle.codeLabel)")
                        .font(Typo.caption).foregroundStyle(Palette.ink2)
                    Text(circle.code)
                        .font(.system(size: 13, weight: .bold, design: .monospaced))
                        .tracking(2)
                        .foregroundStyle(Palette.ink)
                        .padding(.horizontal, 10).padding(.vertical, 3)
                        .overlay(RoundedRectangle(cornerRadius: 10).stroke(Palette.ink3, style: StrokeStyle(lineWidth: 1, dash: [3, 3])))
                        .environment(\.layoutDirection, .leftToRight)
                        .textSelection(.enabled)
                }
            }
            .padding(.top, 10)

            SectionHeader(title: Copy.Circle.todayTitle, trailing: Copy.Home.circleSummary(circle.doneTodayCount, circle.members.count))
                .padding(.top, 22)
            VStack(spacing: 0) {
                ForEach(Array(circle.members.enumerated()), id: \.element.id) { i, m in
                    MemberRow(member: m, colorIndex: i, isMe: m.id == model.circles.myID)
                    if i < circle.members.count - 1 { Divider().overlay(Palette.line) }
                }
            }
            .padding(.horizontal, 16).padding(.vertical, 4)
            .background(Palette.card, in: RoundedRectangle(cornerRadius: Metrics.cardRadius, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: Metrics.cardRadius, style: .continuous).stroke(Palette.line))
            .padding(.top, 10)

            SectionHeader(title: Copy.Circle.khatmahTitle, trailing: Copy.Circle.juzDone(circle.juzDoneCount))
                .padding(.top, 24)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 6), spacing: 6) {
                ForEach(circle.khatmah) { slot in
                    JuzTile(slot: slot, color: Palette.member(colorIndex(slot.memberID)),
                            mine: slot.memberID == model.circles.myID) {
                        if slot.memberID == model.circles.myID { model.circles.toggleJuz(slot.juz, in: circle.id) }
                    }
                }
            }
            .padding(.top, 10)
            .sensoryFeedback(.selection, trigger: circle.juzDoneCount)

            ShareLink(item: Copy.Circle.inviteMessage(code: circle.code, link: model.circles.inviteURL(for: circle).absoluteString)) {
                Label(Copy.Circle.invite, systemImage: "square.and.arrow.up")
            }
            .buttonStyle(PrimaryButtonStyle(fill: Palette.whatsapp, text: .white))
            .simultaneousGesture(TapGesture().onEnded { Analytics.track(.inviteShared) })
            .padding(.top, 20)
        }
        .padding(.horizontal, Metrics.gutter)
        .padding(.bottom, 30)
    }
}

struct MemberRow: View {
    let member: CircleMember
    let colorIndex: Int
    let isMe: Bool

    var body: some View {
        HStack(spacing: 12) {
            Avatar(name: member.name, colorIndex: colorIndex, size: 34)
            VStack(alignment: .leading, spacing: 6) {
                Text(isMe ? "\(member.name) (\(Copy.Circle.you))" : member.name)
                    .font(Typo.bodyBold).foregroundStyle(Palette.ink)
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule().fill(Palette.line)
                        Capsule().fill(member.isDoneToday ? Palette.sage : Palette.ink)
                            .frame(width: geo.size.width * member.progress)
                    }
                }
                .frame(height: 5)
            }
            Group {
                if member.isDoneToday {
                    Label(Copy.Common.done, systemImage: "checkmark").labelStyle(.titleAndIcon)
                        .foregroundStyle(Palette.sage)
                } else {
                    Text(Copy.Home.progress(member.todayPages, member.todayTarget)).foregroundStyle(Palette.ink2)
                }
            }
            .font(Typo.captionBold)
            .frame(minWidth: 56, alignment: .trailing)
        }
        .padding(.vertical, 10)
        .accessibilityElement(children: .combine)
    }
}

struct JuzTile: View {
    let slot: JuzSlot
    let color: Color
    let mine: Bool
    let toggle: () -> Void

    var body: some View {
        Button(action: toggle) {
            VStack(spacing: 5) {
                Text(slot.juz.ar).font(Typo.display(19)).foregroundStyle(slot.done ? .white : Palette.ink)
                Circle().fill(slot.done ? .white.opacity(0.7) : color).frame(width: 7, height: 7)
            }
            .frame(maxWidth: .infinity)
            .aspectRatio(1, contentMode: .fit)
            .background(slot.done ? color : Palette.card, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(mine && !slot.done ? color : (slot.done ? .clear : Palette.line), lineWidth: mine && !slot.done ? 1.5 : 1))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Copy.Reader.juz(slot.juz))
        .accessibilityValue(slot.done ? "مكتمل" : "")
    }
}

struct CreateCircleSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var myName = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(Copy.Circle.createTitle).font(Typo.display(28)).foregroundStyle(Palette.ink)
            TextField(Copy.Circle.namePlaceholder, text: $name)
                .padding(14).background(Palette.card, in: RoundedRectangle(cornerRadius: 16)).overlay(RoundedRectangle(cornerRadius: 16).stroke(Palette.line))
            TextField(Copy.Circle.yourName, text: $myName)
                .padding(14).background(Palette.card, in: RoundedRectangle(cornerRadius: 16)).overlay(RoundedRectangle(cornerRadius: 16).stroke(Palette.line))
            Spacer()
            Button(Copy.Circle.createButton) {
                let display = myName.isEmpty ? model.settings.displayName : myName
                if !myName.isEmpty { model.settings.displayName = myName }
                _ = model.circles.create(name: name.isEmpty ? Copy.Circle.title : name, myName: display.isEmpty ? Copy.Circle.you : display)
                model.circles.reportProgress(pages: model.pagesReadToday, target: model.targetToday, streak: model.streak)
                dismiss()
            }
            .buttonStyle(PrimaryButtonStyle())
        }
        .padding(24)
        .background(Palette.paper.ignoresSafeArea())
        .environment(\.layoutDirection, .rightToLeft)
        .presentationDetents([.medium])
        .onAppear { myName = model.settings.displayName }
    }
}

struct JoinCircleSheet: View {
    @Environment(AppModel.self) private var model
    @State var code: String
    @State private var message: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(Copy.Circle.joinButton).font(Typo.display(28)).foregroundStyle(Palette.ink)
            TextField("K7Q2MX", text: $code)
                .font(.system(size: 22, weight: .bold, design: .monospaced))
                .textInputAutocapitalization(.characters)
                .autocorrectionDisabled()
                .multilineTextAlignment(.center)
                .padding(14).background(Palette.card, in: RoundedRectangle(cornerRadius: 16)).overlay(RoundedRectangle(cornerRadius: 16).stroke(Palette.line))
                .environment(\.layoutDirection, .leftToRight)
            if let message { Text(message).font(Typo.caption).foregroundStyle(Palette.ink2) }
            Spacer()
            Button(Copy.Common.next) {
                Task {
                    let ok = await model.circles.join(code: code, myName: model.settings.displayName)
                    if !ok { message = Copy.Circle.joinSoon }
                }
            }
            .buttonStyle(PrimaryButtonStyle())
            .disabled(code.count < 4)
        }
        .padding(24)
        .background(Palette.paper.ignoresSafeArea())
        .environment(\.layoutDirection, .rightToLeft)
        .presentationDetents([.medium])
    }
}
