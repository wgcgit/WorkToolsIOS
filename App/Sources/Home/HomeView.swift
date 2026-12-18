import SwiftUI

struct HomeView: View {
    private struct Tool: Identifiable {
        let id = UUID()
        let title: String
        let subtitle: String
        let icon: String
        /// 点卡片进去的页面。
        let destination: AnyView
        /// 无障碍标识符。UI 测试靠它定位卡片 —— 靠中文标题定位太脆
        ///（标题文案一改，测试就瞎）。
        let identifier: String
    }

    private let tools: [Tool] = [
        Tool(title: "PDF 加水印", subtitle: "为 PDF 文档添加文字水印", icon: "doc.text.fill", identifier: "tool.pdfWatermark", destination: AnyView(PDFWatermarkView())),
        Tool(title: "PDF 转图片 PDF", subtitle: "将 PDF 转换为图片 PDF", icon: "photo.on.rectangle", identifier: "tool.pdfToImage", destination: AnyView(PDFToImageView())),
        Tool(title: "PDF 压缩", subtitle: "减小 PDF 文件体积", icon: "arrow.down.right.and.arrow.up.left", identifier: "tool.pdfCompress", destination: AnyView(PDFCompressView())),
        Tool(title: "视频转音频", subtitle: "把视频音轨提取成 m4a", icon: "waveform", identifier: "tool.videoToAudio", destination: AnyView(VideoToAudioView())),
        Tool(title: "音视频文案提取", subtitle: "本地识别语音，输出文稿 txt", icon: "text.bubble", identifier: "tool.audioToText", destination: AnyView(AudioToTextView())),
    ]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 12) {
                    Text("本地运行，无需上传，保护隐私")
                        .font(.system(size: 14))
                        .foregroundStyle(Theme.textSecondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 4)

                    ForEach(tools) { tool in
                        NavigationLink {
                            tool.destination
                        } label: {
                            WTCard {
                                HStack(spacing: 12) {
                                    Image(systemName: tool.icon)
                                        .font(.system(size: 20, weight: .medium))
                                        .foregroundStyle(Theme.primary)
                                        .frame(width: Theme.iconTile, height: Theme.iconTile)
                                        .background(Theme.primarySoft)
                                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(tool.title)
                                            .font(.system(size: 17, weight: .semibold))
                                            .foregroundStyle(Theme.textPrimary)
                                        Text(tool.subtitle)
                                            .font(.system(size: 13))
                                            .foregroundStyle(Theme.textSecondary)
                                    }
                                    Spacer()
                                    Image(systemName: "chevron.right")
                                        .font(.system(size: 13, weight: .semibold))
                                        .foregroundStyle(Theme.textMuted)
                                }
                            }
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier(tool.identifier)
                    }
                }
                .padding(16)

                Text("所有处理均在本机完成，不上传任何文件")
                    .font(.system(size: 12))
                    .foregroundStyle(Theme.textMuted)
                    .padding(.top, 12)
                    .padding(.bottom, 8)
            }
            .background(Theme.background)
            .navigationTitle("办公常用工具")
            .navigationBarTitleDisplayMode(.inline)
        }
    }
}
