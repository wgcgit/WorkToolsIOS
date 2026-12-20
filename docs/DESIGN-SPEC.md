# 办公常用工具 · iOS 版 —— UI 设计规格（v2）

> Stitch 项目：`办公常用工具 iOS 版`（projectId `16201920599506923031`）
> Design System：`assets/700295776064751481`（displayName「办公常用工具 iOS」）
> 设计源：`design/html/*.html`（Stitch 导出的权威实现参考）、`design/screens/*.png`（截图）
> v2 变更：2026-12-18，按用户反馈重做产品逻辑（见文末「变更记录」）。
> v3 变更：2026-12-18，历史文案列表补「左滑单条删除」，与「一键清空」并存。
> v4 变更：2026-12-18，补选文件空状态 + 图库/文件双来源选择器，去掉路径行（画布共 11 屏）。

---

## 一、设计系统

### 1.1 主题

| 项 | 值 |
|---|---|
| colorMode | **LIGHT（只做浅色，深色模式本期不做）** |
| roundness | ROUND_TWELVE（12pt 圆角） |
| primary | `#2563EB` |
| secondary | `#6B7280` |
| neutral | `#9CA3AF` |
| 字体 | Inter + PingFang SC（中文） |
| 设备 | MOBILE（iPhone 竖屏 393×852pt） |

### 1.2 颜色

| 用途 | 色值 | 出处 |
|---|---|---|
| 页面背景 | `#F6F6F8` / `#F8FAFC` | `bg-background-light` |
| 卡片 / 列表底 | `#FFFFFF` | `bg-white` |
| 主文字 | `#1F2937` / `gray-900` | 标题、按钮文字 |
| 次文字 | `#6B7280` / `gray-500` | 描述、辅助信息 |
| 弱文字 | `#9CA3AF` / `gray-400` | 页脚、占位符 |
| 边框 | `#E5E7EB` / `gray-200` | 1px 卡片描边、列表分隔线 |
| 主色 | `#2563EB` | 图标、主按钮、链接文字 |
| 主色 10% 透明底 | `#EFF6FF` | 44×44 图标方块底色 |
| 成功 | `#10B981` | 完成对勾 |
| 浅灰底 | `#F3F4F6` / `gray-100` | 搜索框、分段控件未选中态 |

### 1.3 尺寸与排版

| 元素 | 规格 |
|---|---|
| 页面水平边距 | 16pt（`px-4`） |
| 大标题 | 32pt / line-height 38pt / bold / tracking-tight |
| 副标题 | 14pt / line-height 20pt / `#6B7280` |
| 卡片标题 | 17pt / line-height 22pt / semibold / `#1F2937` |
| 卡片描述 | 13pt / line-height 18pt / `#6B7280` |
| 图标方块 | 44×44pt（历史列表 40×40），圆角 10pt，主色 10% 底，主色描边图标 22pt / stroke-width 1.5 |
| 卡片内边距 | 16pt（`p-4`），卡片间距 12pt（`gap-3`） |
| 卡片圆角 | 12pt（`rounded-xl`） |
| 列表行高 | 44pt+（历史列表 66pt），水平内边距 16pt |
| 主按钮 | 高 50pt，圆角 12pt，`#2563EB` 底白字 |
| 次级按钮 | 高 50pt，圆角 12pt，白底 + 1px `#E5E7EB` 边 + `#1F2937` 字 |
| 行内按钮 | 高 44pt，圆角 10pt |
| 页脚 | 12pt / line-height 16pt / `#9CA3AF` / 居中 |
| 正文 | PingFang SC（中文），fallback 到 Inter → -apple-system |

### 1.4 交互

- 卡片按下：`active:opacity-70`，transition 150ms
- 无渐变、无重阴影
- Toggle：iOS 标准开关（51×31pt，滑块 27pt，`#2563EB` 开 / `#D1D5DB` 关）

---

## 二、页面清单（9 屏）

