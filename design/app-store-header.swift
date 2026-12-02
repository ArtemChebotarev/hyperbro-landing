// App Store "Header" creative asset (product page header, iOS 27+): a slow, looping
// Hyperbro logo reveal, plus the still PNG the header slot also needs.
//
// Canvas 3840x1646 (21:9). Apple's art safe area is 1646x661 at (1097, 493), centred: on iPhone
// the back/share buttons sit above it and the app icon, name and Get button below it, so the
// wordmark — the only thing that has to be read — stays inside it. The glow is "auxiliary art"
// across the full canvas.
//
// Logo move: the canonical one from hyperbro_intro_v5_safe_9x16.mp4, as in
// gym-tracker-mobile/social/outro/outro.swift (same geometry, copied here; timings played at half speed, see `slow`):
//   1. the lime wordmark is revealed by a soft left-to-right wipe (0.63 s, ease-in-out);
//   2. a short hold (0.12 s);
//   3. the orange bars fill in place, left to right with a hard edge: the H crossbar (0.28 s),
//      then the b bar (0.34 s). The bars never move. Until the orange arrives the H shows a lime
//      crossbar, so it always reads as a full letter.
// Around it: the glow drifts slowly on a closed path, so frame 0 and the last frame match; the
// wordmark rests, then fades out before the loop restarts on an empty frame.
//
// App Store rules: video 5-30 s, 30 or 60 fps, .mov/.m4v/.mp4, muted; the image is a PNG with no
// alpha channel; no URLs, prices or "free".
//
// Usage (from anywhere):
//   swift design/app-store-header.swift <out.mp4> [--still <out.png>] [--safe]
//   --still  also writes the still header (logo fully drawn) as a PNG.
//   --safe   outlines the safe area in red, for checking only.

import AVFoundation
import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

let args = CommandLine.arguments
guard args.count >= 2 else { print("usage: swift app-store-header.swift <out.mp4> [--still <out.png>] [--safe]"); exit(1) }
let outURL = URL(fileURLWithPath: args[1]).absoluteURL
let stillPath: String? = args.firstIndex(of: "--still").flatMap { $0 + 1 < args.count ? args[$0 + 1] : nil }
let showSafe = args.contains("--safe")

let W = 3840, H = 1646
let safe = CGRect(x: 1097, y: 493, width: 1646, height: 661)
let fps: Int32 = 30
let duration = 12.0
let frameCount = Int(duration * Double(fps))

func rgb(_ hex: UInt32, _ a: CGFloat = 1) -> CGColor {
    CGColor(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255, alpha: a)
}
let bgHex: UInt32 = 0x0E0F11
let lime: UInt32 = 0xCDFF57
let orange: UInt32 = 0xFF5B23

// Timeline (seconds). Logo offsets after tStart are the v5 ones stretched by `slow`: the same
// move, played slower, because a header loops in the background rather than opening a clip
// (asked for by Artem, 2026-12-02).
let slow = 2.0
let tStart = 0.8
let tWipe = tStart, wipeDur = 0.63 * slow
let tBarH = tStart + 0.75 * slow, barHDur = 0.28 * slow
let tBarB = tBarH + barHDur, barBDur = 0.34 * slow
let tOut = 10.6, outDur = 0.9               // wordmark fades out, the loop restarts empty

// MARK: - Wordmark geometry (from assets/brand/hyperbro-wordmark-dark.svg, as in outro.swift)

let glyphPaths: [String] = [
    "M333.08,200.00 L425.08,200.00 L352.00,720.00 L260.00,720.00 Z M541.08,200.00 L633.08,200.00 L560.00,720.00 L468.00,720.00 Z",
    "M657.41,340.00 L749.41,340.00 L772.39,517.30 L849.41,340.00 L941.41,340.00 L719.73,850.00 L627.73,850.00 L701.47,680.40 Z",
    "M981.41,340.00 L1221.41,340.00 L1259.22,384.00 L1218.18,676.00 L1168.00,720.00 L1020.00,720.00 L1001.73,850.00 L909.73,850.00 Z M1060.48,432.00 L1148.48,432.00 L1158.79,444.00 L1134.62,616.00 L1120.93,628.00 L1032.93,628.00 Z",
    "M1353.41,340.00 L1549.41,340.00 L1587.22,384.00 L1560.24,576.00 L1368.24,576.00 L1360.93,628.00 L1552.93,628.00 L1546.18,676.00 L1496.00,720.00 L1300.00,720.00 L1262.18,676.00 L1303.22,384.00 Z M1400.48,432.00 L1476.48,432.00 L1486.79,444.00 L1481.17,484.00 L1381.17,484.00 L1386.79,444.00 Z",
    "M1649.41,340.00 L1849.41,340.00 L1883.78,380.00 L1876.48,432.00 L1728.48,432.00 L1688.00,720.00 L1596.00,720.00 Z",
    "M1957.08,200.00 L2049.08,200.00 L2029.41,340.00 L2177.41,340.00 L2215.22,384.00 L2174.18,676.00 L2124.00,720.00 L1884.00,720.00 Z M2016.76,430.00 L2104.76,430.00 L2104.48,432.00 L2114.79,444.00 L2090.62,616.00 L2076.93,628.00 L1988.93,628.00 Z",
    "M2277.41,340.00 L2477.41,340.00 L2511.78,380.00 L2504.48,432.00 L2356.48,432.00 L2316.00,720.00 L2224.00,720.00 Z",
    "M2601.41,340.00 L2797.41,340.00 L2835.22,384.00 L2794.18,676.00 L2744.00,720.00 L2548.00,720.00 L2510.18,676.00 L2551.22,384.00 Z M2648.48,432.00 L2724.48,432.00 L2734.79,444.00 L2710.62,616.00 L2696.93,628.00 L2620.93,628.00 L2610.62,616.00 L2634.79,444.00 Z",
]
let hBarPts: [CGPoint] = [(394.01, 414.00), (512.01, 414.00), (499.08, 506.00), (381.08, 506.00)].map { CGPoint(x: $0.0, y: $0.1) }
let bBarPts: [CGPoint] = [(2028.41, 340.00), (2177.41, 340.00), (2215.22, 384.00), (2208.48, 432.00), (2015.48, 432.00)].map { CGPoint(x: $0.0, y: $0.1) }

