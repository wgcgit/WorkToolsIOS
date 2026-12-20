import SwiftUI

// ⚠️ 临时探针文件（第二轮）：问清楚 iOS 14 上还能用什么。
// 问完就删。

/// Q1：overlay 传 View 值（不是闭包）。
struct Q1Probe: View {
    var body: some View {
        Text("x").overlay(Text("y"))
    }
}

/// Q2：overlay 传 View 值 + alignment。
struct Q2Probe: View {
    var body: some View {
        Text("x").overlay(Text("y"), alignment: .center)
    }
}

/// Q3：SwiftUI 的 ActionSheet 结构体（能不能带 action 闭包）。
struct Q3Probe: View {
    @State private var f = false
    var body: some View {
        Text("x").actionSheet(isPresented: $f) {
            ActionSheet(
                title: Text("t"),
                buttons: [
                    .default(Text("a")) {},
                    .cancel(Text("c")),
                ]
            )
        }
    }
}

/// Q4：ActionSheet.Button 到底长什么样。
struct Q4Probe: View {
    var body: some View {
        let _ = ActionSheet.Button.cancel(Text("c"))
        let _ = ActionSheet(title: Text("t"), message: nil, buttons: [])
        Text("x")
    }
}

/// Q5：iOS 14 的 Menu（退路：字体选择改成菜单）。
struct Q5Probe: View {
    var body: some View {
        Menu {
            Button("a") {}
            Button("b") {}
        } label: {
            Text("x")
        }
    }
}

/// Q6：iOS 15+ 的 confirmationDialog 里放 ForEach。
struct Q6Probe: View {
    @State private var f = false
    var body: some View {
        if #available(iOS 15.0, *) {
            Text("x").confirmationDialog("t", isPresented: $f, titleVisibility: .visible) {
                ForEach([1, 2], id: \.self) { i in
                    Button("\(i)") {}
                }
            }
        } else {
            Text("y")
        }
    }
}

/// Q7：ForEach 里 switch 分出不同 role 的按钮。
struct Q7Probe: View {
    @State private var f = false
    var body: some View {
        if #available(iOS 15.0, *) {
            Text("x").confirmationDialog("t", isPresented: $f, titleVisibility: .visible) {
                ForEach([1, 2], id: \.self) { i in
                    switch i {
                    case 1:
                        Button("a", role: .destructive) {}
                    default:
                        Button("b", role: .cancel) {}
                    }
                }
            }
        } else {
            Text("y")
        }
    }
}

/// Q8：iOS 14 的 Alert 结构体能不能带三个按钮（不能，但确认下报错文案）。
struct Q8Probe: View {
    @State private var f = false
    var body: some View {
        Text("x").alert(isPresented: $f) {
            Alert(
                title: Text("t"),
                message: nil,
                primaryButton: .default(Text("好")) {},
                secondaryButton: .cancel(Text("取消"))
            )
        }
    }
}

/// Q9：iOS 14 上 `Group` 里放 Button + 条件判断行不行（自绘弹窗用得上）。
struct Q9Probe: View {
    var body: some View {
        VStack {
            ForEach([1, 2], id: \.self) { i in
                Button("\(i)") {}
            }
        }
    }
}