| # | 屏幕 | Stitch canvas label | 源文件 |
|---|---|---|---|
| 1 | 首页 | 01 首页 | `design/html/01-home.html` |
| 2 | PDF 加水印 · 空状态 | 02 PDF 加水印-空状态 | `design/html/11-pdf-pick-empty.html` |
| 3 | PDF 加水印 | 03 PDF 加水印 | `design/html/02-pdf-watermark.html` |
| 4 | PDF 转图片 PDF | 04 PDF 转图片 PDF | `design/html/03-pdf-to-image.html` |
| 5 | PDF 压缩 | 05 PDF 压缩 | `design/html/04-pdf-compress.html` |
| 6 | 视频转音频 · 空状态 | 06 视频转音频-空状态 | `design/html/10-media-pick-empty.html` |
| 7 | 视频转音频 | 07 视频转音频 | `design/html/05-video-to-audio.html` |
| 8 | 音视频文案提取（设置态） | 08 音视频文案提取 | `design/html/06-audio-to-text.html` |
| 9 | 音视频文案提取（结果态） | 09 文案提取结果 | `design/html/07-transcript-result.html` |
| 10 | 历史文案列表 | 10 历史文案 | `design/html/08-history-list.html` |
| 11 | 设置 | 11 设置 | `design/html/09-settings.html` |

### 导航规则

- 首页 → 5 个工具页（点卡片进入）
- 工具页右上「更多」→ **统一打开「设置」页**（第 11 屏）
- 工具页左上 chevron → 返回首页
- 文案提取页 / 结果页的「历史」按钮 → 历史文案列表（第 10 屏）
- 历史文案列表左上 chevron → 返回来处；条目 → 文稿详情（复用第 9 屏结构，只读态）

**选文件的流程（v4 新增）**

```
工具空状态（第 2 / 6 屏）
   └─ 点「选择文件」
        ├─ PDF 工具   → 直接开 UIDocumentPicker（只有「文件」来源）
        └─ 媒体工具   → 弹 action sheet：
                          ├─ 从图库选择 → PHPicker
                          └─ 从文件中选择 → UIDocumentPicker
   └─ 选中后 → 复制进沙盒 → 切换到已选态（第 3 / 7 / 8 屏）
```

---

## 三、各页面结构

### 3.1 首页（01-home）

```
Status Bar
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
│   把视频音轨提取成 m4a             │
│ ▢ 音视频文案提取                    │
│   本地识别语音，输出文稿 txt         │
├─────────────────────────────────┤
│  所有处理均在本机完成，不上传任何文件   │  ← 12pt muted 居中
└─────────────────────────────────┘
```

图标（22pt 描边 SVG，取自 Mac 版 `app/index.html` 原图标）：

| 工具 | SVG |
|---|---|
| PDF 加水印 | `M14 2H6a2 2 0 0 0-2 2v16a2 2 0 0 0 2 2h12a2 2 0 0 0 2-2V8z` + `polyline 14 2 14 8 20 8` + 两条 line |
| PDF 转图片 PDF | `rect x=3 y=4 w=18 h=16 rx=2` + `circle 8.5,9.5 r=1.5` + 山峰 path |
| PDF 压缩 | `M12 3v11` + 箭头 polyline + 托盘 path + `line 8,16 16,16` |
| 视频转音频 | `M9 17V5l11-2v12` + circle 6.5,17.5 r=2.5 + circle 17.5,15.5 r=2.5 |
| 音视频文案提取 | `rect x=9 y=3 w=6 h=11 rx=3` + `M5 11a7 7 0 0 0 14 0` + 底座 line |

### 3.2 选文件 · 空状态（02 / 06，v4 新增）

Mac 版是「拖放区」，iOS 上没有拖放，必须换成系统选择器。

**媒体工具空状态（第 6 屏）**
- 页面居中一个虚线框圆角矩形（2px dashed `#D1D5DB`，圆角 16，白底），约 300×200pt
- 框内居中：灰色上传箭头图标（约 40pt，`#9CA3AF`）+ 17pt 粗体 `选择文件` + 13pt gray
  `支持 mp4 / mov / mkv / avi / mp3 / wav / m4a / flac`（两行）
- 点虚线框 → 弹 **action sheet**：
  | 行 | 样式 |
  |---|---|
  | 从图库选择 | 17pt 蓝 `#2563EB` |
  | 从文件中选择 | 17pt 蓝 `#2563EB` |
  | （分隔线 1px `#E5E7EB`） | |
  | 取消 | 17pt 粗体蓝，居中 |

**PDF 工具空状态（第 2 屏）**
- 同样的虚线框，图标换成灰色文档图标，文字 `选择文件` + `支持 PDF 格式`
- 框下 12pt muted 提示：`可以从「文件」App 中选择 PDF 文档`
- **不弹 action sheet** —— PDF 只有「文件」一个来源

