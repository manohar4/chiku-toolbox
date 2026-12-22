import Foundation
import PDFKit
import AppKit
import ChikuCore

enum PDFTools {
    static func open(_ url: URL) throws -> PDFDocument {
        guard let doc = PDFDocument(url: url) else { throw ToolError.message("Could not open PDF.") }
        return doc
    }
    static func write(_ doc: PDFDocument, name: String) throws -> URL {
        let out = try Output.folder().appendingPathComponent(name + ".pdf")
        guard doc.write(to: out) else { throw ToolError.message("Could not write PDF.") }
        return out
    }
    static func base(_ url: URL, _ suffix: String) -> String {
        url.deletingPathExtension().lastPathComponent + suffix
    }

    static func merge(_ inputs: [URL]) throws -> URL {
        guard inputs.count > 1 else { throw ToolError.message("Pick at least two PDFs.") }
        let merged = PDFDocument()
        for url in inputs {
            let doc = try open(url)
            for i in 0..<doc.pageCount {
                if let page = doc.page(at: i)?.copy() as? PDFPage { merged.insert(page, at: merged.pageCount) }
            }
        }
        return try write(merged, name: "merged")
    }

    static func split(_ input: URL, rangeText: String) throws -> URL {
        let doc = try open(input)
        guard doc.pageCount > 0 else { throw ToolError.message("That PDF has no pages.") }
        let dir = try Output.folder()
        if rangeText.trimmingCharacters(in: .whitespaces).isEmpty {
            for i in 0..<doc.pageCount {
                let single = PDFDocument()
                if let p = doc.page(at: i)?.copy() as? PDFPage { single.insert(p, at: 0) }
                guard single.write(to: dir.appendingPathComponent("\(base(input, ""))-page-\(i + 1).pdf")) else {
                    throw ToolError.message("Could not write page \(i + 1).")
                }
            }
            return dir
        }
        guard let pages = CoreLogic.parsePageRange(rangeText, pageCount: doc.pageCount), !pages.isEmpty else {
            throw ToolError.message("Enter pages like 2-5 or 1,3 (this PDF has \(doc.pageCount) pages).")
        }
        let out = PDFDocument()
        for i in pages {
            if let p = doc.page(at: i)?.copy() as? PDFPage { out.insert(p, at: out.pageCount) }
        }
        let label = pages.count == 1 ? "page-\(pages[0] + 1)" : "pages-\(pages.first! + 1)-\(pages.last! + 1)"
        let url = dir.appendingPathComponent(base(input, "-\(label)") + ".pdf")
        guard out.write(to: url) else { throw ToolError.message("Could not write PDF.") }
        return url
    }

    /// Re-render pages as JPEGs inside a new PDF: big saving on scan-heavy files.
    /// Note: text becomes image (documented in README).
    static func compress(_ input: URL, quality: CGFloat = 0.55, scale: CGFloat = 1.4) throws -> URL {
        let doc = try open(input)
        let out = PDFDocument()
        for i in 0..<doc.pageCount {
            guard let page = doc.page(at: i) else { continue }
            let bounds = page.bounds(for: .mediaBox)
            let size = NSSize(width: bounds.width * scale, height: bounds.height * scale)
            let image = page.thumbnail(of: size, for: .mediaBox)
            guard let tiff = image.tiffRepresentation,
                  let rep = NSBitmapImageRep(data: tiff),
                  let jpeg = rep.representation(using: .jpeg, properties: [.compressionFactor: quality]),
                  let small = NSImage(data: jpeg),
                  let newPage = PDFPage(image: small) else { continue }
            newPage.setBounds(bounds, for: .mediaBox) // keep original page size
            out.insert(newPage, at: out.pageCount)
        }
        guard out.pageCount > 0 else { throw ToolError.message("Compression produced no pages.") }
        return try write(out, name: base(input, "-compressed"))
    }

    static func sign(_ input: URL, signature: String, pageNumber: Int) throws -> URL {
        let doc = try open(input)
        guard doc.pageCount > 0 else { throw ToolError.message("That PDF has no pages.") }
        let index = max(0, min(pageNumber - 1, doc.pageCount - 1))
        guard let page = doc.page(at: index) else { throw ToolError.message("Page not found.") }
        let bounds = page.bounds(for: .mediaBox)
        let rect = NSRect(x: bounds.width - 230, y: 48, width: 190, height: 44)
        let annotation = PDFAnnotation(bounds: rect, forType: .freeText, withProperties: nil)
        annotation.contents = signature
        annotation.font = NSFont(name: "SnellRoundhand", size: 26) ?? NSFont.systemFont(ofSize: 22)
        annotation.fontColor = .black
        annotation.color = .clear
        page.addAnnotation(annotation)
        return try write(doc, name: base(input, "-signed"))
    }

