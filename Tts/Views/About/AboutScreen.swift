import SwiftUI

/// 关于 / 数据署名（CC-CEDICT 等许可要求署名）。
struct AboutScreen: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text("外婆查字")
                        .font(.system(size: 26, weight: .bold))
                    Text("用手写查汉字的读音，给不识拼音的人用。")
                        .font(.system(size: 16))
                        .foregroundStyle(.secondary)

                    Divider().padding(.vertical, 4)

                    Text("让发音更自然")
                        .font(.system(size: 18, weight: .semibold))
                    Text("到 设置 → 辅助功能 → 朗读内容 → 声音 → 中文，下载一个「增强版」或「高级」语音，本应用会自动使用，听起来自然很多。")
                        .font(.system(size: 15))
                        .foregroundStyle(.secondary)

                    Divider().padding(.vertical, 4)

                    Text("数据来源")
                        .font(.system(size: 18, weight: .semibold))
                    creditRow("拼音 / 读音", "pypinyin（MIT）")
                    creditRow("词典 / 组词", "CC-CEDICT，MDBG（CC BY-SA 4.0）")
                    creditRow("字频", "Jun Da, Modern Chinese Character Frequency List")
                    creditRow("手写识别", "Apple Vision（系统自带，离线）")

                    Spacer(minLength: 12)
                }
                .padding(20)
            }
            .background(Theme.bg.ignoresSafeArea())
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("完成") { dismiss() }
                        .font(.system(size: 18, weight: .semibold))
                }
            }
        }
    }

    private func creditRow(_ title: String, _ detail: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.system(size: 16, weight: .medium))
            Text(detail).font(.system(size: 14)).foregroundStyle(.secondary)
        }
    }
}