### 3.3 PDF 加水印（03-pdf-watermark）

NavigationStack：chevron + 标题「PDF 加水印」+ 右侧文字按钮「更多」。

**Section 1 — 预览卡片**（白卡，居中）
- A4 比例白色页面缩略图（约 180pt 宽），页面上斜向平铺水印文字「仅供内部参考」（灰字，-45°）
- 图下 13pt gray：`第 1 页预览`

**Section 2 — 水印内容**
| 行 | 控件 | 值 |
|---|---|---|
| 水印文字 | TextField | placeholder「输入水印文字」+ 右侧灰字「最多20字」 |
| 字体 | NavigationLink | 「黑体」+ chevron（黑体/宋体/微软雅黑/楷体/仿宋） |
| 字号 | NavigationLink | 「100号」+ chevron（10/20/50/100/150/200/300/500号） |
| 颜色 | 7 个圆形色块 | 黑 白 绿 红 黄 蓝 紫，选中带蓝环 |

**Section 3 — 排列**
| 行 | 控件 | 值 |
|---|---|---|
| 透明度 | Slider + 数值 | `60%`（0–100） |
| 旋转角度 | SegmentedControl | `-45°` / `0°` / `45°`（默认 -45°） |
| 排列方式 | SegmentedControl | `单排` / `多排`（默认 多排） |
| 横向间距 | 数值行 | `200 pt`（50–1000） |
| 纵向间距 | 数值行 | `200 pt`（50–1000） |

**Section 4 — 页面范围**（v2 新增）
| 行 | 值 |
|---|---|
| 起始页 | `1` |
| 结束页 | `12` |

**底部** — 全宽主按钮「确认添加水印」

### 3.4 PDF 转图片 PDF（04）

NavigationStack：chevron + 标题「PDF 转图片 PDF」。

1. 预览卡片：第一页渲染图（约 240pt 宽），下方 12pt muted `第 1 页 · 共 24 页`
2. 全宽主按钮「开始转换」（autorenew 环形箭头图标）
3. 提示行 12pt muted（info 图标）：`每一页都会转成图片，文件大小可能变大。`

> Mac 版**没有**页码范围/缩放/格式控件（硬编码全量转换、scale 1、PNG），保持一致。

### 3.5 PDF 压缩（05）

NavigationStack：chevron + 标题「PDF 压缩」。

**Section 1 — 原文件信息**（白卡）
| 标签 | 示例值 |
|---|---|
| 文件名 | 季度报告.pdf |
| 页数 | 24 |
| 原大小 | 8421.6 KB |

**Section 2 — 目标大小**
- 行「目标文件大小 (KB)」+ 右侧数值 1024 + 上下 stepper 箭头

**Section 3 — 提示**
- 12pt muted（info 图标）：`压缩会在本机完成，可能需要几秒到几十秒。`

**底部** — 全宽主按钮「开始压缩」

### 3.6 视频转音频（07）

NavigationStack：chevron + 标题「视频转音频」+ 右侧「更多」。

**Section 1 — 已选文件卡片**
- 首行：文件名 17pt semibold `产品发布会回放.mp4`，最右小灰字按钮「移除」
- 次行：13pt gray `42:18 · 186.4 MB`
- **没有路径行**（v4 改动：iOS 上路径对用户无意义）

**Section 2 — 音质**（两栏并排可点卡片）
| 卡片 | 标题 | 副文案 | 状态 |
|---|---|---|---|
| 左 | 标准 | 16 kHz · 单声道 · 64 kbps | **选中**（蓝 2pt 边 + `#EFF6FF` 底 + check_circle） |
| 右 | 高音质 | 44.1 kHz · 立体声 · 192 kbps | 未选（灰 1pt 边 + 白底） |

**Section 3 — 输出信息**
| 行 | 值 |
|---|---|
| 预计输出体积 | 约 20.2 MB |
| 输出位置 | 应用内文件 |
| 下方 12pt muted 说明 | 转换完成后可以导出到「文件」App 或分享给其他 App。 |

**底部两个全宽按钮（间距 12pt）**
- 主级「开始转换」（实心蓝，高 50pt）
- 次级「导出到文件」（白底灰边，高 50pt）

> **v2 改动**：Mac 版的「输出目录 / 选择目录」在 iOS 沙盒里没有意义，改为「输出位置：应用内文件」+ 导出按钮。