func parsePath(_ d: String) -> CGPath {
    let p = CGMutablePath()
    for token in d.split(separator: " ") {
        if token == "Z" { p.closeSubpath(); continue }
        let nums = token.dropFirst().split(separator: ",").compactMap { Double($0) }
        let pt = CGPoint(x: nums[0], y: nums[1])
        if token.first == "M" { p.move(to: pt) } else { p.addLine(to: pt) }
    }
    return p
}
func polygon(_ pts: [CGPoint]) -> CGPath { let p = CGMutablePath(); p.addLines(between: pts); p.closeSubpath(); return p }
let glyphs = glyphPaths.map(parsePath)
let hBar = polygon(hBarPts)
let bBar = polygon(bBarPts)
let contentMinX = 260.0, contentMaxX = 2835.0, contentMinY = 200.0, contentMaxY = 850.0

// MARK: - Easing

func clamp01(_ x: Double) -> Double { min(1, max(0, x)) }
func progress(_ t: Double, _ start: Double, _ dur: Double) -> Double { clamp01((t - start) / dur) }
func easeInOut(_ x: Double) -> Double { x < 0.5 ? 4 * x * x * x : 1 - pow(-2 * x + 2, 3) / 2 }

// MARK: - Drawing

let space = CGColorSpace(name: CGColorSpace.sRGB)!

/// Two soft glows drifting on closed paths (one full turn per loop), so the loop has no seam.
func drawGlow(_ ctx: CGContext, _ t: Double) {
    let phase = 2 * Double.pi * t / duration
    func blob(_ c: CGPoint, _ radius: Double, _ alpha: CGFloat, _ hex: UInt32) {
        let g = CGGradient(colorsSpace: space, colors: [rgb(hex, alpha), rgb(hex, alpha * 0.45), rgb(hex, 0)] as CFArray,
                           locations: [0, 0.45, 1])!
        ctx.drawRadialGradient(g, startCenter: c, startRadius: 0, endCenter: c, endRadius: radius, options: [])
    }
    blob(CGPoint(x: 1920 + 520 * cos(phase), y: 823 + 160 * sin(phase)), 1500, 0.15, lime)
    blob(CGPoint(x: 1920 - 760 * cos(phase + 0.9), y: 900 - 200 * sin(phase + 0.9)), 1150, 0.06, orange)
}

