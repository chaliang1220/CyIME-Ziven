import Cocoa
import CoreGraphics
import CoreText

// Generates a crisp vector monochrome template PDF icon (stroked rounded-rect + solid "Cy" glyphs).
// Using stroked frame + solid glyphs (instead of even-odd cutout) guarantees crisp rendering across
// macOS Menu Bar, System Settings, AND the inline CapsLock/Globe input switcher pill.
let args = CommandLine.arguments
guard args.count >= 2 else {
    fputs("Usage: gen_menu_icon.swift <output.pdf>\n", stderr)
    exit(1)
}
let outURL = URL(fileURLWithPath: args[1])

var mediaBox = CGRect(x: 0, y: 0, width: 22, height: 18)
guard let ctx = CGContext(outURL as CFURL, mediaBox: &mediaBox, nil) else {
    fputs("Failed to create PDF context\n", stderr)
    exit(1)
}

ctx.beginPDFPage(nil)

let badgeRect = CGRect(x: 1.5, y: 1.5, width: 19, height: 15)
let borderPath = CGPath(roundedRect: badgeRect, cornerWidth: 3.4, cornerHeight: 3.4, transform: nil)
ctx.setStrokeColor(CGColor(gray: 0.0, alpha: 1.0))
ctx.setLineWidth(1.5)
ctx.addPath(borderPath)
ctx.strokePath()

// Draw solid "Cy" glyphs centered inside the stroked frame
let ctFont = CTFontCreateWithName("HelveticaNeue-Bold" as CFString, 10.5, nil)
let attrString = NSAttributedString(
    string: "Cy",
    attributes: [NSAttributedString.Key(kCTFontAttributeName as String): ctFont]
)
let line = CTLineCreateWithAttributedString(attrString)
let runs = CTLineGetGlyphRuns(line) as! [CTRun]

let glyphPaths = CGMutablePath()
for run in runs {
    let count = CTRunGetGlyphCount(run)
    var glyphs = [CGGlyph](repeating: 0, count: count)
    var positions = [CGPoint](repeating: .zero, count: count)
    CTRunGetGlyphs(run, CFRangeMake(0, count), &glyphs)
    CTRunGetPositions(run, CFRangeMake(0, count), &positions)
    for i in 0..<count {
        if let path = CTFontCreatePathForGlyph(ctFont, glyphs[i], nil) {
            let t = CGAffineTransform(translationX: positions[i].x, y: positions[i].y)
            glyphPaths.addPath(path, transform: t)
        }
    }
}

let bounds = glyphPaths.boundingBoxOfPath
let offsetX = badgeRect.midX - bounds.midX
let offsetY = badgeRect.midY - bounds.midY
let centerTransform = CGAffineTransform(translationX: offsetX, y: offsetY)

ctx.setFillColor(CGColor(gray: 0.0, alpha: 1.0))
ctx.saveGState()
ctx.concatenate(centerTransform)
ctx.addPath(glyphPaths)
ctx.fillPath()
ctx.restoreGState()

ctx.endPDFPage()
ctx.closePDF()
