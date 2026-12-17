import AppKit

func paint(_ size: Int) -> Data {
    let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: size, pixelsHigh: size,
        bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
        colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    let context = NSGraphicsContext(bitmapImageRep: bitmap)!
    NSGraphicsContext.current = context
    let scale = CGFloat(size)/1024
    context.cgContext.scaleBy(x: scale, y: scale)
    let base = NSBezierPath(roundedRect: NSRect(x: 100,y: 100,width: 824,height: 824), xRadius: 194,yRadius: 194)
    NSGraphicsContext.saveGraphicsState()
    let shadow = NSShadow()
    shadow.shadowOffset = NSSize(width: 0,height: -13)
    shadow.shadowBlurRadius = 23
    shadow.shadowColor = .black.withAlphaComponent(0.35)
    shadow.set()
    NSColor.black.setFill()
    base.fill()
    NSGraphicsContext.restoreGraphicsState()
    NSGradient(colors: [.init(srgbRed: 0.53,green: 0.96,blue: 1,alpha: 1),
                        .init(srgbRed: 0.22,green: 0.47,blue: 1,alpha: 1),
                        .init(srgbRed: 0.27,green: 0.11,blue: 0.68,alpha: 1)])!.draw(in: base, angle: -65)
    NSGraphicsContext.saveGraphicsState()
    base.addClip()
    for i in 0..<3 {
        let arc = NSBezierPath(ovalIn: NSRect(x: -150 + 120*i,y: -570 + 84*i,width: 1570,height: 1050))
        NSGradient(starting: NSColor.white.withAlphaComponent(0.27),ending: NSColor.systemIndigo.withAlphaComponent(0))!.draw(in: arc,angle: -90)
    }
    NSGraphicsContext.restoreGraphicsState()
    base.lineWidth = 6
    NSColor.white.withAlphaComponent(0.4).setStroke()
    base.stroke()
    let pill = NSBezierPath(roundedRect: NSRect(x: 185,y: 377,width: 654,height: 270),xRadius: 135,yRadius: 135)
    NSGradient(starting: .init(white: 0.12,alpha: 1), ending: .black)!.draw(in: pill,angle: -90)
    pill.lineWidth = 4
    NSColor.white.withAlphaComponent(0.25).setStroke()
    pill.stroke()
    NSColor(srgbRed: 0.35,green: 1,blue: 0.82,alpha: 1).setFill()
    for (i,h) in [54,112,168,96,60].enumerated() {
        NSBezierPath(roundedRect: NSRect(x: 419+i*40,y: 512-h/2,width: 26,height: h),xRadius: 13,yRadius: 13).fill()
    }
    NSGraphicsContext.restoreGraphicsState()
    return bitmap.representation(using: .png, properties: [:])!
}
let directory = URL(fileURLWithPath: CommandLine.arguments[1])
try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
for n in [16,32,128,256,512] {
    for factor in [1,2] {
        let suffix = factor == 1 ? "" : "@2x"
        try paint(n*factor).write(to: directory.appendingPathComponent("icon_\(n)x\(n)\(suffix).png"))
    }
}
