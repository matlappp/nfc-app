import CoreNFC
import Foundation

/// Why a card is being scanned. Sets the words on the system scan sheet.
nonisolated enum CardScanPurpose: Sendable {
    case pair, clasp, release

    var prompt: String {
        switch self {
        case .pair: String(localized: "Hold your Clasp card near the top of your iPhone.")
        case .clasp: String(localized: "Hold your card near your iPhone to lock in.")
        case .release: String(localized: "Hold your card near your iPhone to unlock.")
        }
    }

    var success: String {
        switch self {
        case .pair: String(localized: "Card paired.")
        case .clasp: String(localized: "Locked in.")
        case .release: String(localized: "Unlocked.")
        }
    }
}

/// Reads a Clasp card and returns its card ID.
protocol CardReading {
    /// - Parameter accepted: Card IDs to accept. Pass nil to accept any Clasp card.
    /// - Throws: `ClaspError`, or `CancellationError` when the person closes the scan sheet.
    func scan(for purpose: CardScanPurpose, accepting accepted: Set<String>?) async throws -> String
}

enum CardReaders {
    /// Core NFC on iPhone. In debug builds without NFC, such as the simulator, a stand-in card.
    static func makeDefault() -> any CardReading {
        #if DEBUG
        if !NFCNDEFReaderSession.readingAvailable {
            return SimulatedCardReader()
        }
        #endif
        return NFCCardReader()
    }
}

/// Reads cards with Core NFC.
final class NFCCardReader: CardReading {
    func scan(for purpose: CardScanPurpose, accepting accepted: Set<String>?) async throws -> String {
        guard NFCNDEFReaderSession.readingAvailable else { throw ClaspError.nfcUnavailable }
        let scan = NDEFCardScan(purpose: purpose, accepted: accepted)
        return try await scan.run()
    }
}

/// Always reads the same card. Used by the simulator and previews.
final class SimulatedCardReader: CardReading {
    static let cardID = "SIMULATED-CARD"

    func scan(for purpose: CardScanPurpose, accepting accepted: Set<String>?) async throws -> String {
        try await Task.sleep(for: .milliseconds(600))
        if let accepted, !accepted.contains(Self.cardID) {
            throw ClaspError.cardNotPaired
        }
        return Self.cardID
    }
}

/// Finds the card ID in a tag's NDEF records.
nonisolated enum NDEFCardDecoder {
    static func cardID(in records: [NFCNDEFPayload]) -> String? {
        for record in records {
            if let url = record.wellKnownTypeURIPayload(), let cardID = ClaspCardLink.cardID(from: url) {
                return cardID
            }
        }
        #if DEBUG
        // During development any tag with NDEF data works as a card.
        if let record = records.first, !record.payload.isEmpty {
            return ClaspCardLink.developmentID(for: record.payload)
        }
        #endif
        return nil
    }
}

/// One NFC scan. The session holds its delegate weakly; `run()` keeps the scan alive until it has a result.
nonisolated private final class NDEFCardScan: NSObject, NFCNDEFReaderSessionDelegate, @unchecked Sendable {
    private let purpose: CardScanPurpose
    private let accepted: Set<String>?
    private let lock = NSLock()
    private var continuation: CheckedContinuation<String, any Error>?
    private var session: NFCNDEFReaderSession?

    init(purpose: CardScanPurpose, accepted: Set<String>?) {
        self.purpose = purpose
        self.accepted = accepted
    }

    func run() async throws -> String {
        try await withCheckedThrowingContinuation { continuation in
            let session = NFCNDEFReaderSession(delegate: self, queue: nil, invalidateAfterFirstRead: false)
            session.alertMessage = purpose.prompt
            lock.withLock {
                self.continuation = continuation
                self.session = session
            }
            session.begin()
        }
    }

    /// Resumes the caller once. Later calls do nothing.
    private func finish(_ result: Result<String, any Error>) {
        let continuation = lock.withLock {
            defer { self.continuation = nil }
            return self.continuation
        }
        continuation?.resume(with: result)
    }

    /// Records the error, then closes the sheet showing it.
    /// The order matters: closing the session reports a cancel, and only the first result counts.
    private func fail(_ session: NFCNDEFReaderSession, with error: ClaspError) {
        finish(.failure(error))
        session.invalidate(errorMessage: error.errorDescription ?? "")
    }

    // MARK: NFCNDEFReaderSessionDelegate

    func readerSession(_ session: NFCNDEFReaderSession, didInvalidateWithError error: any Error) {
        switch (error as? NFCReaderError)?.code {
        case .readerSessionInvalidationErrorUserCanceled:
            finish(.failure(CancellationError()))
        case .readerSessionInvalidationErrorSessionTimeout:
            finish(.failure(ClaspError.scanTimedOut))
        default:
            finish(.failure(ClaspError.scanFailed))
        }
        lock.withLock { self.session = nil }
    }

    func readerSession(_ session: NFCNDEFReaderSession, didDetectNDEFs messages: [NFCNDEFMessage]) {
        // Not called: implementing readerSession(_:didDetect:) below means Clasp connects to tags itself.
    }

    func readerSession(_ session: NFCNDEFReaderSession, didDetect tags: [any NFCNDEFTag]) {
        guard tags.count == 1, let tag = tags.first else {
            session.alertMessage = String(localized: "More than one card found. Hold just one.")
            let detected = DetectedTag(session: session, tag: nil)
            DispatchQueue.global().asyncAfter(deadline: .now() + .milliseconds(500)) {
                detected.session.restartPolling()
            }
            return
        }
        let detected = DetectedTag(session: session, tag: tag)
        session.connect(to: tag) { error in
            guard error == nil, let tag = detected.tag else {
                self.fail(detected.session, with: .scanFailed)
                return
            }
            tag.readNDEF { message, error in
                guard error == nil, let message, let cardID = NDEFCardDecoder.cardID(in: message.records) else {
                    self.fail(detected.session, with: .notAClaspCard)
                    return
                }
                if let accepted = self.accepted, !accepted.contains(cardID) {
                    self.fail(detected.session, with: .cardNotPaired)
                    return
                }
                // Record the card before closing the sheet: closing it reports a cancel.
                self.finish(.success(cardID))
                detected.session.alertMessage = self.purpose.success
                detected.session.invalidate()
            }
        }
    }
}

/// Carries the session and tag into Core NFC's completion handlers.
/// Core NFC calls those handlers on the session's own serial queue, so the values are never used concurrently.
nonisolated private struct DetectedTag: @unchecked Sendable {
    let session: NFCNDEFReaderSession
    let tag: (any NFCNDEFTag)?
}
