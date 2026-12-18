#!/bin/sh
# Render the same SwiftUI viewport as the editor without launching the app.
set -eu
cd "$(dirname "$0")/.."
out=$(mktemp -d /tmp/scriptwidget-viewport.XXXXXX)
echo "$out"
cat > "$out/check.swift" <<'SWIFT'
import AppKit
import SwiftUI
SWIFT
sed -n '/^private struct WidgetPreviewViewport/,/^}/p' iOS/ScriptWidget/View/CodeEditor/Preview/ScriptCodePreviewView.swift >> "$out/check.swift"
cat >> "$out/check.swift" <<'SWIFT'
@main struct Check {
    @MainActor static func main() throws {
        for canvas in [CGSize(width: 720, height: 338), CGSize(width: 338, height: 720)] {
            let tile = Color.indigo.overlay(Text("Extra Large").foregroundStyle(.white).font(.largeTitle))
                .frame(width: canvas.width, height: canvas.height)
            for width in [320, 393, 800] {
                let viewport = WidgetPreviewViewport(canvas: canvas) { tile }
                let before = ZStack { Color.black; tile }
                for (name, view) in [("before", AnyView(before)), ("after", AnyView(viewport.background(.black)))] {
                    let renderer = ImageRenderer(content: view)
                    renderer.proposedSize = ProposedViewSize(width: CGFloat(width), height: 300)
                    guard let image = renderer.cgImage else { fatalError("Missing render") }
                    if name == "after" {
                        precondition(image.width == width && image.height == 300)
                        let bitmap = NSBitmapImageRep(cgImage: image)
                        precondition(bitmap.colorAt(x: width/2, y: 150)!.blueComponent > 0.2)
                        precondition(bitmap.colorAt(x: 1, y: 150)!.blueComponent < 0.1)
                    } else if canvas.width > CGFloat(width) {
                        precondition(image.width > width)
                    }
                    let file = "\(name)-\(Int(canvas.width))-\(width).png"
                    try NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])!
                        .write(to: URL(fileURLWithPath: file))
                }
            }
        }
    }
}
SWIFT
cd "$out"
swiftc -parse-as-library -module-cache-path "$out/cache" check.swift -o check
./check
