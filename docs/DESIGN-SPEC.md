# 办公常用工具 · iOS 版 —— UI 设计规格

> Stitch 项目：`办公常用工具 iOS 版`（projectId `16201920599506923031`）
> Design System：`assets/700295776064751481`（displayName「办公常用工具 iOS」）
> 设计源：`design/html/*.html`（Stitch 导出的权威实现参考）、`design/screens/*.png`（截图）
> 本文档由 Stitch 产出 + Mac 版功能规格比对整理而成，是 SwiftUI 实现的唯一依据。

---

## 一、设计系统

### 1.1 主题

| 项 | 值 |
|---|---|
| colorMode | LIGHT（浅色） |
| roundness | ROUND_TWELVE（12pt 圆角） |
| primary | `#2563EB` |
| secondary | `#6B7280` |
| neutral | `#9CA3AF` |
| 字体 | Inter + PingFang SC（中文） |
| 设备 | MOBILE（iPhone 竖屏 393×852pt） |

### 1.2 颜色

| 用途 | 色值 | 出处 |
|---|---|---|
| 页面背景 | `#F6F6F8` | `bg-background-light` |
| 卡片 / 列表底 | `#FFFFFF` | `bg-white` |
| 主文字 | `#1F2937` / `gray-900` | 标题、按钮文字 |
| 次文字 | `#6B7280` / `gray-500` | 描述、辅助信息 |
| 弱文字 | `#9CA3AF` / `gray-400` | 页脚、占位符 |
| 边框 | `#E5E7EB` / `gray-200` | 1px 卡片描边 |
| 主色 | `#2563EB` | 图标、主按钮、链接文字 |
| 主色 10% 透明底 | `#EFF6FF` | 44×44 图标方块底色 |
| 成功 | `#10B981` | 完成对勾 |
| 深色模式 | **不做**，仅浅色 | Stitch 主题 colorMode=LIGHT |

### 1.3 尺寸与排版

| 元素 | 规格 |
|---|---|
| 页面水平边距 | 16pt（`px-4`） |
| 大标题 | 32pt / line-height 38pt / bold / tracking-tight |
| 副标题 | 14pt / line-height 20pt / `#6B7280` |
| 卡片标题 | 17pt / line-height 22pt / semibold / `#1F2937` |
| 卡片描述 | 13pt / line-height 18pt / `#6B7280` |
| 图标方块 | 44×44pt，圆角 10pt，主色 10% 底，主色描边图标 22pt / stroke-width 1.5 |
| 卡片内边距 | 16pt（`p-4`），卡片间距 12pt（`gap-3`） |
| 卡片圆角 | 12pt（`rounded-xl`） |
| 列表行高 | 44pt+，水平内边距 16pt |
| 主按钮 | 高 50pt，圆角 12pt，`#2563EB` 底白字 |
| 页脚 | 12pt / line-height 16pt / `#9CA3AF` / 居中 |
| 正文 | PingFang SC（中文），fallback 到 Inter → -apple-system |

### 1.4 交互

- 卡片按下：`active:opacity-70`，transition 150ms
- 无深色模式
- 无渐变
- 主按钮 hover/active 行为在 SwiftUI 侧用 `scale`/`opacity` 近似

---

## 二、页面清单

| # | 屏幕 | Stitch label | 源文件 |
|---|---|---|---|
| 1 | 首页 | 办公常用工具 - 首页 | `design/html/01-home.html` |
| 2 | PDF 加水印 | PDF 加水印 - 办公常用工具 | `design/html/02-pdf-watermark.html` |
| 3 | PDF 转图片 PDF | PDF 转图片 PDF - 办公常用工具 | `design/html/07-pdf-to-image.html` |
| 4 | PDF 压缩 | PDF 压缩 - 办公常用工具 | `design/html/06-pdf-compress.html` |
| 5 | 视频转音频 | 视频转音频 - 办公常用工具 | `design/html/03-video-to-audio.html` |
| 6 | 音视频文案提取（设置态） | 音视频文案提取 - 办公常用工具 | `design/html/04-audio-to-text.html` |
| 7 | 音视频文案提取（结果态） | 音视频文案提取 - 完成结果 | `design/html/05-transcript-result.html` |

---

## 三、各页面结构

### 3.1 首页（01-home）

```
Status Bar (9:41 / signal / wifi / battery)
┌─────────────────────────────────┐
│ 办公常用工具                      │  ← 32pt bold
│ 本地运行，无需上传，保护隐私        │  ← 14pt gray
├─────────────────────────────────┤
│ ▢ PDF 加水印                      │
│   为 PDF 文档添加文字水印           │  ← 5 张卡片，纵向列表 gap 12
│ ▢ PDF 转图片 PDF                   │
│   将 PDF 转换为图片 PDF            │
│ ▢ PDF 压缩                        │
│   减小 PDF 文件体积                 │
│ ▢ 视频转音频                      │
│   把视频音轨提取成 mp3             │
│ ▢ 音视频文案提取                    │
│   本地识别语音，输出文稿 txt         │
├─────────────────────────────────┤
│  所有处理均在本机完成，不上传任何文件   │  ← 12pt muted 居中
└─────────────────────────────────┘
```

