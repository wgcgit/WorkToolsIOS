import SwiftUI

// ⚠️ 临时探针：确认 `ActionSheet.Button.destructive` 带 action 的写法在 iOS 14 上成立。
// 问完就删。
struct ZZApiProbe: View {
    @State private var f = false
    var body: some View {
        Text("x").actionSheet(isPresented: $f) {
            ActionSheet(
                title: Text("t"),
                message: nil,
                buttons: [
                    .destructive(Text("a")) {},
                    .default(Text("b")) {},
                    .cancel(Text("c")),
                ]
            )
        }
    }
}
