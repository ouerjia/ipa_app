import SwiftUI

struct PythonRefView: View {
    @StateObject private var store = SnippetStore()

    @State private var query = ""
    @State private var expanded = Set<String>()
    @State private var showEditor = false
    @State private var editorTarget: Snippet?

    private var filteredGroups: [PyGroup] {
        let q = query.trimmingCharacters(in: .whitespaces).lowercased()
        guard !q.isEmpty else { return PythonRef.groups }
        return PythonRef.groups.compactMap { group in
            let entries = group.entries.filter {
                $0.title.lowercased().contains(q)
                    || $0.code.lowercased().contains(q)
                    || $0.note.lowercased().contains(q)
            }
            return entries.isEmpty ? nil : PyGroup(id: group.id, name: group.name,
                                                   emoji: group.emoji, entries: entries)
        }
    }

    private var filteredSnippets: [Snippet] {
        let q = query.trimmingCharacters(in: .whitespaces).lowercased()
        guard !q.isEmpty else { return store.items }
        return store.items.filter {
            $0.title.lowercased().contains(q) || $0.code.lowercased().contains(q)
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: M.gap) {
                mySnippets

                if filteredGroups.isEmpty && filteredSnippets.isEmpty {
                    emptyHint
                }

                ForEach(filteredGroups) { group in
                    VStack(alignment: .leading, spacing: 10) {
                        SectionLabel("\(group.emoji) \(group.name)", trailing: "\(group.entries.count) 条")

                        Card(padding: 0) {
                            VStack(spacing: 0) {
                                ForEach(Array(group.entries.enumerated()), id: \.element.id) { index, entry in
                                    entryRow(entry)
                                    if index < group.entries.count - 1 {
                                        Divider().padding(.leading, 14)
                                    }
                                }
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, M.screen)
            .padding(.top, 6)
            .padding(.bottom, 30)
        }
        .background(T.page)
        .searchable(text: $query, prompt: "搜语法、函数名、片段")
        .navigationTitle("Python 速查")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showEditor) {
            SnippetEditor(snippet: editorTarget) { title, code in
                saveSnippet(title: title, code: code)
            }
        }
    }

    // MARK: 我的片段

    private var mySnippets: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                SectionLabel("我的片段", trailing: store.items.isEmpty ? nil : "\(store.items.count) 条")
                Spacer(minLength: 8)
                Button {
                    editorTarget = Snippet(title: "", code: "")
                    showEditor = true
                } label: {
                    Label("新建", systemImage: "plus")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(T.accent)
                }
            }

            if filteredSnippets.isEmpty {
                Button {
                    editorTarget = Snippet(title: "", code: "")
                    showEditor = true
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "square.and.pencil")
                            .font(.system(size: 14))
                            .foregroundStyle(T.accent)
                        Text(store.items.isEmpty ? "记下自己的 Python 片段" : "没匹配到片段")
                            .font(.system(size: 13))
                            .foregroundStyle(.secondary)
                        Spacer()
                    }
                    .padding(14)
                    .background(T.card, in: RoundedRectangle(cornerRadius: M.cardRadius, style: .continuous))
                }
                .buttonStyle(.plain)
            } else {
                Card(padding: 0) {
                    VStack(spacing: 0) {
                        ForEach(Array(filteredSnippets.enumerated()), id: \.element.id) { index, snippet in
                            snippetRow(snippet)
                            if index < filteredSnippets.count - 1 {
                                Divider().padding(.leading, 14)
                            }
                        }
                    }
                }
            }
        }
    }

    private func snippetRow(_ snippet: Snippet) -> some View {
        HStack(spacing: 10) {
            Button {
                editorTarget = snippet
                showEditor = true
            } label: {
                HStack(spacing: 10) {
                    Image(systemName: "chevron.left.forwardslash.chevron.right")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(T.accent)
                        .frame(width: 26, height: 26)
                        .background(T.accent.opacity(0.1),
                                    in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                    VStack(alignment: .leading, spacing: 2) {
                        Text(snippet.title.isEmpty ? "未命名片段" : snippet.title)
                            .font(.system(size: 13, weight: .medium))
                            .lineLimit(1)
                        Text(snippet.code.split(separator: "\n").first.map(String.init) ?? "空")
                            .font(.system(size: 10, design: .monospaced))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                    Spacer(minLength: 6)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            Menu {
                Button {
                    UIPasteboard.general.string = snippet.code
                } label: { Label("复制代码", systemImage: "doc.on.doc") }
                Button {
                    editorTarget = snippet
                    showEditor = true
                } label: { Label("编辑", systemImage: "pencil") }
                Button(role: .destructive) {
                    store.remove(snippet.id)
                } label: { Label("删除", systemImage: "trash") }
            } label: {
                Image(systemName: "ellipsis")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .frame(width: 30, height: 30)
                    .contentShape(Rectangle())
            }
        }
        .padding(.horizontal, 14)
        .frame(height: 56)
    }

    private func saveSnippet(title: String, code: String) {
        var snippet = editorTarget ?? Snippet(title: title, code: code)
        snippet.title = title.trimmingCharacters(in: .whitespacesAndNewlines)
        snippet.code = code
        snippet.updatedAt = Date()
        store.upsert(snippet)
        showEditor = false
    }

    // MARK: 速查条目

    private func entryRow(_ entry: PyEntry) -> some View {
        let isOpen = expanded.contains(entry.id)
        return VStack(alignment: .leading, spacing: 0) {
            Button {
                withAnimation(.easeInOut(duration: 0.18)) {
                    if isOpen {
                        expanded.remove(entry.id)
                    } else {
                        expanded.insert(entry.id)
                    }
                }
            } label: {
                HStack(spacing: 8) {
                    Text(entry.title)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(.primary)
                    Spacer(minLength: 6)
                    if !entry.note.isEmpty {
                        Text("注").font(.system(size: 9, weight: .bold))
                            .foregroundStyle(T.fair)
                            .frame(width: 16, height: 16)
                            .background(T.fair.opacity(0.14), in: Circle())
                    }
                    Image(systemName: "chevron.down")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundStyle(.tertiary)
                        .rotationEffect(.degrees(isOpen ? 180 : 0))
                }
                .padding(.horizontal, 14)
                .frame(height: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if isOpen {
                VStack(alignment: .leading, spacing: 8) {
                    CodeBlock(code: entry.code)
                    if !entry.note.isEmpty {
                        Text(entry.note)
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(.horizontal, 12)
                .padding(.bottom, 12)
            }
        }
    }

    private var emptyHint: some View {
        VStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 26))
                .foregroundStyle(.tertiary)
            Text("没找到相关内容")
                .font(.system(size: 13, weight: .medium))
            Text("试试搜 list、json、class 这类关键词")
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 40)
    }
}

struct CodeBlock: View {
    let code: String
    @State private var copied = false

    var body: some View {
        ZStack(alignment: .topTrailing) {
            ScrollView(.horizontal, showsIndicators: false) {
                Text(code)
                    .font(.system(size: 11.5, design: .monospaced))
                    .textSelection(.enabled)
                    .padding(12)
                    .padding(.trailing, 26)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .background(Color(uiColor: .tertiarySystemFill),
                        in: RoundedRectangle(cornerRadius: 11, style: .continuous))

            Button {
                UIPasteboard.general.string = code
                withAnimation { copied = true }
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.4) {
                    withAnimation { copied = false }
                }
            } label: {
                Image(systemName: copied ? "checkmark" : "doc.on.doc")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(copied ? T.strong : T.accent)
                    .frame(width: 26, height: 26)
                    .background(Color(uiColor: .secondarySystemGroupedBackground),
                                in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                    .padding(6)
            }
            .buttonStyle(.plain)
        }
    }
}

struct SnippetEditor: View {
    let snippet: Snippet?
    let onSave: (String, String) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var title: String
    @State private var code: String

    init(snippet: Snippet?, onSave: @escaping (String, String) -> Void) {
        self.snippet = snippet
        self.onSave = onSave
        _title = State(initialValue: snippet?.title ?? "")
        _code = State(initialValue: snippet?.code ?? "")
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("标题") {
                    TextField("例如：读取 JSON 文件", text: $title)
                }
                Section("代码") {
                    TextEditor(text: $code)
                        .font(.system(size: 12, design: .monospaced))
                        .frame(minHeight: 260)
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.never)
                }
            }
            .navigationTitle(snippet == nil ? "新建片段" : "编辑片段")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("保存") {
                        onSave(title, code)
                        dismiss()
                    }
                    .fontWeight(.semibold)
                    .disabled(title.trimmingCharacters(in: .whitespaces).isEmpty && code.isEmpty)
                }
            }
        }
    }
}
