import AppKit
for a in CommandLine.arguments.dropFirst() {
  let p = a.split(separator: ":"); let name = String(p[0]); let size = Int(p[1])!
  let alpha = name.hasPrefix("launch")
  guard let img = NSImage(contentsOfFile: name + ".svg"),
        let cg = img.cgImage(forProposedRect: nil, context: nil, hints: [.ctm: NSAffineTransform(transform: AffineTransform(scaleByX: CGFloat(size) / img.size.width, byY: CGFloat(size) / img.size.height))]) else { print("fail", name); continue }
  let ctx = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: alpha ? CGImageAlphaInfo.premultipliedLast.rawValue : CGImageAlphaInfo.noneSkipLast.rawValue)!
  ctx.interpolationQuality = .high
  ctx.draw(cg, in: CGRect(x: 0, y: 0, width: size, height: size))
  let rep = NSBitmapImageRep(cgImage: ctx.makeImage()!)
  try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: name + ".png")); print("ok", name, cg.width)
}
