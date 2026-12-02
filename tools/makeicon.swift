import AppKit
import CoreGraphics
import Foundation

// 画 ABar / 指数条 的应用图标。
//
// 为什么用代码画而不是找图：图标要在 16pt 下还认得出，线条粗细、圆角弧度、
// 留白比例都得精确到像素，位图缩放任一处偏移都会糊。这里只算几何，改一个数就能重出。
//
// 用法：swift tools/makeicon.swift <输出目录>
// 产出 1024 的主图，其余尺寸交给 sips 缩，再用 iconutil 打 .icns。

// MARK: - 基本参数

let canvas: CGFloat = 1024
// macOS 11+ 的图标网格本来是「内容占 824、四周留 100」。
// 但实测 macOS 26 会把带透明留白的一律当成旧式图稿，塞进一块浅色底板里缩一圈
// ——同一份 icns 换成满幅的画法就不再套底板。所以这里改成满幅，
// 圆角按 Apple 的比例取 0.2237×边长，和其它 App 摆一起大小才对得上。
let inset: CGFloat = 0
let content = CGRect(x: inset, y: inset, width: canvas - inset * 2, height: canvas - inset * 2)

/// 满幅之后画面变大，折线按相同比例放大，保持原来的留白观感
let chartScale: CGFloat = 1.2
func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
    let c = canvas / 2
    return CGPoint(x: c + (x - c) * chartScale, y: c + (y - c) * chartScale)
}

// MARK: - 形状

/// 超椭圆（squircle）。Apple 自己的圆角不是正圆角，用 |x|^n+|y|^n=1 逼近，
/// n 取 4.5 时和系统图标放一起看不出差别。
func squircle(_ rect: CGRect, n: CGFloat = 4.5) -> CGPath {
    let p = CGMutablePath()
    let cx = rect.midX, cy = rect.midY
    let a = rect.width / 2, b = rect.height / 2
    let steps = 720
    for i in 0...steps {
        let t = CGFloat(i) / CGFloat(steps) * 2 * .pi
        let ct = cos(t), st = sin(t)
        let x = cx + a * copysign(pow(abs(ct), 2 / n), ct)
        let y = cy + b * copysign(pow(abs(st), 2 / n), st)
        if i == 0 { p.move(to: CGPoint(x: x, y: y)) } else { p.addLine(to: CGPoint(x: x, y: y)) }
    }
    p.closeSubpath()
    return p
}

// MARK: - 画

func cg(_ hex: UInt32, _ alpha: CGFloat = 1) -> CGColor {
    CGColor(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255,
            green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255,
            alpha: alpha)
}

let space = CGColorSpace(name: CGColorSpace.sRGB)!
guard let ctx = CGContext(data: nil, width: Int(canvas), height: Int(canvas),
                          bitsPerComponent: 8, bytesPerRow: 0, space: space,
                          bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else {
    print("建不出画布"); exit(1)
}

// 翻成左上角原点，坐标按设计稿读
ctx.translateBy(x: 0, y: canvas)
ctx.scaleBy(x: 1, y: -1)
ctx.setShouldAntialias(true)

let body = squircle(content)

// 底色：深石墨，从上到下略微压暗。渐变做得很淡，避免出现那种塑料感。
ctx.saveGState()
ctx.addPath(body)
ctx.clip()
let grad = CGGradient(colorsSpace: space,
                      colors: [cg(0x2C3644), cg(0x161B22)] as CFArray,
                      locations: [0, 1])!
ctx.drawLinearGradient(grad, start: CGPoint(x: 0, y: content.minY),
                       end: CGPoint(x: 0, y: content.maxY), options: [])
ctx.restoreGState()

// 折线：四段上升，中间给一次回踩，比一条直线上扬更像真实行情
let pts = [p(250, 655),
           p(400, 535),
           p(520, 607),
           p(672, 442),
           p(790, 362)]

ctx.saveGState()
ctx.addPath(body)
ctx.clip()

// 顶部一层极淡的高光，让这块「玻璃」有厚度；不做发光、不做网格
let sheen = CGGradient(colorsSpace: space,
                       colors: [cg(0xFFFFFF, 0.07), cg(0xFFFFFF, 0)] as CFArray,
                       locations: [0, 1])!
ctx.drawLinearGradient(sheen, start: CGPoint(x: 0, y: content.minY),
                       end: CGPoint(x: 0, y: content.midY), options: [])

let line = CGMutablePath()
line.move(to: pts[0])
for p in pts.dropFirst() { line.addLine(to: p) }

// 主线：粗、圆头、圆角。收笔的圆头本身就是「最新价」那个点，不再另画圆点
ctx.addPath(line)
ctx.setStrokeColor(cg(0xF4F8FC))
ctx.setLineWidth(56)
ctx.setLineCap(.round)
ctx.setLineJoin(.round)
ctx.strokePath()

ctx.restoreGState()

// 一圈极淡的描边，压住边缘，浅色桌面上不至于糊成一团
ctx.saveGState()
ctx.addPath(body)
ctx.setStrokeColor(cg(0xFFFFFF, 0.07))
ctx.setLineWidth(3)
ctx.strokePath()
ctx.restoreGState()

// MARK: - 落盘

guard let image = ctx.makeImage() else { print("出图失败"); exit(1) }
let outDir = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "."
let outURL = URL(fileURLWithPath: outDir).appendingPathComponent("icon_1024.png")
guard let dest = CGImageDestinationCreateWithURL(outURL as CFURL, "public.png" as CFString, 1, nil) else {
    print("写不了文件"); exit(1)
}
CGImageDestinationAddImage(dest, image, nil)
CGImageDestinationFinalize(dest)
print("已生成 \(outURL.path)")
