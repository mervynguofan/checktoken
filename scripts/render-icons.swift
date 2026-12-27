// 生成 CheckToken 各平台应用图标。
// 用法：swift scripts/render-icons.swift <仓库根目录>
import AppKit
import Foundation

let root = URL(fileURLWithPath: CommandLine.arguments[1])

struct Palette {
    static let ink = NSColor(calibratedRed: 0.031, green: 0.055, blue: 0.094, alpha: 1)
    static let deep = NSColor(calibratedRed: 0.086, green: 0.153, blue: 0.231, alpha: 1)
    static let mint = NSColor(calibratedRed: 0.35, green: 0.94, blue: 0.83, alpha: 1)
    static let mintSoft = NSColor(calibratedRed: 0.55, green: 1.0, blue: 0.91, alpha: 1)
    static let amber = NSColor(calibratedRed: 1.0, green: 0.75, blue: 0.41, alpha: 1)
}

/// 苹果式超椭圆（squircle），n = 5
func squirclePath(in rect: NSRect, exponent: Double = 5) -> NSBezierPath {
    let path = NSBezierPath()
    let a = rect.width / 2, b = rect.height / 2
    let cx = rect.midX, cy = rect.midY
    let steps = 512
    for index in 0...steps {
        let t = Double(index) / Double(steps) * 2 * Double.pi
        let cosT = cos(t), sinT = sin(t)
        let x = cx + a * copysign(pow(abs(cosT), 2 / exponent), cosT)
        let y = cy + b * copysign(pow(abs(sinT), 2 / exponent), sinT)
        if index == 0 { path.move(to: NSPoint(x: x, y: y)) } else { path.line(to: NSPoint(x: x, y: y)) }
    }
    path.close()
    return path
}

/// 闪电主体，按给定矩形居中绘制
func drawBolt(in rect: NSRect, color: NSColor) {
    let w = rect.width, h = rect.height
    let p = NSBezierPath()
    p.move(to: NSPoint(x: rect.minX + w * 0.55, y: rect.minY + h * 0.98))
    p.line(to: NSPoint(x: rect.minX + w * 0.22, y: rect.minY + h * 0.53))
    p.line(to: NSPoint(x: rect.minX + w * 0.47, y: rect.minY + h * 0.53))
    p.line(to: NSPoint(x: rect.minX + w * 0.44, y: rect.minY + h * 0.02))
    p.line(to: NSPoint(x: rect.minX + w * 0.80, y: rect.minY + h * 0.49))
    p.line(to: NSPoint(x: rect.minX + w * 0.55, y: rect.minY + h * 0.49))
    p.close()
    color.setFill()
    p.fill()
}

/// 额度刻度环与琥珀刻度点
func drawGauge(in rect: NSRect, monochrome: Bool) {
    let center = NSPoint(x: rect.midX, y: rect.midY)
    let radius = rect.width * 0.40
    if !monochrome {
        let ring = NSBezierPath(ovalIn: NSRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2))
        NSColor(calibratedRed: 0.55, green: 1, blue: 0.9, alpha: 0.20).setStroke()
        ring.lineWidth = rect.width * 0.026
        ring.stroke()
        let dashed = NSBezierPath(ovalIn: NSRect(x: center.x - radius * 0.82, y: center.y - radius * 0.82, width: radius * 1.64, height: radius * 1.64))
        NSColor(calibratedRed: 0.55, green: 1, blue: 0.9, alpha: 0.12).setStroke()
        dashed.lineWidth = max(1, rect.width * 0.008)
        dashed.setLineDash([rect.width * 0.022, rect.width * 0.030], count: 2, phase: 0)
        dashed.stroke()
    }
    let arc = NSBezierPath()
    arc.appendArc(withCenter: center, radius: radius * 0.98, startAngle: 218, endAngle: 322)
    (monochrome ? NSColor.white : Palette.mint).setStroke()
    arc.lineWidth = rect.width * 0.024
    arc.lineCapStyle = .round
    arc.stroke()
    if !monochrome {
        Palette.amber.setFill()
        NSBezierPath(ovalIn: NSRect(x: center.x + radius * 0.78, y: center.y - radius * 0.86, width: rect.width * 0.05, height: rect.width * 0.05)).fill()
    }
}

/// artRatio：图形相对底板的比例；plateRatio：底板相对画布的比例（0 表示满幅）
func render(size: Int, plateRatio: Double, artRatio: Double, fullBleed: Bool, monochrome: Bool, transparent: Bool) -> Data {
    let s = CGFloat(size)
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: size, pixelsHigh: size, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    let gc = NSGraphicsContext(bitmapImageRep: rep)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = gc
    gc.imageInterpolation = .high
    let canvas = NSRect(x: 0, y: 0, width: s, height: s)

    let plate: NSRect
    if fullBleed {
        plate = canvas
    } else {
        let side = s * CGFloat(plateRatio)
        plate = NSRect(x: (s - side) / 2, y: (s - side) / 2, width: side, height: side)
    }

    if !transparent {
        if fullBleed {
            NSGradient(colors: [Palette.deep, Palette.ink])!.draw(in: canvas, angle: 315)
        } else {
            let shape = squirclePath(in: plate)
            shape.addClip()
            NSGradient(colors: [Palette.deep, Palette.ink])!.draw(in: plate, angle: 315)
            NSGraphicsContext.current!.cgContext.resetClip()
        }
    }

    let art = NSRect(
        x: plate.midX - plate.width * CGFloat(artRatio) / 2,
        y: plate.midY - plate.height * CGFloat(artRatio) / 2,
        width: plate.width * CGFloat(artRatio),
        height: plate.height * CGFloat(artRatio)
    )
    if monochrome {
        drawBolt(in: art, color: NSColor.white)
    } else {
        drawGauge(in: art, monochrome: false)
        drawBolt(in: art, color: Palette.mint)
    }

    gc.flushGraphics()
    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])!
}