func drawLogo(_ ctx: CGContext, _ t: Double, center: CGPoint, markWidth: Double) {
    let scale = markWidth / (contentMaxX - contentMinX)
    let fadeOut = 1 - easeInOut(progress(t, tOut, outDur))
    guard fadeOut > 0 else { return }
    ctx.saveGState()
    ctx.setAlpha(CGFloat(fadeOut))
    ctx.beginTransparencyLayer(auxiliaryInfo: nil)
    ctx.translateBy(x: center.x - markWidth / 2 - contentMinX * scale, y: center.y - (contentMinY + contentMaxY) / 2 * scale)
    ctx.scaleBy(x: scale, y: scale)

    // 1. Soft left-to-right wipe reveals the lime wordmark (H with a lime crossbar).
    let w = easeInOut(progress(t, tWipe, wipeDur))
    if w > 0 {
        let feather = 120.0
        let edge = contentMinX - feather + w * (contentMaxX - contentMinX + 2 * feather)
        ctx.saveGState()
        ctx.beginTransparencyLayer(auxiliaryInfo: nil)
        ctx.setFillColor(rgb(lime))
        for g in glyphs { ctx.addPath(g); ctx.fillPath(using: .evenOdd) }
        ctx.addPath(hBar); ctx.fillPath()
        ctx.setBlendMode(.destinationIn)
        let mask = CGGradient(colorsSpace: space, colors: [rgb(0, 1), rgb(0, 0)] as CFArray, locations: [0, 1])!
        ctx.drawLinearGradient(mask, start: CGPoint(x: edge - feather, y: 0), end: CGPoint(x: edge, y: 0),
                               options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
        ctx.endTransparencyLayer()
        ctx.restoreGState()
    }
    // 2. Orange bars fill in place, left to right, hard edge — H first, then b.
    func fill(_ path: CGPath, start: Double, dur: Double) {
        let p = progress(t, start, dur)
        guard p > 0 else { return }
        let box = path.boundingBoxOfPath
        ctx.saveGState()
        ctx.clip(to: CGRect(x: box.minX, y: box.minY, width: box.width * p, height: box.height))
        ctx.setFillColor(rgb(orange))
        ctx.addPath(path); ctx.fillPath()
        ctx.restoreGState()
    }
    fill(hBar, start: tBarH, dur: barHDur)
    fill(bBar, start: tBarB, dur: barBDur)
    ctx.endTransparencyLayer()
    ctx.restoreGState()
}

func drawFrame(_ ctx: CGContext, _ t: Double) {
    ctx.saveGState()
    ctx.translateBy(x: 0, y: CGFloat(H))
    ctx.scaleBy(x: 1, y: -1)          // top-left origin, y down — same as the SVG
    ctx.setFillColor(rgb(bgHex))
    ctx.fill(CGRect(x: 0, y: 0, width: W, height: H))
    drawGlow(ctx, t)
    drawLogo(ctx, t, center: CGPoint(x: safe.midX, y: safe.midY), markWidth: 1380)
    if showSafe {
        ctx.setStrokeColor(rgb(0xFF3B30)); ctx.setLineWidth(4); ctx.setLineDash(phase: 0, lengths: [24, 16])
        ctx.stroke(safe)
    }
    ctx.restoreGState()
}

func makeContext(_ data: UnsafeMutableRawPointer?, bytesPerRow: Int, alpha: CGImageAlphaInfo) -> CGContext {
    CGContext(data: data, width: W, height: H, bitsPerComponent: 8, bytesPerRow: bytesPerRow, space: space,
              bitmapInfo: alpha.rawValue | CGBitmapInfo.byteOrder32Little.rawValue)!
}

// MARK: - Still (no alpha channel: the context itself has none)

if let stillPath {
    let ctx = makeContext(nil, bytesPerRow: 0, alpha: .noneSkipFirst)
    drawFrame(ctx, (tBarB + barBDur + tOut) / 2)
    let dest = CGImageDestinationCreateWithURL(URL(fileURLWithPath: stillPath) as CFURL, UTType.png.identifier as CFString, 1, nil)!
    CGImageDestinationAddImage(dest, ctx.makeImage()!, nil)
    CGImageDestinationFinalize(dest)
    print("wrote \(stillPath)")
}

// MARK: - Video (H.264, no audio track)

try? FileManager.default.removeItem(at: outURL)
let writer = try AVAssetWriter(outputURL: outURL, fileType: .mp4)
let input = AVAssetWriterInput(mediaType: .video, outputSettings: [
    AVVideoCodecKey: AVVideoCodecType.h264,
    AVVideoWidthKey: W, AVVideoHeightKey: H,
    AVVideoCompressionPropertiesKey: [AVVideoAverageBitRateKey: 30_000_000,
                                      AVVideoProfileLevelKey: AVVideoProfileLevelH264HighAutoLevel],
    AVVideoColorPropertiesKey: [AVVideoColorPrimariesKey: AVVideoColorPrimaries_ITU_R_709_2,
                                AVVideoTransferFunctionKey: AVVideoTransferFunction_ITU_R_709_2,
                                AVVideoYCbCrMatrixKey: AVVideoYCbCrMatrix_ITU_R_709_2],
])
input.expectsMediaDataInRealTime = false
let adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: input, sourcePixelBufferAttributes: [
    kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
    kCVPixelBufferWidthKey as String: W, kCVPixelBufferHeightKey as String: H,
])
writer.add(input)
writer.startWriting()
writer.startSession(atSourceTime: .zero)

for i in 0..<frameCount {
    while !input.isReadyForMoreMediaData { usleep(2000) }
    var pb: CVPixelBuffer?
    CVPixelBufferPoolCreatePixelBuffer(nil, adaptor.pixelBufferPool!, &pb)
    let buffer = pb!
    CVPixelBufferLockBaseAddress(buffer, [])
    let ctx = makeContext(CVPixelBufferGetBaseAddress(buffer), bytesPerRow: CVPixelBufferGetBytesPerRow(buffer), alpha: .premultipliedFirst)
    drawFrame(ctx, Double(i) / Double(fps))
    CVPixelBufferUnlockBaseAddress(buffer, [])
    adaptor.append(buffer, withPresentationTime: CMTime(value: CMTimeValue(i), timescale: fps))
}
input.markAsFinished()
let sem = DispatchSemaphore(value: 0)
writer.finishWriting { sem.signal() }
sem.wait()
guard writer.status == .completed else { print("video write failed: \(String(describing: writer.error))"); exit(1) }
print("wrote \(outURL.path)")
