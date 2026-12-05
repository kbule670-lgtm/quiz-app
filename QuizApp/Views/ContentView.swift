import SwiftUI
import SwiftData

// 首页：四个 Tab —— 刷题 / 错题本 / 收藏 / 题库
// 她的规矩：题目全部随机顺序；单选（含判断）和多选是两个大类
struct ContentView: View {
    @Query private var questions: [Question]
    @State private var wrongOnly = false
    @State private var session: QuizSession?
    @State private var selectedCategory: String? = nil   // nil = 全部题库

    var wrongQuestions: [Question] { questions.filter(\.isInWrongBank) }
    var singlePool: [Question] { questions.filter { !$0.isMulti } }
    var multiPool: [Question] { questions.filter(\.isMulti) }

    // 分类（13 版）：按题库名分组，最新导入的题库排在前；同名批次合并成一类。
    private struct Category: Identifiable {
        var name: String
        var count: Int
        var id: String { name }
    }

    private var categories: [Category] {
        let grouped = Dictionary(grouping: questions, by: \.categoryName)
        return grouped.map { name, items in
            (name: name, count: items.count,
             latest: items.compactMap(\.importedAt).max() ?? .distantPast)
        }
        .sorted {
            if $0.latest != $1.latest { return $0.latest > $1.latest }
            return $0.name < $1.name
        }
        .map { Category(name: $0.name, count: $0.count) }
    }

    // 选中的分类若已被删掉（比如批次删除），自动回到「全部」，不留空筛
    var effectiveCategory: String? {
        guard let sel = selectedCategory else { return nil }
        return categories.contains { $0.name == sel } ? sel : nil
    }

    // 当前分类下的题（没选分类就是全部）
    var filteredQuestions: [Question] {
        guard let cat = effectiveCategory else { return questions }
        return questions.filter { $0.categoryName == cat }
    }

    var body: some View {
        TabView {
            quizTab
                .tabItem { Label("刷题", systemImage: "pencil.circle") }
            WrongBankView(startQuiz: { pool, mastery in startQuiz(pool, mastery: mastery) })
                .tabItem { Label("错题本", systemImage: "xmark.circle") }
            FavoritesView(startQuiz: { pool, mastery in startQuiz(pool, mastery: mastery) })
                .tabItem { Label("收藏", systemImage: "star") }
            ImportView()
                .tabItem { Label("题库", systemImage: "tray.full") }
        }
        .fullScreenCover(item: $session) { s in
            QuizView(session: s)
        }
    }

    private var quizTab: some View {
        NavigationStack {
            VStack(spacing: 20) {
                if questions.isEmpty {
                    ContentUnavailableView(
                        "题库是空的",
                        systemImage: "tray",
                        description: Text("去「题库」页导入题库，或先载入示例题试试手")
                    )
                } else {
                    // 分类筛选（13 版）：横向一排「全部 + 每个题库名」，点一个只刷那个题库
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            categoryChip(title: "全部", count: questions.count,
                                         selected: effectiveCategory == nil) {
                                selectedCategory = nil
                            }
                            ForEach(categories) { cat in
                                categoryChip(title: cat.name, count: cat.count,
                                             selected: effectiveCategory == cat.name) {
                                    selectedCategory = cat.name
                                }
                            }
                        }
                        .padding(.vertical, 4)
                    }
                    // 先按分类筛、再按错题开关筛，两者取交集
                    let pool = filteredQuestions
                    let base = wrongOnly ? pool.filter(\.isInWrongBank) : pool
                    let singles = base.filter { !$0.isMulti }
                    let multis = base.filter(\.isMulti)
                    Toggle("只刷错题本（\(pool.filter(\.isInWrongBank).count) 道）", isOn: $wrongOnly)
                    Button(randomButtonTitle(baseCount: base.count)) {
                        startQuiz(base, mastery: wrongOnly)
                    }
                    .primaryGlassButton()
                    .controlSize(.large)
                    .disabled(base.isEmpty)
                    HStack(spacing: 12) {
                        Button("单选（含判断）\(singles.count) 道") {
                            startQuiz(singles, mastery: wrongOnly)
                        }
                        .primaryGlassButton()
                        .disabled(singles.isEmpty)
                        Button("多选 \(multis.count) 道") {
                            startQuiz(multis, mastery: wrongOnly)
                        }
                        .primaryGlassButton()
                        .disabled(multis.isEmpty)
                    }
                    if let cat = effectiveCategory {
                        Text("\(cat)共 \(pool.count) 道：单选（含判断）\(pool.filter { !$0.isMulti }.count) 道、多选 \(pool.filter(\.isMulti).count) 道")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    } else {
                        Text("题库共 \(questions.count) 道：单选（含判断）\(singlePool.count) 道、多选 \(multiPool.count) 道")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .padding()
            .navigationTitle("刷题")
        }
    }

    private func startQuiz(_ pool: [Question], mastery: Bool) {
        let s = QuizSession()
        s.start(questions: pool, shuffle: true, mastery: mastery)
        session = s
    }

    // 分类小胶囊：名字 + 该类题数，选中态实心、未选中浅底
    private func categoryChip(title: String, count: Int, selected: Bool,
                              action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text("\(title) \(count)")
                .font(.subheadline)
                .lineLimit(1)
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .background(selected ? Color.accentColor
                                    : Color(.secondarySystemBackground),
                            in: Capsule())
                .foregroundStyle(selected ? .white : .primary)
        }
        .buttonStyle(.plain)
    }

    private func randomButtonTitle(baseCount: Int) -> String {
        if let cat = effectiveCategory {
            return "随机刷「\(cat)」\(baseCount) 道"
        }
        return "随机刷全部（\(baseCount) 道）"
    }
}