### 3.7 音视频文案提取 · 设置态（08）

NavigationStack：chevron + 标题「音视频文案提取」+ 右侧「更多」。

**Section 1 — 模型状态卡片**
- 绿色对勾圆 + 17pt 粗体 `本地识别模型已就绪`
- 13pt gray 两行：`全程离线识别，文件不出本机。`
- 12pt muted：`模型存放在 应用内 /models`

**Section 2 — 术语表**
- 头部行：disclosure chevron + `术语表（2）` + 右侧蓝色文字按钮「添加」
- 展开：输入框 placeholder「例如：张伟」+ 蓝色「添加」按钮
- 词条行（15pt）+ 右侧灰色「移除」：张伟、李娜

**Section 3 — 已选文件卡片**
- 首行：文件名 17pt semibold `客户访谈录音.m4a`，最右小灰字按钮「移除」
- 次行：13pt gray `28:04 · 预计耗时 2~3 分钟`
- **没有路径行**（v4 改动）

**Section 4 — 结果存储说明卡片**（v2 新增）
- 小灰色 info 图标 + 13pt gray 两行：
  `识别结果会保存在本 App 的历史记录里，不需要选择保存目录。`

**底部两个全宽按钮（间距 12pt）**
- 主级「开始提取」（实心蓝，高 50pt）
- 次级「历史」（白底灰边，高 50pt）

> **v2 改动**：去掉「输出目录 / 选择目录」，改为存储说明卡片 + 「历史」按钮。

### 3.8 音视频文案提取 · 结果态（09）

**Card 1 — 完成卡片**（白卡，居中）
- 56pt 绿色对勾圆（`#D1FAE5` 底 + `#10B981` 对勾）
- 17pt 粗体 `提取完成`
- 13pt gray 居中：`已生成文稿草稿，保存后可随时在历史里查看`
- 两个按钮并排：
  - 主级「保存」（实心蓝，圆角 10pt，高 44pt）
  - 次级「分享」（白底灰边，圆角 10pt，高 44pt）

**Card 2 — 文稿卡片**
- 顶部 12pt muted：`文稿预览：点一下高亮的词可以替换成术语表里的写法。`
- 正文 15pt / line-height 1.9 / `#1F2937`；**疑似错词高亮**用 `#EFF6FF` 底 + `#2563EB` 字 + 3px 圆角
  - 正文：`今天我们请到了章伟来分享他的经验。他在这次项目中负责了整个后端的架构设计，包括数据库设计、接口联调，还有后面的性能优化工作。整个团队大概花了三个月的时间把这套系统从零搭起来。上线以后日活从两千涨到了八千，这个结果还是超出预期的。`
  - 高亮词：`章伟`、`后端`、`日活`
- 卡片底部两个并排按钮：
  - 主级「保存修改」（实心蓝，高 44pt）
  - 次级「重新识别」（白底灰边，高 44pt）
- 再下面一个全宽按钮（clock 图标 + 「历史」）

> **v2 改动**：原来「保存到文件 / 在文件中查看」改成 **「保存」（存进本地表）+「分享」（导出/分享）**；
> 底部增加「历史」按钮。

### 3.9 历史文案列表（10，v2 新增）

NavigationStack：chevron + 标题「历史文案」+ 右侧「更多」。

1. **搜索框**：`#F3F4F6` 底、圆角 10pt、左侧 search 图标、placeholder「搜索文稿」
2. **文稿列表**：每行（高 66pt，16pt 水平内边距，行间 1px `#E5E7EB` 分隔线）
   - 左：40×40 图标方块，圆角 10pt，`#EFF6FF` 底，蓝色 document-with-text 图标
   - 中：16pt semibold 标题 + 13pt gray 副行
   - 右：13pt muted 时间 + chevron

   | 标题 | 副行 | 时间 |
   |---|---|---|
   | 客户访谈录音 | 28:04 · 12 条 | 今天 14:32 |
   | 产品发布会回放 | 42:18 · 18 条 | 昨天 20:05 |
   | 周会纪要 | 15:47 · 7 条 | 12月15日 |
   | 课程录像 | 1:02:33 · 24 条 | 12月12日 |

   **删除方式一：左滑单条删除**（v3）
   - 行**左滑**露出右侧红色行动按钮：`#EF4445` 实心红底、白字「删除」、宽约 74pt、高度等于行高、左侧圆角
   - Stitch 稿里把**第 2 行「产品发布会回放」画成左滑展开态**，用来展示这个交互
   - iOS 实现：SwiftUI `List` + `.swipeActions { Button(role: .destructive) }`