图标（22pt 描边 SVG，来自 Mac 版 `app/index.html` 原图标）：

| 工具 | SVG path |
|---|---|
| PDF 加水印 | 文档 + 折角 + 两条横线 `M14 2H6a2 2 0 0 0-2 2v16a2 2 0 0 0 2 2h12a2 2 0 0 0 2-2V8z` + `polyline 14 2 14 8 20 8` + 两条 line |
| PDF 转图片 PDF | `rect x=3 y=4 w=18 h=16 rx=2` + `circle 8.5,9.5 r=1.5` + 山峰 path |
| PDF 压缩 | `M12 3v11` + 箭头 polyline + 托盘 path + `line 8,16 16,16` |
| 视频转音频 | `M9 17V5l11-2v12` + 两个 circle 6.5,17.5 r=2.5 / 17.5,15.5 r=2.5 |
| 音视频文案提取 | `rect x=9 y=3 w=6 h=11 rx=3` + `M5 11a7 7 0 0 0 14 0` + 底座 line |

### 3.2 PDF 加水印（02-pdf-watermark）

NavigationStack：返回 chevron + 标题「PDF 加水印」+ 右侧文字按钮「更多」。

**Section 1 — 预览卡片**（白卡，居中）
- A4 比例白色页面缩略图，页面上斜向平铺水印文字「内部机密文件」（灰字，-45°）
- 图下 13pt gray：`第 1 页预览`

**Section 2 — 水印内容**
| 行 | 控件 | 值 |
|---|---|---|
| 水印文字 | TextField | placeholder「输入水印文字」，右侧灰色辅助字「最多20字」 |
| 字体 | NavigationLink | 「黑体」+ chevron（可选：黑体/宋体/微软雅黑/楷体/仿宋） |
| 字号 | NavigationLink | 「100号」+ chevron（可选：10/20/50/100/150/200/300/500号） |
| 颜色 | 7 个圆形色块 | 黑 白 绿 红 黄 蓝 紫，选中项带蓝环 |

**Section 3 — 排列**
| 行 | 控件 | 值 |
|---|---|---|
| 透明度 | Slider + 数值 | `60%`（0–100） |
| 旋转角度 | SegmentedControl | `-45°` / `0°` / `45°`（默认 -45°） |
| 排列方式 | SegmentedControl | `单排` / `多排`（默认 多排） |
| 横向间距 | 数值行 | `200 pt`（50–1000） |
| 纵向间距 | 数值行 | `200 pt`（50–1000） |

**Section 4 — 页面范围**（Mac 版有，iOS 版待定：起始页 / 结束页）

**底部** — 全宽主按钮「确认添加水印」

### 3.3 PDF 转图片 PDF（07-pdf-to-image）

NavigationStack：返回 chevron + 标题「PDF 转图片 PDF」。

1. 预览卡片：第一页渲染图（约 240pt 宽），下方 12pt muted `第 1 页 · 共 24 页`
2. 全宽主按钮「开始转换」（带 autorenew 环形箭头图标）
3. 提示行 12pt muted（info 图标）：`每一页都会转成图片，文件大小可能变大。`

> Mac 版**没有**页码范围/缩放/格式控件（硬编码全量转换、scale 1、PNG），
> 所以 Stitch 里那个隐藏的「选择输出分辨率 (300 DPI)」菜单已被我删掉 —— 保持与 Mac 版一致。

### 3.4 PDF 压缩（06-pdf-compress）

NavigationStack：返回 chevron + 标题「PDF 压缩」。

**Section 1 — 原文件信息**（白卡）
| 标签 | 示例值 |
|---|---|
| 文件名 | 季度报告.pdf |
| 页数 | 24 |
| 原大小 | 8421.6 KB |

**Section 2 — 目标大小**
- 行「目标文件大小 (KB)」+ 右侧数值输入 1024 + 上下 stepper 箭头

**Section 3 — 提示**
- 12pt muted（info 图标）：`压缩会在本机完成，可能需要几秒到几十秒。`

**底部** — 全宽主按钮「开始压缩」

### 3.5 视频转音频（03-video-to-audio）

NavigationStack：返回 chevron + 标题「视频转音频」。

