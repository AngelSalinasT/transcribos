#!/usr/bin/env swift

import AppKit
import Foundation

// Generar iconos de diferentes tamaños para el .icns
let sizes: [CGFloat] = [16, 32, 64, 128, 256, 512, 1024]

let outputDir = FileManager.default.currentDirectoryPath + "/icon-temp.iconset"

// Crear directorio para iconset
try? FileManager.default.removeItem(atPath: outputDir)
try FileManager.default.createDirectory(atPath: outputDir, withIntermediateDirectories: true)

for size in sizes {
    let image = NSImage(size: NSSize(width: size, height: size))

    image.lockFocus()

    // Fondo transparente
    NSColor.clear.setFill()
    NSRect(origin: .zero, size: NSSize(width: size, height: size)).fill()

    // Rounded rectangle (estilo macOS Big Sur+)
    let cornerRadius = size * 0.225 // ~22.5% para el radio de esquinas
    let inset = size * 0.0
    let backgroundRect = NSRect(
        x: inset,
        y: inset,
        width: size - (inset * 2),
        height: size - (inset * 2)
    )
    let backgroundPath = NSBezierPath(roundedRect: backgroundRect, xRadius: cornerRadius, yRadius: cornerRadius)

    // Gradiente moderno y suave (estilo glassmorphism)
    let gradient = NSGradient(colors: [
        NSColor(red: 0.4, green: 0.7, blue: 1.0, alpha: 1.0),  // Azul claro
        NSColor(red: 0.2, green: 0.5, blue: 0.95, alpha: 1.0)  // Azul medio
    ])

    gradient?.draw(in: backgroundPath, angle: 135)

    // Sombra interna sutil para profundidad
    let shadowPath = NSBezierPath(roundedRect: backgroundRect, xRadius: cornerRadius, yRadius: cornerRadius)
    let shadow = NSShadow()
    shadow.shadowColor = NSColor.black.withAlphaComponent(0.15)
    shadow.shadowOffset = NSSize(width: 0, height: -size * 0.01)
    shadow.shadowBlurRadius = size * 0.02

    NSGraphicsContext.current?.saveGraphicsState()
    shadow.set()
    backgroundPath.fill()
    NSGraphicsContext.current?.restoreGraphicsState()

    // Dibujar símbolo SF waveform (sin círculo, solo las ondas)
    if let sfSymbol = NSImage(systemSymbolName: "waveform", accessibilityDescription: nil) {
        let symbolSize = size * 0.5
        let symbolRect = NSRect(
            x: (size - symbolSize) / 2,
            y: (size - symbolSize) / 2,
            width: symbolSize,
            height: symbolSize
        )

        // Sombra para el símbolo
        let symbolShadow = NSShadow()
        symbolShadow.shadowColor = NSColor.black.withAlphaComponent(0.3)
        symbolShadow.shadowOffset = NSSize(width: 0, height: -size * 0.015)
        symbolShadow.shadowBlurRadius = size * 0.03

        NSGraphicsContext.current?.saveGraphicsState()
        symbolShadow.set()

        NSColor.white.set()
        sfSymbol.draw(in: symbolRect, from: .zero, operation: .sourceOver, fraction: 1.0)

        NSGraphicsContext.current?.restoreGraphicsState()
    }

    image.unlockFocus()

    // Guardar imagen en diferentes resoluciones
    if let tiffData = image.tiffRepresentation,
       let bitmapImage = NSBitmapImageRep(data: tiffData),
       let pngData = bitmapImage.representation(using: .png, properties: [:]) {

        let filename = "icon_\(Int(size))x\(Int(size)).png"
        let filePath = outputDir + "/" + filename
        try pngData.write(to: URL(fileURLWithPath: filePath))

        // Para Retina
        if size <= 512 {
            let retinaFilename = "icon_\(Int(size/2))x\(Int(size/2))@2x.png"
            let retinaPath = outputDir + "/" + retinaFilename
            try pngData.write(to: URL(fileURLWithPath: retinaPath))
        }
    }
}

print("✓ Iconos generados en: \(outputDir)")
print("✓ Ejecuta: iconutil -c icns '\(outputDir)' -o AppIcon.icns")
