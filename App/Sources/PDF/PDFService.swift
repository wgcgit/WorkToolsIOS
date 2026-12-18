import Foundation
import PDFKit
import UIKit

/// PDF 工具的服务层：加水印 / 转图片 / 压缩。
///
/// 三个工具的共同点：都在本机跑，产物写到 `Application Support/exports/`。
enum PDFService {

    // MARK: - 错误

    enum ServiceError: LocalizedError {
        case cannotOpen
        case noPages
        case emptyWatermark
        case encodeFailed

        var errorDescription: String? {
            switch self {
            case .cannotOpen: return "打不开这个 PDF 文件"
            case .noPages: return "这个 PDF 没有页面"
            case .emptyWatermark: return "请输入水印文字"
            case .encodeFailed: return "生成 PDF 失败"
            }
        }
    }

    // MARK: - 水印参数

    /// 水印颜色（对齐设计规格的 7 个色块）。
    enum WatermarkColor: String, CaseIterable, Identifiable {
        case black, white, green, red, yellow, blue, purple

        var id: String { rawValue }

        var label: String {
            switch self {
            case .black: return "黑"
            case .white: return "白"
            case .green: return "绿"
            case .red: return "红"
            case .yellow: return "黄"
            case .blue: return "蓝"
            case .purple: return "紫"
            }
        }

        var uiColor: UIColor {
            switch self {
            case .black: return UIColor(red: 0x1F / 255, green: 0x29 / 255, blue: 0x37 / 255, alpha: 1)
            case .white: return UIColor(red: 0xFF / 255, green: 0xFF / 255, blue: 0xFF / 255, alpha: 1)
            case .green: return UIColor(red: 0x10 / 255, green: 0xB9 / 255, blue: 0x81 / 255, alpha: 1)
            case .red: return UIColor(red: 0xEF / 255, green: 0x44 / 255, blue: 0x44 / 255, alpha: 1)
            case .yellow: return UIColor(red: 0xF5 / 255, green: 0x9E / 255, blue: 0x0B / 255, alpha: 1)
            case .blue: return UIColor(red: 0x25 / 255, green: 0x63 / 255, blue: 0xEB / 255, alpha: 1)
            case .purple: return UIColor(red: 0x8B / 255, green: 0x5C / 255, blue: 0xF6 / 255, alpha: 1)
            }
        }
    }

    /// 水印排列方式：单排（页面正中一个）/ 多排（平铺）。
    enum WatermarkLayout: String, CaseIterable, Identifiable {
        case single, multiple

        var id: String { rawValue }
        var label: String { self == .single ? "单排" : "多排" }
    }

    /// 水印的全部可调参数。
    struct WatermarkOptions: Sendable {
        /// 字体名（见 `fontChoices`）
        var fontName: String = "黑体"
        /// 字号（单位：PDF 点）
        var fontSize: CGFloat = 100
        var color: WatermarkColor = .blue
        /// 不透明度 0…1
        var opacity: Double = 0.6
        /// 旋转角度（度，负数表示逆时针）
        var rotation: Double = -45
        var layout: WatermarkLayout = .multiple
        /// 横向间距（PDF 点）
        var spacingX: CGFloat = 200
        /// 纵向间距（PDF 点）
        var spacingY: CGFloat = 200
    }

    /// 可选字体（设计规格：黑体/宋体/微软雅黑/楷体/仿宋）。
    static let fontChoices: [String] = ["黑体", "宋体", "微软雅黑", "楷体", "仿宋"]
    /// 可选字号（号）。
    static let fontSizes: [Double] = [10, 20, 50, 100, 150, 200, 300, 500]
    /// 可选旋转角度。
    static let rotationChoices: [Double] = [-45, 0, 45]

    // MARK: - 目录