**Section 1 — 已选文件卡片**
- 文件名 17pt semibold：`产品发布会回放.mp4`
- 元信息 13pt gray：`42:18 · 186.4 MB`
- 路径 12pt muted（两行）：`/Users/wgc/Movies/2026/产品发布会回放.mp4`

**Section 2 — 音质**（两栏并排可点卡片）
| 卡片 | 标题 | 副文案 | 状态 |
|---|---|---|---|
| 左 | 标准 | 16 kHz · 单声道 · 64 kbps | **选中**（蓝 2pt 边 + `#EFF6FF` 底 + check_circle） |
| 右 | 高音质 | 44.1 kHz · 立体声 · 192 kbps | 未选（灰 1pt 边 + 白底） |

**Section 3 — 输出信息**
| 行 | 值 |
|---|---|
| 预计输出体积 | 约 20.2 MB |
| 输出目录 | 与源文件同目录（默认） + 蓝色文字按钮「选择目录」 |

**Section 4 — 按钮行**
- 左：次级「移除」（白底灰边）
- 右：主级「开始转换」（实心蓝）

### 3.6 音视频文案提取 · 设置态（04-audio-to-text）

NavigationStack：返回 chevron + 标题「音视频文案提取」。

**Section 1 — 模型状态卡片**
- 绿色对勾圆 + 17pt 粗体 `本地识别模型已就绪`
- 13pt gray 两行：`全程离线识别，文件不出本机。`
- 12pt muted：`模型存放在 ~/Library/Application Support/办公常用工具/models`
- （未就绪 / 下载中 / 缺失列表 三态见 Mac 版规格，iOS 沿用同文案）

**Section 2 — 术语表**
- 头部行：disclosure chevron + `术语表（2）` + 右侧蓝色文字按钮「添加」
- 展开：输入框 placeholder「例如：张伟」+ 蓝色「添加」按钮
- 词条行（15pt）+ 右侧灰色「移除」：
  - 张伟
  - 李娜

**Section 3 — 已选文件卡片**
- 文件名 17pt semibold：`客户访谈录音.m4a`
- 元信息 13pt gray：`28:04 · 预计耗时 2~3 分钟`
- 路径 12pt muted（两行）：`/Users/wgc/Documents/访谈/客户访谈录音.m4a`

**Section 4 — 输出信息**
- 行「输出目录」+ 灰色值「与源文件同目录（默认）」+ 蓝色文字按钮「选择目录」

**Section 5 — 按钮行**
- 左：次级「移除」
- 右：主级「开始提取」

### 3.7 音视频文案提取 · 结果态（05-transcript-result）

**Section 1 — 完成卡片**（白卡，居中）
- 64pt 绿色对勾圆（`#D1FAE5` 底 + `#10B981` 对勾）
- 17pt 粗体 `提取完成`
- 13pt gray：`输出文件：/Users/wgc/Documents/访谈/客户访谈录音.txt`
- 两个小按钮行：`保存到文件`（download 图标）、`在文件中查看`（folder_open 图标）

**Section 2 — 文稿卡片**
- 顶部 12pt muted：`文稿预览：点一下高亮的词可以替换成术语表里的写法。`
- 正文 15pt / line-height 1.9 / `#1F2937`；**疑似错词高亮**用 `#EFF6FF` 底 + `#2563EB` 字 + 3px 圆角
  - 示例正文：`今天我们请到了章伟来分享他的经验。他在这次项目中负责了整个后端的架构设计，包括数据库设计、接口联调，还有后面的性能优化工作。整个团队大概花了三个月的时间把这套系统从零搭起来。上线以后日活从两千涨到了八千，这个结果还是超出预期的。`
  - 高亮词：`章伟`、`后端`、`日活`
- 卡片底部按钮行：`保存修改到文件`（save 图标，主蓝）、`重新识别`（refresh 图标，灰边）

---

## 四、与 Mac 版的功能对照（移植检查表）

> Mac 版来源：[WorkToolsMac](../WorkToolsMac/)，本文档编写时已逐条比对。

### 4.1 PDF 加水印

| Mac 版控件 | 默认 | iOS 版对应 | 状态 |
|---|---|---|---|
| 水印文字（≤20 字） | `''` | TextField + 「最多20字」 | ✅ |
| 字体（下拉 5 项） | `SimHei` | NavigationLink「黑体」 | ✅ |
| 字号（下拉 8 档 10–500） | `100` | NavigationLink「100号」 | ✅ |
| 颜色（下拉 7 项） | `black` | 7 色块 | ✅ |
| 透明度（滑块 0–100） | `100` | Slider | ✅ |
| 旋转角度（-45/0/45） | `-45` | SegmentedControl | ✅ |
| 排列方式（单排/多排） | `multiple` | SegmentedControl | ✅ |
| 横向间距 (px) 50–1000 | `200` | 数值行 | ✅ |
| 纵向间距 (px) 50–1000 | `200` | 数值行 | ✅ |
| 起始页 / 结束页 | `1` / 总页数 | 需补 Section 4 | ⚠️ 待加 |

