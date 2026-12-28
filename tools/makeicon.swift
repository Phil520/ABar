import AppKit
import CoreGraphics
import Foundation

// 画 ABar / 指数条 的应用图标。
//
// 造型参照用户给的参考图：左上青蓝、右下紫的对角渐变底，中间一块发亮的玻璃质感主体。
// 中间那枚四角星换成一条上涨的折线，带箭头。
//
// 用法：swift tools/makeicon.swift <输出目录>

let canvas: CGFloat = 1024
let space = CGColorSpace(name: CGColorSpace.sRGB)!

func c(_ hex: UInt32, _ a: CGFloat = 1) -> CGColor {
    CGColor(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255,
            green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255,
            alpha: a)
}

/// 超椭圆（squircle），跟系统 App 图标的圆角一个观感
func squircle(_ rect: CGRect, n: CGFloat = 4.5) -> CGPath {
    let path = CGMutablePath()
    let cx = rect.midX, cy = rect.midY
    let a = rect.width / 2, b = rect.height / 2
    let steps = 720
    for i in 0...steps {
        let t = CGFloat(i) / CGFloat(steps) * 2 * .pi
        let ct = cos(t), st = sin(t)
        let x = cx + a * copysign(pow(abs(ct), 2 / n), ct)
        let y = cy + b * copysign(pow(abs(st), 2 / n), st)
        if i == 0 { path.move(to: CGPoint(x: x, y: y)) } else { path.addLine(to: CGPoint(x: x, y: y)) }
    }
    path.closeSubpath()
    return path
}

guard let ctx = CGContext(data: nil, width: Int(canvas), height: Int(canvas),
                          bitsPerComponent: 8, bytesPerRow: 0, space: space,
                          bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else {
    print("建不出画布"); exit(1)
}

// 翻成左上角原点，坐标按设计稿读
ctx.translateBy(x: 0, y: canvas)
ctx.scaleBy(x: 1, y: -1)
ctx.setShouldAntialias(true)

let body = squircle(CGRect(x: 0, y: 0, width: canvas, height: canvas))

// MARK: - 底：左上青蓝 → 右下紫，对角铺满
ctx.saveGState()
ctx.addPath(body)
ctx.clip()

let bg = CGGradient(colorsSpace: space,
                    colors: [c(0x12C6F2), c(0x2C6BF2), c(0x9A4FE8)] as CFArray,
                    locations: [0, 0.52, 1])!
ctx.drawLinearGradient(bg, start: CGPoint(x: 40, y: 60), end: CGPoint(x: 990, y: 960),
                       options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])

// 中间偏左上的一团冷光，让主体像浮在光里，而不是贴上去的
let glow = CGGradient(colorsSpace: space,
                      colors: [c(0xCFF3FF, 0.36), c(0xCFF3FF, 0)] as CFArray,
                      locations: [0, 1])!
ctx.drawRadialGradient(glow, startCenter: CGPoint(x: 430, y: 410), startRadius: 0,
                       endCenter: CGPoint(x: 430, y: 410), endRadius: 520, options: [])
ctx.restoreGState()

// MARK: - 主体：一条上涨的折线 + 箭头
let pts = [CGPoint(x: 222, y: 690),
           CGPoint(x: 372, y: 562),
           CGPoint(x: 486, y: 632),
           CGPoint(x: 640, y: 456)]

// 末段方向，箭头沿它指出去
let last = pts.last!
let prev = pts[pts.count - 2]
var dx = last.x - prev.x, dy = last.y - prev.y
let len = sqrt(dx * dx + dy * dy)
dx /= len; dy /= len

let tip = CGPoint(x: last.x + dx * 252, y: last.y + dy * 252)
let base = CGPoint(x: last.x + dx * 92, y: last.y + dy * 92)
let perp = CGPoint(x: -dy, y: dx)
let halfW: CGFloat = 98
let left = CGPoint(x: base.x + perp.x * halfW, y: base.y + perp.y * halfW)
let right = CGPoint(x: base.x - perp.x * halfW, y: base.y - perp.y * halfW)

// 主线就收在箭头根部：圆头向前探出一小截，正好被三角形盖住
let lineEnd = base

let linePath = CGMutablePath()
linePath.move(to: pts[0])
for p in pts.dropFirst() { linePath.addLine(to: p) }
linePath.addLine(to: lineEnd)

// 箭头的绕向要和描边轮廓一致，否则重叠处按 nonzero 规则被抵消出个洞
let head = CGMutablePath()
head.move(to: tip)
head.addLine(to: right)
head.addLine(to: left)
head.closeSubpath()

// 折线描边后的轮廓，和箭头并进同一个路径：一次落色，接缝处不会留下一道亮边
let strokeOutline = linePath.copy(strokingWithWidth: 74, lineCap: .round, lineJoin: .round, miterLimit: 10)

// 主体本体：上白下淡青的渐变，模拟玻璃的高光；阴影同一次画出
let fg = CGGradient(colorsSpace: space,
                    colors: [c(0xFFFFFF), c(0xD6EDFF)] as CFArray,
                    locations: [0, 1])!
ctx.saveGState()
ctx.setShadow(offset: CGSize(width: 0, height: 26), blur: 44, color: c(0x2A1B6B, 0.42))
ctx.addPath(strokeOutline)
ctx.addPath(head)
ctx.clip()
ctx.drawLinearGradient(fg, start: CGPoint(x: 200, y: 720), end: CGPoint(x: 820, y: 300),
                       options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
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