3. 列表下居中 13pt muted：`共 4 条记录`
4. 下方居中 12pt muted 提示：`左滑单条可删除`
5. **删除方式二：一键清空**——底部全宽白底灰边按钮（高 50pt），文字用**红色 `#EF4444`**：`清空历史记录`
   - 点击后弹二次确认（「清空后无法恢复，确定清空全部 4 条记录？」），确认后清空本地表

> 空态：列表为空时显示 `暂无历史记录`（Stitch HTML 里已实现）。

### 3.10 设置（11，v2 新增）

NavigationStack：chevron + 标题「设置」，**无右侧按钮**。

分组列表（白卡、圆角 12pt、行高 44pt、16pt 内边距）：

**组 1「通用」**
| 行 | 控件 | 值 |
|---|---|---|
| 数字规范化 | Toggle（**开**） | 下方 12pt muted 说明：`一千二百 → 1200，百分之三十 → 30%` |
| 默认音质 | NavigationLink | 值 `标准` + chevron |

**组 2「识别模型」**
| 行 | 值 |
|---|---|
| 模型状态 | 绿色 check_circle + `已就绪` |
| 模型占用空间 | `241.9 MB` |
| 重新下载模型 | 蓝色文字按钮 `下载` |

**组 3「术语表」**
| 行 | 值 |
|---|---|
| 术语条数 | `2 条` + chevron |
| 术语表管理 | `查看与编辑` + chevron |

**组 4「关于」**
| 行 | 值 |
|---|---|
| 版本 | `1.0.0` |
| 隐私说明 | `所有处理均在本机完成` + chevron |

> 这四项对应 Mac 版**只有 settings.json、没有 UI** 的设置项（`normalizeNumbers` / `quality` / `terms` / 模型）。
> iOS 上必须有落点，所以「更多」统一打开设置页。

---

## 四、产品逻辑（v2 重点）

### 4.1 「更多」的统一语义

全 App 所有右上角「更多」= 打开**设置页**。不再有「每页不同选项」的浮层。

### 4.2 文案提取的存储模型（v2 核心改动）

Mac 版是「**结果直接写 txt 文件到源文件同目录**」。iOS 版改成：

```
识别完成 → 结果暂存在内存（草稿）
        → 用户点【保存】 → 写入本地表（历史记录）
        → 可在【历史】列表里随时回看
        → 可通过【分享】导出成 txt / 存到「文件」App
```

**本地表结构**（SwiftData / SQLite，建议 SQLite 或 SwiftData）：

| 字段 | 类型 | 说明 |
|---|---|---|
| `id` | UUID | 主键 |
| `title` | String | 默认取源文件名，可改 |
| `sourceName` | String | 原始音视频文件名 |
| `sourceDuration` | Double | 秒 |
| `text` | String | 完整文稿（段落以 `\n\n` 分隔） |
| `issues` | JSON / Transformable | 高亮错词区间 `[{start,end,text,suggestion}]` |
| `segments` | Int | 识别段数 |
| `createdAt` | Date | 保存时间 |
| `updatedAt` | Date | 最后修改时间 |

**交互规则**

| 场景 | 行为 |
|---|---|
| 识别完成 | 显示结果页，卡片文案「已生成文稿草稿，保存后可随时在历史里查看」 |
| 点【保存】 | 写入本地表，按钮变为「已保存」 |
| 点【分享】 | 走 iOS `UIActivityViewController`，导出 txt / 存到「文件」/ 发给其他 App |
| 点【保存修改】 | 把改过的高亮词写回 `text`，更新本地表记录 |
| 点【历史】 | 进历史列表 |
| 历史列表点条目 | 进文稿详情（复用结果页结构，只读态；可再分享/删除） |
| 历史列表左滑单条 | 露出红色「删除」按钮，点一下删掉该条（无二次确认） |
| 清空历史记录 | 二次确认后清空本地表全部记录 |

**去掉的东西**：Mac 版的「输出目录 / 选择目录 / 恢复默认」在 iOS 全部移除。

### 4.3 视频转音频的存储模型

iOS 没有「源文件同目录可写」这回事（沙盒限制），所以：