### 4.2 PDF 转图片 PDF
Mac 版无任何配置控件（全量转换 / scale 1 / PNG），iOS 版一致。

### 4.3 PDF 压缩
| Mac 版控件 | 默认 | iOS 版对应 | 状态 |
|---|---|---|---|
| 原文件信息（文件名/页数/原大小 KB） | — | Section 1 卡片 | ✅ |
| 目标文件大小 (KB)，min 10 / max 102400 | `1024` | 数值 + stepper | ✅ |

### 4.4 视频转音频
| Mac 版项 | 值 | iOS 版对应 | 状态 |
|---|---|---|---|
| 输入格式 | mp4/mov/mkv/avi/mp3/wav/m4a/flac（前端提示 8 种） | 文件选择器 | ✅ |
| 输出 | `.mp3`，libmp3lame | AVFoundation | ⚠️ 实现差异 |
| 音质预设 | 标准 16kHz 单声道 64kbps / 高音质 44.1kHz 立体声 192kbps | 两栏卡片 | ✅ |
| 预估输出体积 | `bitrate×1000×duration/8` | 「约 20.2 MB」 | ✅ |
| 输出目录默认 | 源文件同目录 | 「与源文件同目录（默认）」+ 选择目录 | ⚠️ iOS 沙盒需改写 |
| 重名不覆盖 | `a_1.mp3`、`a_2.mp3`…上限 10000 | 同样规则 | ⚠️ iOS 需改写 |
| 进度阶段 | 排队中→校验中→处理中→转码中→已完成 | ProgressView + 阶段文案 | ✅ |
| 取消 | 取消按钮，不留半成品 | 取消 | ✅ |

### 4.5 音视频文案提取
| Mac 版项 | 值 | iOS 版对应 | 状态 |
|---|---|---|---|
| 流水线 | 抽 16k 单声道 wav → Silero VAD → SenseVoice 逐段 → 合并 → 数字规范化 → 写 txt | whisper.cpp / 自带模型 | ⚠️ **最大差异** |
| 模型状态面板 | 就绪 / 下载中 / 缺哪些 | 同样三态 | ⚠️ 模型来源不同 |
| 术语表 | `{correct, aliases:[]}`，拼音近似匹配阈值 0.72 | 同样结构 | ✅ |
| 高亮替换 | 点击 `<mark>` 覆盖 → 位置失效 → 需「保存修改到文件」 | 同样 | ✅ |
| 数字规范化 | 默认开，`一千二百`→`1200`、`百分之三十`→`30%`、`二十三点五`→`23.5` | 设置项 + 同样规则 | ✅ |
| 输出 txt | 源文件同目录，UTF-8，段间空一行 | 同目录 / Files | ⚠️ iOS 需改写 |
| 无语音 | `没有检测到说话内容，没有生成文件` | 同样文案 | ✅ |

### 4.6 iOS 平台差异（必须改写的地方）

| Mac 版做法 | iOS 上的问题 | 计划的解法 |
|---|---|---|
| 源文件同目录写产物 | iOS 沙盒里拿不到任意目录写权限 | 产物写到 App 沙盒 Documents（或用户用「存储到文件」分享出去） |
| NSOpenPanel 拿路径 | iOS 用 `UIDocumentPickerViewController` | 拿到的是沙盒副本 URL，用 `.startAccessingSecurityScopedResource()` |
| sherpa-onnx + SenseVoice ONNX（~230MB） | iOS 上 sherpa-onnx 有 iOS 构建但要 Xcode 交叉编译；whisper.cpp 更成熟 | whisper.cpp（Metal/CoreML）+ ggml 模型，按需下载 |
| ffmpeg 抽音轨 | iOS 无 ffmpeg | AVFoundation / AudioToolbox（`AVAssetReader`）原生抽 PCM |
| mp3 编码（libmp3lame） | iOS 有系统 mp3 编码器 | `AudioConverter` → kAudioFormatMPEGLayer3 |
| 菜单栏「文件 > 打开…」 | iOS 无菜单栏 | 首页每张卡直接进选文件页 |

---

## 五、待用户在 Stitch 确认的点

1. 首页是否需要「更多 / 设置」入口（Mac 版**没有**页头页脚设置入口，iOS 版我在各页加了右上「更多」）
2. PDF 加水印页的「起始页 / 结束页」是否要加
3. 是否要深色模式
4. 音视频文案提取的模型路线（whisper.cpp vs sherpa-onnx iOS）
5. 产物落地方式（App 内 Documents vs 直接存「文件」App）
