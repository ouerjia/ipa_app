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
        List {
            if filtered.isEmpty {
                Section {
                    VStack(spacing: 8) {
                        Image(systemName: "tray")
                            .font(.system(size: 26))
                            .foregroundStyle(.tertiary)
                        Text(profiles.items.isEmpty ? "还没有档案，扫描后点星标即可收藏" : "没有匹配的档案")
                            .font(.system(size: 13))
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 26)
                    .listRowBackground(Color.clear)
                }
            } else {
                Section {
                    ForEach(filtered) { profile in
                        NavigationLink {
                            DeviceView(address: profile.address,
                                       name: profile.title,
                                       kind: DeviceKind.from(profile.kind))
                        } label: {
                            ProfileRow(profile: profile)
                                .padding(.vertical, 2)
                        }
                        .listRowInsets(EdgeInsets(top: 4, leading: 16, bottom: 4, trailing: 16))
                        .listRowBackground(Color.clear)
                        .swipeActions(edge: .trailing) {
                            Button(role: .destructive) {
                                profiles.remove(profile.address)
                            } label: {
                                Label("删除", systemImage: "trash")
                            }
                        }
                        .swipeActions(edge: .leading) {
                            Button {
                                profiles.toggleFavorite(profile.address)
                            } label: {
                                Label(profile.favorite ? "取消星标" : "星标",
                                      systemImage: profile.favorite ? "star.slash" : "star")
                            }
                            .tint(T.fair)
                        }
                    }
                } header: {
                    Text("共 \(filtered.count) 台")
                }
            }
        }
        .listStyle(.insetGrouped)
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
}