```
转换完成 → m4a 落在 App 内 Documents/转换结果/
        → 【导出到文件】走 UIActivityViewController / UIDocumentPicker
```

保留 Mac 版的「重名不覆盖」规则（`a_1.m4a`、`a_2.m4a`…上限 10000）。

---

## 五、iOS 平台差异（必须改写的地方）

| Mac 版做法 | iOS 上的问题 | 解法 |
|---|---|---|
| 源文件同目录写产物 | 沙盒拿不到任意目录写权限 | 落 App 内 Documents，导出走系统分享面板 |
| NSOpenPanel 拿路径 | iOS 用 `UIDocumentPickerViewController` | 拿沙盒副本 URL，用 `.startAccessingSecurityScopedResource()` |
| 输出目录设置项 | 无意义 | 删掉（v2 已删） |
| 结果写 txt 文件 | 用户要的是「随时能翻的文稿」 | 改成本地表 + 历史列表（v2 已改） |
| sherpa-onnx + SenseVoice ONNX（~230MB，Node） | Node 绑定不能用在 iOS | **sherpa-onnx 官方 iOS XCFramework**（`sherpa-onnx-v2.0.4-ios-static.xcframework.zip`，含 iOS arm64 + 模拟器 slice）+ `SherpaOnnx.swift` 桥接。**实测该 xcframework 的真正最低系统版本是 iOS 13.0**（xcframework 的 `MinimumOSVersion` 与每个 Mach-O 的 `LC_BUILD_VERSION` 都是 13.0）——上游清单里那个 `platforms: [.iOS(.v15)]` 只是保守声明，不是二进制本身的限制，所以本仓库用本地镜像包把它降到 `.iOS(.v13)`，见 `Packages/SherpaOnnxIOS/NOTICE.md` |
| ffmpeg 抽音轨 | iOS 无 ffmpeg | AVFoundation `AVAssetReader` 抽 16kHz 单声道 PCM |
| mp3 编码（libmp3lame） | **iOS 系统没有 MP3 编码器**（`kAudioFormatProperty_EncodeFormatIDs` 在 iOS 上不含 `kAudioFormatMPEGLayer3`，只有 macOS 有） | `AVAssetReader` + `AVAssetWriter` → **AAC / `.m4a`**。想要真 mp3 只能自己塞 libmp3lame（LGPL），本期不做 |
| 菜单栏「文件 > 打开…」 | iOS 无菜单栏 | 首页卡片直接进选文件页 |
| `settings.json` | 无 UI 的设置项无处安放 | 新增设置页（第 9 屏） |

### 文件选择：两个选择器（v4 新增，重要）

iOS 上**没有拖放**，必须用系统选择器。iOS 有两个，能力完全不重叠：

| | 图库（Photos 胶卷） | 文件（Files / iCloud / 第三方） |
|---|---|---|
| `PHPickerViewController` | ✅ 只看得到这里 | ❌ |
| `UIDocumentPickerViewController` | ❌ 进不去 | ✅ 只看得到这里 |

**本 App 的媒体工具两边都要**：
- iPhone 刚拍的视频在**图库**里（HEVC / MOV / MP4）
- 但 Mac 版支持的 `mkv` / `avi` / `flac` / `m4a` / `wav` 录音**只可能在「文件」里**（Photos 胶卷不收这些格式）

所以：

| 工具 | 选择来源 |
|---|---|
| 视频转音频 | 图库 + 文件（双来源，action sheet） |
| 音视频文案提取 | 图库 + 文件（双来源，action sheet） |
| PDF 加水印 / 转图片 / 压缩 | **仅文件**（`UIDocumentPicker`，直接开，无 action sheet） |

**实现要点（坑）**

1. **`PHPicker` 给的是临时文件，回调返回后系统就删** ——
   必须在 `loadFileRepresentation` 的回调里**当场**拷进沙盒
   （`FileManager.copyItem` 在 APFS 上是 clone，几 GB 的 4K 视频也是瞬间完成，不用担心性能）。
   存着 URL 后面再用 = 竞态，iOS 15+ 上路径几秒内就失效。
2. **`PHPicker` 不能用 `loadInPlaceFileRepresentation`** —— Apple 工程师在开发者论坛明确回复
   "No, you can't use it"，iCloud 上的文件会报权限错（cocoa error 257）。
