# 办公常用工具 · iOS 版

WorkToolsMac（macOS/Windows Electron 版）的 iOS 原生移植版，SwiftUI 实现。

## 现状

- **UI 设计**：Stitch 项目「办公常用工具 iOS 版」（projectId `16201920599506923031`），7 个屏幕
- **设计规格**：[`docs/DESIGN-SPEC.md`](docs/DESIGN-SPEC.md)
- **代码**：待用户在 Stitch 确认设计后，按 superpowers 流程开发

## 目录

```
docs/DESIGN-SPEC.md     设计规格（颜色/尺寸/每个页面的控件清单）+ Mac 版功能对照表
design/html/*.html      Stitch 导出的权威实现参考（每个屏幕一个）
design/screens/*.png    Stitch 导出的截图
design/prompts/*.txt    生成每个屏幕用的 Stitch prompt
tools/                  Stitch MCP 客户端脚本（本机 MCP 连接超时时的直连兜底）
```

## tools/ 说明

`mcp__stitch__*` 在部分会话里连不上（30s 超时）。`tools/stitch-mcp.cjs` 用同一套
DNS 补丁 + API key 直连 Stitch 的 MCP 端点，功能等价：

```bash
node tools/stitch-mcp.cjs tools/list
node tools/stitch-mcp.cjs call '{"name":"list_screens","arguments":{"projectId":"16201920599506923031"}}'
```
