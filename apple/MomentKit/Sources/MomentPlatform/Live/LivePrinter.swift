#if canImport(SwiftUI) && (os(iOS) || os(macOS))
import CoreGraphics
import Foundation
import MomentEngine
import MomentFeatures
import MomentServices
#if os(iOS)
import UIKit
#else
import AppKit
import ApplicationServices
import PDFKit
#endif

/// Answers a waiting function once. Some of Apple's functions answer twice, or call their handler although they said they would not.
final class Answer<Value>: @unchecked Sendable {
    private let lock = NSLock()
    private var waiting: CheckedContinuation<Value, any Error>?
    init(_ waiting: CheckedContinuation<Value, any Error>) { self.waiting = waiting }
    func give(_ result: Result<Value, any Error>) {
        lock.lock()
        let now = waiting
        waiting = nil
        lock.unlock()
        now?.resume(with: result)
    }
}

/// Everything goes to the printer as a PDF in the size of the paper.
@MainActor public final class LivePrinter: NSObject, PrinterDevice {
    public override init() {}

    public func print(_ picture: any CanvasImage, _ job: StripPrintJob, printer: String?) async throws -> Bool {
        guard let bitmap = picture.bitmap, let page = Self.page(bitmap, job) else { throw APIError("print") }
        return try await send(page, width: job.width, height: job.height, isTwoSided: false, printer: printer)
    }
    public func print(_ job: PrintJob) async throws -> Bool {
        try await send(Data(contentsOf: job.pdf.url), width: job.width, height: job.height, isTwoSided: job.isTwoSided, printer: nil)
    }

    /// White paper with the picture once in every place.
    private static func page(_ picture: CGImage, _ job: StripPrintJob) -> Data? {
        let data = NSMutableData()
        var sheet = CGRect(x: 0, y: 0, width: job.width * 72, height: job.height * 72)
        guard let target = CGDataConsumer(data: data), let c = CGContext(consumer: target, mediaBox: &sheet, nil) else { return nil }
        c.beginPDFPage(nil)
        c.setFillColor(CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 1))
        c.fill(sheet)
        c.interpolationQuality = .high
        for box in job.copies {
            // A PDF counts from the bottom.
            let bottom = job.height - box.y - box.height
            c.draw(picture, in: CGRect(x: box.x * 72, y: bottom * 72, width: box.width * 72, height: box.height * 72))
        }
        c.endPDFPage()
        c.closePDF()
        return data as Data
    }

    #if os(iOS)
    /// Inches of the paper that is being printed.
    private var paper = CGSize.zero
    private var picker: UIPrinterPickerController?

    private func send(_ pdf: Data, width: Double, height: Double, isTwoSided: Bool, printer: String?) async throws -> Bool {
        guard UIPrintInteractionController.isPrintingAvailable, UIPrintInteractionController.canPrint(pdf) else { throw APIError("print") }
        paper = CGSize(width: width, height: height)
        let info = UIPrintInfo(dictionary: nil)
        info.jobName = "Moment Cut"
        // `.photo` prints to the edge and in photo quality, but not on both sides.
        info.outputType = isTwoSided ? .general : .photo
        info.orientation = width > height ? .landscape : .portrait
        info.duplex = isTwoSided ? .shortEdge : .none
        let window = UIPrintInteractionController.shared
        window.printInfo = info
        window.printingItem = pdf
        window.delegate = self
        return try await withCheckedThrowingContinuation { (done: CheckedContinuation<Bool, any Error>) in
            let answer = Answer(done)
            let ended: UIPrintInteractionController.CompletionHandler = { _, completed, error in
                if completed { answer.give(.success(true)) } else if let error { answer.give(.failure(error)) } else { answer.give(.success(false)) }
            }
            let began: Bool
            if let printer, let url = URL(string: printer) {
                began = window.print(to: UIPrinter(url: url), completionHandler: ended)
            } else if UIDevice.current.userInterfaceIdiom == .pad, let view = Front.controller?.view {
                began = window.present(from: Self.middle(view), in: view, animated: true, completionHandler: ended)
            } else {
                began = window.present(animated: true, completionHandler: ended)
            }
            if !began { answer.give(.failure(APIError("print"))) }
        }
    }
    private static func middle(_ view: UIView) -> CGRect { CGRect(x: view.bounds.midX, y: view.bounds.midY, width: 1, height: 1) }

    public func pickPrinter() async -> String? {
        let picker = UIPrinterPickerController(initiallySelectedPrinter: nil)
        self.picker = picker
        defer { self.picker = nil }
        let picked: String? = try? await withCheckedThrowingContinuation { (done: CheckedContinuation<String?, any Error>) in
            let answer = Answer(done)
            let ended: UIPrinterPickerController.CompletionHandler = { picker, isPicked, _ in
                answer.give(.success(isPicked ? picker.selectedPrinter?.url.absoluteString : nil))
            }
            let began: Bool
            if UIDevice.current.userInterfaceIdiom == .pad, let view = Front.controller?.view {
                began = picker.present(from: Self.middle(view), in: view, animated: true, completionHandler: ended)
            } else {
                began = picker.present(animated: true, completionHandler: ended)
            }
            if !began { answer.give(.success(nil)) }
        }
        return picked
    }
    #else
    private func send(_ pdf: Data, width: Double, height: Double, isTwoSided: Bool, printer: String?) async throws -> Bool {
        let info = NSPrintInfo()
        info.topMargin = 0; info.bottomMargin = 0; info.leftMargin = 0; info.rightMargin = 0
        info.orientation = width > height ? .landscape : .portrait
        info.paperSize = NSSize(width: width * 72, height: height * 72)
        info.isHorizontallyCentered = true; info.isVerticallyCentered = true
        if let printer {
            guard let known = NSPrinter(name: printer) else { throw APIError("print") }
            info.printer = known
        }
        let settings = PMPrintSettings(info.pmPrintSettings())
        // "Tumble" turns the paper over the short edge.
        PMSetDuplex(settings, PMDuplexMode(isTwoSided ? kPMDuplexTumble : kPMDuplexNone))
        info.updateFromPMPrintSettings()
        guard let document = PDFDocument(data: pdf), let work = document.printOperation(for: info, scalingMode: .pageScaleToFit, autoRotate: false) else { throw APIError("print") }
        work.jobTitle = "Moment Cut"
        work.showsPrintPanel = printer == nil
        work.showsProgressPanel = printer == nil
        if work.run() { return true }
        // Without a window nobody can have closed it.
        if printer != nil { throw APIError("print") }
        return false
    }
    public func pickPrinter() async -> String? {
        let names = NSPrinter.printerNames
        guard !names.isEmpty else { return nil }
        let list = NSPopUpButton(frame: NSRect(x: 0, y: 0, width: 260, height: 26), pullsDown: false)
        list.addItems(withTitles: names)
        let question = NSAlert()
        question.messageText = L("인쇄")
        question.accessoryView = list
        question.addButton(withTitle: L("확인"))
        question.addButton(withTitle: L("취소"))
        return question.runModal() == .alertFirstButtonReturn ? list.titleOfSelectedItem : nil
    }
    #endif
}

#if os(iOS)
extension LivePrinter: UIPrintInteractionControllerDelegate {
    public func printInteractionController(_ controller: UIPrintInteractionController, choosePaper papers: [UIPrintPaper]) -> UIPrintPaper {
        // Papers are listed upright.
        let short = min(paper.width, paper.height), long = max(paper.width, paper.height)
        return UIPrintPaper.bestPaper(forPageSize: CGSize(width: short * 72, height: long * 72), withPapersFrom: papers)
    }
}
#endif
#endif