3. **PHPicker 不需要相册权限** —— 跑在系统进程里，只授权用户选中的那几项，
   `NSPhotoLibraryUsageDescription` 不用写。只有直接用 `PHPhotoLibrary` 才要权限。
4. **`preferredAssetRepresentationMode`** —— 用 `.current` 拿原始字节（不转码），
   避免 HEVC→H.264 的无谓转码；代价是有些格式拿不到。
5. **`UIDocumentPicker` 拿到的 URL 是 security-scoped** —— 要
   `startAccessingSecurityScopedResource()` / `stopAccessing…()`，读完立刻释放。
6. **不要硬编码 UTI** —— 用 `UTType.movie.identifier`，
   并先 `hasItemConformingToTypeIdentifier` 检查，别只判 `com.apple.quicktime-movie`。
7. **iCloud-only 文件会先下载** —— 大文件要有等待/进度提示。

### 模型路线结论

**选 sherpa-onnx + SenseVoice-Small int8（与 Mac 版同一套模型）**，理由：

- 官方发 iOS 预编译 XCFramework，不需要自己交叉编译 ONNX Runtime
- Swift API 有 `sherpaOnnxOfflineSenseVoiceModelConfig`， SenseVoice 额外返回语言 / 情绪标签
- 中文口播字准率优于同量级 Whisper 量化版，原生中文标点
- **Mac 版攒下的术语表匹配、数字规范化、段落合并逻辑可以原样移植**（模型不变 → 输出风格不变 → 规则不用重调）
- 模型来源沿用已验证的 hf-mirror 路径（见 [[local-asr-model-sources]]）

对比 whisper.cpp：Metal 加速更成熟，但中文不是主场，且换模型意味着 Mac 版的调优全部作废。