    /// 导出目录：Application Support/exports
    static func exportsDirectory() throws -> URL {
        let base = try FileManager.default.url(
            for: .applicationSupportDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: true
        )
        let dir = base.appendingPathComponent("exports", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    static func load(_ url: URL) throws -> PDFDocument {
        guard let doc = PDFDocument(url: url) else { throw ServiceError.cannotOpen }
        return doc
    }

    /// 文件体积（字节）。
    static func fileSize(at url: URL) -> Int {
        let attributes = try? FileManager.default.attributesOfItem(atPath: url.path)
        return (attributes?[.size] as? NSNumber)?.intValue ?? 0
    }

    /// 体积文案：8421.6 KB / 3.2 MB
    static func formatSize(_ bytes: Int) -> String {
        let kb = Double(bytes) / 1024
        if kb < 1024 {
            return String(format: "%.1f KB", kb)
        }
        return String(format: "%.1f MB", kb / 1024)
    }

    // MARK: - 加水印

    /// 给指定页加水印文字。`pages` 为 nil 表示全部页。
    ///
    /// - Note: 输出 PDF 的页面尺寸统一取第一页的 media box；
    ///   尺寸不同的页面会等比缩放居中放进这一页（PDF 规范一页一个尺寸）。
    static func watermark(
        pdfURL: URL,
        text: String,
        pages: ClosedRange<Int>?,
        outputURL: URL,
        options: WatermarkOptions = WatermarkOptions()
    ) throws -> URL {
        let doc = try load(pdfURL)
        guard doc.pageCount > 0 else { throw ServiceError.noPages }

        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw ServiceError.emptyWatermark }

        let range: ClosedRange<Int> = pages ?? 1...doc.pageCount
        let firstBounds = doc.page(at: 0)?.bounds(for: .mediaBox)
            ?? CGRect(x: 0, y: 0, width: 612, height: 792)
        let outputSize = firstBounds.size

        let renderer = UIGraphicsPDFRenderer(bounds: CGRect(origin: .zero, size: outputSize))
        try renderer.writePDF(to: outputURL) { context in
            for index in 0..<doc.pageCount {
                guard let page = doc.page(at: index) else { continue }
                context.beginPage()
                let mapping = PageMapping(pageBounds: page.bounds(for: .mediaBox), target: CGRect(origin: .zero, size: outputSize))
                PDFService.draw(page: page, mapping: mapping, in: context.cgContext)
                if range.contains(index + 1) {
                    PDFService.drawWatermark(text: trimmed, options: options, mapping: mapping, in: context.cgContext)
                }
            }
        }
        return outputURL
    }

    /// 水印在页面上的落点（PDF 坐标系：原点在左下）。
    ///
    /// 算法与网页版一致：网格从左上交点开始铺开，网格点绕页面中心旋转，
    /// 落在页面外的不画。
    static func watermarkPositions(
        text: String,
        options: WatermarkOptions,
        pageSize: CGSize
    ) -> [CGPoint] {
        let center = CGPoint(x: pageSize.width / 2, y: pageSize.height / 2)
        if options.layout == .single {
            return [center]
        }

        let fontSize = max(options.fontSize, 1)
        let spacingX = max(options.spacingX, fontSize * 1.2)
        let spacingY = max(options.spacingY, fontSize * 2.5)

        let angle = options.rotation * .pi / 180
        let cosA = CGFloat(cos(angle))
        let sinA = CGFloat(sin(angle))

        let textWidth = fontSize * CGFloat(max(text.count, 1)) * 0.6
        let textHeight = fontSize
        let rotatedWidth = abs(textWidth * cosA) + abs(textHeight * sinA)
        let rotatedHeight = abs(textWidth * sinA) + abs(textHeight * cosA)

        let columns = max(Int(ceil((pageSize.width + rotatedWidth * 2) / spacingX)), 1)
        let rows = max(Int(ceil((pageSize.height + rotatedHeight * 2) / spacingY)), 1)

        let startX = -rotatedWidth
        let startY = pageSize.height + rotatedHeight

        var result: [CGPoint] = []
        for row in 0..<rows {
            for column in 0..<columns {
                let gridX = startX + CGFloat(column) * spacingX
                let gridY = startY - CGFloat(row) * spacingY
                let dx = gridX - center.x
                let dy = gridY - center.y
                let rotatedX = dx * cosA - dy * sinA + center.x
                let rotatedY = dx * sinA + dy * cosA + center.y
                if rotatedX < -20 || rotatedX > pageSize.width + 20 { continue }
                if rotatedY < -20 || rotatedY > pageSize.height + 20 { continue }
                result.append(CGPoint(x: rotatedX, y: rotatedY))
            }
        }
        return result
    }

    /// 水印字体：找不到对应字体时退回系统字体。
    static func watermarkFont(_ name: String, size: CGFloat) -> UIFont {
        let names: [String: String] = [
            "黑体": "STHeitiSC-Light",
            "宋体": "STSongtiSC-Regular",
            // iOS 没有微软雅黑，用苹方代替
            "微软雅黑": "PingFangSC-Regular",
            "楷体": "STKaitiSC-Regular",
            "仿宋": "STFangsongSC-Regular",
        ]
        if let postScript = names[name], let font = UIFont(name: postScript, size: size) {
            return font
        }
        return UIFont.systemFont(ofSize: size, weight: .medium)
    }

    // MARK: - 转图片

    /// 逐页渲染成 PNG（网页版/Mac 版一致：全量转换、PNG）。
    static func toImages(pdfURL: URL, outputDir: URL, scale: CGFloat = 2) throws -> [URL] {
        let doc = try load(pdfURL)
        guard doc.pageCount > 0 else { throw ServiceError.noPages }
        try FileManager.default.createDirectory(at: outputDir, withIntermediateDirectories: true)

        var urls: [URL] = []
        for index in 0..<doc.pageCount {
            guard let page = doc.page(at: index) else { continue }
            guard let image = PDFService.renderImage(page: page, scale: scale) else { continue }
            guard let data = image.pngData() else { continue }
            let url = outputDir.appendingPathComponent("page-\(index + 1).png")
            try data.write(to: url)
            urls.append(url)
        }
        return urls
    }

    /// 「PDF 转图片 PDF」：每页渲染成 JPEG 后重新合成一个 PDF。
    ///
    /// JPEG 以 `DCTDecode` 直接嵌进 PDF（不是无损位图），
    /// 所以体积可控 —— 这也是「PDF 压缩」的实现基础。
    static func toImagePDF(
        pdfURL: URL,
        outputURL: URL,
        scale: CGFloat = 1,
        quality: CGFloat = 0.8
    ) throws -> URL {
        let doc = try load(pdfURL)
        guard doc.pageCount > 0 else { throw ServiceError.noPages }

        var pages: [ImagePage] = []
        for index in 0..<doc.pageCount {
            guard let page = doc.page(at: index) else { continue }
            guard let image = PDFService.renderImage(page: page, scale: scale) else { continue }
            guard let jpeg = image.jpegData(compressionQuality: quality) else { continue }
            let bounds = page.bounds(for: .mediaBox)
            pages.append(
                ImagePage(
                    jpeg: jpeg,
                    pixelWidth: Int((image.size.width * image.scale).rounded()),
                    pixelHeight: Int((image.size.height * image.scale).rounded()),
                    mediaWidth: bounds.width,
                    mediaHeight: bounds.height
                )
            )
        }
        guard !pages.isEmpty else { throw ServiceError.encodeFailed }
        try PDFService.writeImagePDF(pages: pages, to: outputURL)
        return outputURL
    }

    // MARK: - 压缩

    /// 按目标体积压缩：逐页渲染成 JPEG 后重新合成 PDF。
    ///
    /// 先降画质，还超就降分辨率（最多 8 轮）。
    static func compress(pdfURL: URL, targetBytes: Int, outputURL: URL) throws -> URL {
        let doc = try load(pdfURL)
        guard doc.pageCount > 0 else { throw ServiceError.noPages }

        var scale: CGFloat = 1
        var quality: CGFloat = 0.75
        for _ in 0..<8 {
            _ = try PDFService.toImagePDF(pdfURL: pdfURL, outputURL: outputURL, scale: scale, quality: quality)
            if PDFService.fileSize(at: outputURL) <= targetBytes { break }
            if quality > 0.4 {
                quality -= 0.15
            } else {
                scale = max(scale * 0.75, 0.3)
                quality = 0.7
            }
        }
        return outputURL
    }

    // MARK: - 内部实现

    /// 一页 PDF 在输出页里的位置映射。
    private struct PageMapping {
        let pageBounds: CGRect
        /// 页面内容在输出页（UIKit 坐标）里的实际矩形
        let target: CGRect
        let scale: CGFloat

        init(pageBounds: CGRect, target: CGRect) {
            self.pageBounds = pageBounds
            let scale = min(
                target.width / max(pageBounds.width, 1),
                target.height / max(pageBounds.height, 1)
            )
            self.scale = scale
            let size = CGSize(width: pageBounds.width * scale, height: pageBounds.height * scale)
            self.target = CGRect(
                x: target.midX - size.width / 2,
                y: target.midY - size.height / 2,
                width: size.width,
                height: size.height
            )
        }

        /// PDF 坐标（左下原点）→ UIKit 坐标（左上原点）
        func uiPoint(_ point: CGPoint) -> CGPoint {
            CGPoint(
                x: target.minX + (point.x - pageBounds.minX) * scale,
                y: target.maxY - (point.y - pageBounds.minY) * scale
            )
        }
    }

    /// 把一页 PDF 内容画进 UIKit 上下文（自动纠正 PDF 的左下原点）。
    private static func draw(page: PDFPage, mapping: PageMapping, in ctx: CGContext) {
        ctx.saveGState()
        ctx.translateBy(x: mapping.target.minX, y: mapping.target.maxY)
        ctx.scaleBy(x: mapping.scale, y: -mapping.scale)
        ctx.translateBy(x: -mapping.pageBounds.minX, y: -mapping.pageBounds.minY)
        page.draw(with: .mediaBox, to: ctx)
        ctx.restoreGState()
    }

    /// 在页面上叠加水印文字。
    private static func drawWatermark(
        text: String,
        options: WatermarkOptions,
        mapping: PageMapping,
        in ctx: CGContext
    ) {
        let font = watermarkFont(options.fontName, size: options.fontSize * mapping.scale)
        let attributes: [NSAttributedString.Key: Any] = [
            .font: font,
            .foregroundColor: options.color.uiColor.withAlphaComponent(CGFloat(options.opacity)),
        ]
        let attributed = NSAttributedString(string: text, attributes: attributes)
        let textSize = attributed.size()

        for position in watermarkPositions(text: text, options: options, pageSize: mapping.pageBounds.size) {
            let point = mapping.uiPoint(position)
            ctx.saveGState()
            ctx.translateBy(x: point.x, y: point.y)
            // PDF 里负角度是逆时针，UIKit 上下文是 y 向下的，符号相反
            ctx.rotate(by: CGFloat(-options.rotation * .pi / 180))
            attributed.draw(at: CGPoint(x: -textSize.width / 2, y: -textSize.height / 2))
            ctx.restoreGState()
        }
    }

    /// 渲染一页为位图。
    static func renderImage(page: PDFPage, scale: CGFloat) -> UIImage? {
        let bounds = page.bounds(for: .mediaBox)
        let size = CGSize(width: bounds.width * scale, height: bounds.height * scale)
        let format = UIGraphicsImageRendererFormat()
        format.scale = scale
        format.opaque = true
        let renderer = UIGraphicsImageRenderer(size: size, format: format)
        return renderer.image { context in
            UIColor.white.setFill()
            context.fill(CGRect(origin: .zero, size: size))
            let ctx = context.cgContext
            ctx.saveGState()
            ctx.translateBy(x: 0, y: size.height)
            ctx.scaleBy(x: scale, y: -scale)
            ctx.translateBy(x: -bounds.minX, y: -bounds.minY)
            page.draw(with: .mediaBox, to: ctx)
            ctx.restoreGState()
        }
    }

    /// 图片版 PDF 的一页。
    private struct ImagePage {
        let jpeg: Data
        let pixelWidth: Int
        let pixelHeight: Int
        let mediaWidth: CGFloat
        let mediaHeight: CGFloat
    }

    /// 手写一个最小 PDF 容器：每页一个 JPEG XObject（DCTDecode）。
    ///
    /// 为什么不用 `UIGraphicsPDFRenderer`：它把位图以无损（Flate）方式写进 PDF，
    /// 体积降不下来；直接写 `DCTDecode` 才能用 JPEG 画质控制体积。
    private static func writeImagePDF(pages: [ImagePage], to outputURL: URL) throws {
        var out = Data()
        var offsets: [Int] = []

        func addObject(_ body: Data) {
            offsets.append(out.count)
            let number = offsets.count
            out.append(Data("\(number) 0 obj\n".utf8))
            out.append(body)
            out.append(Data("\nendobj\n".utf8))
        }

        // 1: Catalog
        addObject(Data("<< /Type /Catalog /Pages 2 0 R >>".utf8))
        // 2: Pages
        var kids: [String] = []
        for index in pages.indices {
            kids.append("\(3 + index * 3) 0 R")
        }
        addObject(Data("<< /Type /Pages /Kids [\(kids.joined(separator: " "))] /Count \(pages.count) >>".utf8))

        for (index, page) in pages.enumerated() {
            let pageNumber = 3 + index * 3
            let contentNumber = pageNumber + 1
            let imageNumber = pageNumber + 2

            let media = "\(page.mediaWidth) \(page.mediaHeight)"
            // 注意：`.utf8` 的优先级比 `+` 高，所以必须先把整个字符串拼好再 `.utf8`，
            // 否则最后一段是 String.UTF8View，和前面的 String 加不起来。
            let pageDict = "<< /Type /Page /Parent 2 0 R /MediaBox [0 0 \(media)] "
                + "/Resources << /XObject << /Im0 \(imageNumber) 0 R >> >> "
                + "/Contents \(contentNumber) 0 R >>"
            addObject(Data(pageDict.utf8))

            let content = "q\n\(page.mediaWidth) 0 0 \(page.mediaHeight) 0 0 cm\n/Im0 Do\nQ\n"
            let contentData = Data(content.utf8)
            var contentObject = Data("<< /Length \(contentData.count) >>\nstream\n".utf8)
            contentObject.append(contentData)
            contentObject.append(Data("\nendstream".utf8))
            addObject(contentObject)

            var imageObject = Data(
                ("<< /Type /XObject /Subtype /Image /Width \(page.pixelWidth) /Height \(page.pixelHeight) "
                    + "/ColorSpace /DeviceRGB /BitsPerComponent 8 /Filter /DCTDecode "
                    + "/Length \(page.jpeg.count) >>\nstream\n").utf8
            )
            imageObject.append(page.jpeg)
            imageObject.append(Data("\nendstream".utf8))
            addObject(imageObject)
        }

        let xrefOffset = out.count
        var xref = Data("xref\n0 \(offsets.count + 1)\n".utf8)
        xref.append(Data("0000000000 65535 f \n".utf8))
        for offset in offsets {
            xref.append(Data(String(format: "%010d 00000 n \n", offset).utf8))
        }
        out.append(xref)
        out.append(Data(
            "trailer\n<< /Size \(offsets.count + 1) /Root 1 0 R >>\nstartxref\n\(xrefOffset)\n%%EOF\n".utf8
        ))

        try out.write(to: outputURL)
    }
}