    /// Render pages to images and black out every match, so the text truly
    /// does not exist in the output (not just covered).
    static func redact(_ input: URL, words: [String]) throws -> URL {
        let doc = try open(input)
        let out = PDFDocument()
        var hits = 0
        let selections = words.filter { !$0.isEmpty }
            .flatMap { doc.findString($0, withOptions: [.caseInsensitive]) }
        for i in 0..<doc.pageCount {
            guard let page = doc.page(at: i) else { continue }
            let bounds = page.bounds(for: .mediaBox)
            let scale: CGFloat = 2
            let size = NSSize(width: bounds.width * scale, height: bounds.height * scale)
            let image = page.thumbnail(of: size, for: .mediaBox)
            let canvas = NSImage(size: size)
            canvas.lockFocus()
            image.draw(in: NSRect(origin: .zero, size: size))
            NSColor.black.setFill()
            for selection in selections where selection.pages.contains(page) {
                let r = selection.bounds(for: page)
                NSRect(x: r.minX * scale, y: r.minY * scale,
                       width: r.width * scale, height: r.height * scale).fill()
                hits += 1
            }
            canvas.unlockFocus()
            if let newPage = PDFPage(image: canvas) { out.insert(newPage, at: out.pageCount) }
        }
        guard hits > 0 else { throw ToolError.message("None of those words were found in the PDF.") }
        return try write(out, name: base(input, "-redacted"))
    }

    static func extractText(_ input: URL) throws -> String {
        let doc = try open(input)
        var text = ""
        for i in 0..<doc.pageCount {
            text += (doc.page(at: i)?.string ?? "") + "\n\n"
        }
        if text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            throw ToolError.message("No selectable text found. Try Extract Text (OCR) on page images.")
        }
        return text
    }

    /// Minimal valid .docx (Office Open XML) built and zipped locally.
    static func toWord(_ input: URL) throws -> URL {
        let text = try extractText(input)
        let paragraphs = text.components(separatedBy: "\n")
            .map { "<w:p><w:r><w:t xml:space=\"preserve\">\(xmlEscape($0))</w:t></w:r></w:p>" }
            .joined()
        let documentXML = """
        <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
        <w:document xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main"><w:body>\(paragraphs)</w:body></w:document>
        """
        let contentTypes = """
        <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
        <Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types"><Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/><Default Extension="xml" ContentType="application/xml"/><Override PartName="/word/document.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.document.main+xml"/></Types>
        """
        let rels = """
        <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
        <Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"><Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="word/document.xml"/></Relationships>
        """
        let staging = FileManager.default.temporaryDirectory
            .appendingPathComponent("docx-\(UUID().uuidString)")
        try FileManager.default.createDirectory(
            at: staging.appendingPathComponent("word"), withIntermediateDirectories: true)
        try FileManager.default.createDirectory(
            at: staging.appendingPathComponent("_rels"), withIntermediateDirectories: true)
        try documentXML.write(to: staging.appendingPathComponent("word/document.xml"),
                              atomically: true, encoding: .utf8)
        try contentTypes.write(to: staging.appendingPathComponent("[Content_Types].xml"),
                               atomically: true, encoding: .utf8)
        try rels.write(to: staging.appendingPathComponent("_rels/.rels"),
                       atomically: true, encoding: .utf8)
        let out = try Output.folder().appendingPathComponent(base(input, "") + ".docx")
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: "/usr/bin/zip")
        proc.arguments = ["-r", "-q", out.path, "[Content_Types].xml", "_rels", "word"]
        proc.currentDirectoryURL = staging
        try proc.run(); proc.waitUntilExit()
        guard proc.terminationStatus == 0, FileManager.default.fileExists(atPath: out.path) else {
            throw ToolError.message("Could not build .docx file.")
        }
        return out
    }

    static func xmlEscape(_ s: String) -> String { CoreLogic.xmlEscape(s) }
}