参考：
- [sherpa-onnx iOS 集成（DeepWiki）](https://deepwiki.com/kroko-onnx/5.3-swift-and-iosmacos-api)
- [sherpa-onnx releases（XCFramework）](https://github.com/k2-fsa/sherpa-onnx/releases)
- [iOS/macOS 离线转写实例](https://github.com/voiceping-ai/ios-mac-offline-transcribe)
- [离线语音转写基准（16 模型 × 4 平台）](https://voiceping.net/zh/blog/research-offline-speech-transcription-benchmark)
- [端侧 ASR 选型指南](https://todayforai.com/zh/guides/on-device-asr-selection-guide)

---

## 六、与 Mac 版的功能对照（移植检查表）

### 6.1 PDF 加水印

| Mac 版控件 | 默认 | iOS 版 | 状态 |
|---|---|---|---|
| 水印文字（≤20 字） | `''` | TextField + 「最多20字」 | ✅ |
| 字体（5 项） | `SimHei` | NavigationLink | ✅ |
| 字号（8 档 10–500） | `100` | NavigationLink | ✅ |
| 颜色（7 项） | `black` | 7 色块 | ✅ |
| 透明度（0–100） | `100` | Slider | ✅ |
| 旋转角度（-45/0/45） | `-45` | SegmentedControl | ✅ |
| 排列方式（单排/多排） | `multiple` | SegmentedControl | ✅ |
| 横向间距 (px) 50–1000 | `200` | 数值行 | ✅ |
| 纵向间距 (px) 50–1000 | `200` | 数值行 | ✅ |
| 起始页 / 结束页 | `1` / 总页数 | Section 4 | ✅ v2 补上 |

### 6.2 PDF 转图片 PDF
Mac 版无配置控件，iOS 版一致。

### 6.3 PDF 压缩

| Mac 版控件 | 默认 | iOS 版 | 状态 |
|---|---|---|---|
| 原文件信息 | — | 卡片 | ✅ |
| 目标文件大小 (KB) 10–102400 | `1024` | 数值 + stepper | ✅ |

### 6.4 视频转音频

| Mac 版项 | iOS 版 | 状态 |
|---|---|---|
| 输入格式（前端提示 8 种） | 文件选择器 | ✅ |
| Mac 版拖放区 | **空状态 + action sheet（PHPicker 图库 / UIDocumentPicker 文件）** | ⚠️ v4 平台差异 |
| 输出 mp3 | AVAssetReader + AVAssetWriter → AAC / `.m4a`（iOS 无 MP3 编码器） | ⚠️ 实现差异 |
| 两档音质 | 两栏卡片 | ✅ |
| 预估输出体积 | 「约 20.2 MB」 | ✅ |
| 输出目录选择 | 改为「输出位置：应用内文件」+ 导出 | ✅ v2 |
| 重名不覆盖 | 同规则 | ✅ |
| 进度阶段文案 | ProgressView + 阶段文案 | ✅ |
| 取消不留半成品 | 取消 | ✅ |

### 6.5 音视频文案提取

| Mac 版项 | iOS 版 | 状态 |
|---|---|---|
| 识别流水线 | sherpa-onnx iOS + SenseVoice | ⚠️ XCFramework 集成 |
| 模型状态面板三态 | 同样三态 | ✅ |
| 术语表 | 同样结构 + 设置页入口 | ✅ |
| Mac 版拖放区 | **空状态 + action sheet（PHPicker 图库 / UIDocumentPicker 文件）** | ⚠️ v4 平台差异 |
| 高亮替换 | 同样 | ✅ |
| 数字规范化（默认开） | 设置页 Toggle | ✅ v2 有 UI |
| 写 txt 到同目录 | **本地表 + 历史列表 + 分享导出** | ✅ v2 改 |
| 无语音提示 | `没有检测到说话内容，没有生成文件` | ✅ |
| VAD 参数（4 项） | 仍无 UI（内部默认） | ⚠️ 与 Mac 一致 |
| 术语表 aliases | 仍无 UI | ⚠️ 与 Mac 一致 |

### 6.6 全局

| Mac 版项 | iOS 版 | 状态 |
|---|---|---|
| 设置项 `outputDir` | 删除 | ✅ v2 |
| 设置项 `quality` | 设置页「默认音质」 | ✅ v2 |
| 设置项 `normalizeNumbers` | 设置页「数字规范化」Toggle | ✅ v2 |
| 设置项 `terms` | 提取页 + 设置页 | ✅ v2 |
| 设置项 `vad.*` | 无 UI | ⚠️ 与 Mac 一致 |
| 菜单栏 | 无（首页卡片代替） | ✅ |
| 显示源文件路径 | **去掉路径行** | ✅ v4 |
| 深色模式 | 本期不做 | ✅ 用户确认 |

---

## 七、变更记录

| # | 变更 | 原因 |
|---|---|---|
| 1 | 「更多」从「本页选项浮层」改为**统一打开设置页** | 用户确认；且 Mac 版无 UI 的设置项在 iOS 需要落点 |
| 2 | PDF 加水印补 **起始页 / 结束页** | 用户要求补上 |
| 3 | 深色模式**本期不做** | 用户确认先做浅色 |
| 4 | 模型路线定为 **sherpa-onnx + SenseVoice（iOS XCFramework）** | 与 Mac 版同模型，逻辑可移植，中文准确率更好 |
| 5 | 文案提取页**去掉「输出目录选择」**，改为存储说明卡片 | 用户要求；iOS 沙盒下输出目录无意义 |
| 6 | 结果页把「保存到文件 / 在文件中查看」改为 **「保存」（存本地表）+「分享」（导出）** | 用户要求：点击保存后添加到本地表 |
| 7 | 文案提取页 + 结果页都加 **「历史」按钮** → 历史文案列表 | 用户要求 |
| 8 | 新增 **历史文案列表**屏（搜索 + 列表 + 清空） | 用户要求 |
| 9 | 新增 **设置**屏（数字规范化 / 默认音质 / 模型 / 术语表 / 关于） | 承接「更多」 |
| 10 | 视频转音频的「输出目录选择」改为「输出位置：应用内文件」+「导出到文件」 | 与 5 一致，iOS 平台必然 |
| 11 | 历史文案列表补 **左滑单条删除**（红色「删除」按钮），与已有的「一键清空」并存 | 用户要求两种都支持；单条删除不二次确认，清空要二次确认 |
| 12 | 新增 **选文件空状态**屏（媒体工具带「图库/文件」action sheet；PDF 工具只接文件） | iOS 没有拖放；Mac 版的拖放区在 iOS 上必须换成系统选择器 |
| 13 | 已选文件卡片**去掉路径行** | iOS 上路径对用户无意义（沙盒路径泄露了也没用） |
| 14 | 媒体工具接入**双来源**（`PHPicker` 图库 + `UIDocumentPicker` 文件） | 视频多在胶卷，但 mkv/avi/flac/m4a 只可能在「文件」里，两边都得接 |