func write(_ data: Data, to relative: String) {
    let url = root.appendingPathComponent(relative)
    try! FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
    try! data.write(to: url)
}

// macOS / iPadOS：Apple 图标网格要求底板占画布约 82%，四周留白
let macSizes: [(Int, Int)] = [(16, 16), (16, 32), (32, 32), (32, 64), (128, 128), (128, 256), (256, 256), (256, 512), (512, 512), (512, 1024)]
for (point, pixels) in macSizes {
    let data = render(size: pixels, plateRatio: 0.82, artRatio: 0.62, fullBleed: false, monochrome: false, transparent: false)
    write(data, to: "App/Assets.xcassets/AppIcon.appiconset/icon-\(point)-\(point == pixels ? "1x" : "2x").png")
}

// iOS / iPadOS：单张 1024 满幅无透明，系统自己套圆角遮罩
write(render(size: 1024, plateRatio: 1, artRatio: 0.56, fullBleed: true, monochrome: false, transparent: false),
      to: "iOS/Assets.xcassets/AppIcon.appiconset/icon-1024.png")

// Android：自适应图标（108dp 画布，72dp 安全区）
for (density, size) in [("mdpi", 108), ("hdpi", 162), ("xhdpi", 216), ("xxhdpi", 324), ("xxxhdpi", 432)] {
    write(render(size: size, plateRatio: 1, artRatio: 0.58, fullBleed: true, monochrome: false, transparent: true),
          to: "android/app/src/main/res/drawable-\(density)/ic_launcher_foreground.png")
    write(render(size: size, plateRatio: 1, artRatio: 0.58, fullBleed: true, monochrome: true, transparent: true),
          to: "android/app/src/main/res/drawable-\(density)/ic_launcher_monochrome.png")
    write(render(size: size, plateRatio: 1, artRatio: 1, fullBleed: true, monochrome: false, transparent: false),
          to: "android/app/src/main/res/drawable-\(density)/ic_launcher_background.png")
}

// Android 旧版启动图（API 26 以下由系统直接显示整图）
for (density, size) in [("mdpi", 48), ("hdpi", 72), ("xhdpi", 96), ("xxhdpi", 144), ("xxxhdpi", 192)] {
    write(render(size: size, plateRatio: 0.94, artRatio: 0.60, fullBleed: false, monochrome: false, transparent: true),
          to: "android/app/src/main/res/mipmap-\(density)/ic_launcher.png")
    write(render(size: size, plateRatio: 0.94, artRatio: 0.60, fullBleed: false, monochrome: false, transparent: true),
          to: "android/app/src/main/res/mipmap-\(density)/ic_launcher_round.png")
}

// Windows：.ico 需要 16/24/32/48/64/128/256，Windows 不做圆角遮罩，自己留边
var icoEntries: [(Int, Data)] = []
for size in [16, 24, 32, 48, 64, 128, 256] {
    let data = render(size: size, plateRatio: 0.88, artRatio: 0.60, fullBleed: false, monochrome: false, transparent: true)
    icoEntries.append((size, data))
    write(data, to: "design/assets/checktoken-\(size).png")
}
var ico = Data([0, 0, 1, 0])   // reserved + type
func appendLE<T: FixedWidthInteger>(_ value: T) {
    withUnsafeBytes(of: value.littleEndian) { ico.append(contentsOf: $0) }
}
appendLE(UInt16(icoEntries.count))
var offset = 6 + 16 * icoEntries.count
for (size, data) in icoEntries {
    ico.append(UInt8(size == 256 ? 0 : size))
    ico.append(UInt8(size == 256 ? 0 : size))
    ico.append(UInt8(0))
    ico.append(UInt8(0))
    appendLE(UInt16(1))
    appendLE(UInt16(32))
    appendLE(UInt32(data.count))
    appendLE(UInt32(offset))
    offset += data.count
}
for (_, data) in icoEntries { ico.append(data) }
write(ico, to: "windows/CheckToken.Windows/Assets/checktoken.ico")
write(render(size: 256, plateRatio: 0.88, artRatio: 0.60, fullBleed: false, monochrome: false, transparent: true),
      to: "windows/CheckToken.Windows/Assets/checktoken.png")
write(render(size: 512, plateRatio: 0.82, artRatio: 0.62, fullBleed: false, monochrome: false, transparent: false),
      to: "design/assets/checktoken-512.png")
write(render(size: 1024, plateRatio: 0.82, artRatio: 0.62, fullBleed: false, monochrome: false, transparent: false),
      to: "design/assets/checktoken-1024.png")
print("图标资源已生成")
