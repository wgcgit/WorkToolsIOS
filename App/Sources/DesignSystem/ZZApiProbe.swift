import SwiftUI

// ⚠️ 临时探针文件：用来一次性问清楚「哪些 SwiftUI 弹窗 API 在 iOS 14 上可用」。
// 问完就删，别留在正式代码里。

/// P1：confirmationDialog，少一个 titleVisibility —— 猜它是 iOS 14 就有的。
struct P1Probe: View {
    @State private var f = false
    var body: some View {
        Text("x").confirmationDialog("t", isPresented: $f) { Text("a") }
    }
}

/// P2：actionSheet + 尾随闭包。
struct P2Probe: View {
    @State private var f = false
    var body: some View {
        Text("x").actionSheet(isPresented: $f) { Text("a") }
    }
}

/// P3：actionSheet + 显式 content: 标签。
struct P3Probe: View {
    @State private var f = false
    var body: some View {
        Text("x").actionSheet(isPresented: $f, content: { Text("a") })
    }
}

/// P4：iOS 13/14 的老式 Alert 结构体（最多两个按钮）。
struct P4Probe: View {
    @State private var f = false
    var body: some View {
        Text("x").alert(isPresented: $f) {
            Alert(
                title: Text("t"),
                message: nil,
                primaryButton: .default(Text("好")) {},
                secondaryButton: .cancel()
            )
        }
    }
}

/// P5：overlay + 尾随闭包。
struct P5Probe: View {
    var body: some View {
        Text("x").overlay { Text("y") }
    }
}

/// P6：sheet。
struct P6Probe: View {
    @State private var f = false
    var body: some View {
        Text("x").sheet(isPresented: $f) { Text("y") }
    }
}

/// P7：confirmationDialog + titleVisibility（已知是 iOS 15+，这里当对照组）。
struct P7Probe: View {
    @State private var f = false
    var body: some View {
        Text("x").confirmationDialog("t", isPresented: $f, titleVisibility: .visible) { Text("a") }
    }
}

/// P8：Alert 结构体 + 三段式 message。
struct P8Probe: View {
    @State private var f = false
    var body: some View {
        Text("x").alert(isPresented: $f) {
            Alert(title: Text("t"), message: Text("m"), primaryButton: .default(Text("好")) {})
        }
    }
}
