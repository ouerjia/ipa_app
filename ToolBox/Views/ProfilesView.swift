import SwiftUI

struct ProfilesView: View {
    @EnvironmentObject private var profiles: ProfileStore
    @State private var query = ""
    @State private var showExport = false

    private var filtered: [Profile] {
        guard !query.trimmingCharacters(in: .whitespaces).isEmpty else { return profiles.items }
        let q = query.lowercased()
        return profiles.items.filter {
            $0.title.lowercased().contains(q)
                || $0.note.lowercased().contains(q)
                || $0.address.lowercased().contains(q)
                || DeviceKind.from($0.kind).label.contains(q)
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: M.gap) {
                if filtered.isEmpty {
                    emptyState
                } else {
                    VStack(alignment: .leading, spacing: 10) {
                        SectionLabel("全部档案", trailing: "\(filtered.count) 台")
                        Card(padding: 0) {
                            VStack(spacing: 0) {
                                ForEach(Array(filtered.enumerated()), id: \.element.id) { index, profile in
                                    NavigationLink {
                                        DeviceView(address: profile.address,
                                                   name: profile.title,
                                                   kind: DeviceKind.from(profile.kind))
                                    } label: {
                                        ProfileListRow(profile: profile)
                                    }
                                    .buttonStyle(.plain)
                                    .contextMenu {
                                        Button {
                                            profiles.toggleFavorite(profile.address)
                                        } label: {
                                            Label(profile.favorite ? "取消星标" : "加星标",
                                                  systemImage: profile.favorite ? "star.slash" : "star")
                                        }
                                        Button(role: .destructive) {
                                            profiles.remove(profile.address)
                                        } label: {
                                            Label("删除", systemImage: "trash")
                                        }
                                    }
                                    if index < filtered.count - 1 {
                                        Divider().padding(.leading, 62)
                                    }
                                }
                            }
                        }
                    }

                    Text("左滑或长按一行可以加星标、删除。")
                        .font(.system(size: 11))
                        .foregroundStyle(.tertiary)
                        .padding(.horizontal, 2)
                }
            }
            .padding(.horizontal, M.screen)
            .padding(.top, 6)
            .padding(.bottom, 30)
        }
        .background(T.page)
        .searchable(text: $query, prompt: "搜名称、备注、类型")
        .navigationTitle("设备档案")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    showExport = true
                } label: {
                    Image(systemName: "square.and.arrow.up")
                }
                .disabled(profiles.items.isEmpty)
            }
        }
        .sheet(isPresented: $showExport) {
            NavigationStack {
                ScrollView {
                    Text(profiles.exportJSON())
                        .font(.system(size: 10, design: .monospaced))
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(16)
                }
                .navigationTitle("导出 JSON")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("复制") {
                            UIPasteboard.general.string = profiles.exportJSON()
                        }
                    }
                }
            }
        }
    }

    private var emptyState: some View {
        VStack(spacing: 10) {
            Image(systemName: "tray")
                .font(.system(size: 30))
                .foregroundStyle(.tertiary)
            Text(profiles.items.isEmpty ? "还没有档案" : "没有匹配的档案")
                .font(.system(size: 15, weight: .semibold))
            Text(profiles.items.isEmpty ? "扫描设备后点右上角星标，就能存进这里" : "换个关键词试试")
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 48)
    }
}

struct ProfileListRow: View {
    let profile: Profile

    var body: some View {
        HStack(spacing: 12) {
            EmojiBadge(DeviceKind.from(profile.kind).emoji, size: 34)
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 5) {
                    Text(profile.title)
                        .font(.system(size: 14, weight: .medium))
                        .lineLimit(1)
                    if profile.favorite {
                        Image(systemName: "star.fill")
                            .font(.system(size: 9))
                            .foregroundStyle(T.fair)
                    }
                }
                Text(profile.note.isEmpty
                     ? "\(DeviceKind.from(profile.kind).label) · \(shortAddress(profile.address))"
                     : profile.note)
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Spacer(minLength: 8)
            Image(systemName: "chevron.right")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.tertiary)
        }
        .padding(.horizontal, 14)
        .frame(height: M.rowHeight)
        .contentShape(Rectangle())
    }
}
