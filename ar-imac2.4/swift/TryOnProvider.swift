import Foundation

// Unified backend selector & per-generation JSONL ledger for LK2.0 AR Try-On (ar-imac2.4).
// Lets Prakhar switch between OpenAI GPT Image 2.5/2.6 and OpenRouter MAI-Image 2.7 / 2.7 Flash
// with zero changes to TryOnStore / StyleStore call sites.

public enum TryOnImageBackend: Equatable, Hashable, Sendable {
    case openAI(model: String)
    case openRouterMAI(model: MAIModel)

    public static let gpt25 = TryOnImageBackend.openAI(model: "gpt-image-1")
    public static let gpt26 = TryOnImageBackend.openAI(model: "gpt-image-1.5")
    public static let mai27 = TryOnImageBackend.openRouterMAI(model: .mai27)
    public static let mai27Flash = TryOnImageBackend.openRouterMAI(model: .mai27Flash)

    public var id: String {
        switch self {
        case .openAI(let model): return "openai:\(model)"
        case .openRouterMAI(let model): return "openrouter:\(model.rawValue)"
        }
    }

    public var displayName: String {
        switch self {
        case .openAI(let model): return "OpenAI (\(model))"
        case .openRouterMAI(let model): return "OpenRouter (\(model.displayName))"
        }
    }
}

public struct TryOnGenerationResult: Sendable {
    public let imageData: Data
    public let requestID: String
    public let usage: TryOnUsage

    public init(imageData: Data, requestID: String, usage: TryOnUsage) {
        self.imageData = imageData
        self.requestID = requestID
        self.usage = usage
    }
}

/// Thread-safe JSONL audit logger writing per-generation `TryOnUsage` records into Application Support.
/// Ready to forward to LK telemetry or reconcile against OpenRouter `/api/v1/generation?id=...`.
public actor TryOnUsageLog {
    private let fileURL: URL
    private let encoder = JSONEncoder()

    public init(fileURL: URL? = nil) {
        if let fileURL {
            self.fileURL = fileURL
        } else {
            let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
                ?? FileManager.default.temporaryDirectory
            self.fileURL = appSupport
                .appendingPathComponent("LK2TryOn", isDirectory: true)
                .appendingPathComponent("tryon-usage.jsonl")
        }
        self.encoder.outputFormatting = [.sortedKeys]
    }

    public func record(_ usage: TryOnUsage) {
        do {
            let dir = fileURL.deletingLastPathComponent()
            try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            var line = try encoder.encode(usage)
            line.append(0x0A) // newline

            if FileManager.default.fileExists(atPath: fileURL.path) {
                let handle = try FileHandle(forWritingTo: fileURL)
                try handle.seekToEnd()
                try handle.write(contentsOf: line)
                try handle.close()
            } else {
                try line.write(to: fileURL, options: .atomic)
            }
        } catch {
            // Telemetry logging should never block rendering, but stay visible in debug console.
            print("[TryOnUsageLog] Failed writing usage record: \(error.localizedDescription)")
        }
    }

    public func logPath() -> String {
        fileURL.path
    }
}

public struct TryOnRouter: Sendable {
    public let backend: TryOnImageBackend
    private let openAIClient: OpenAIClient?
    private let openRouterClient: OpenRouterClient?
    public let usageLog: TryOnUsageLog?

    public init(
        backend: TryOnImageBackend,
        openAIKey: String = "",
        openRouterKey: String = "",
        usageLog: TryOnUsageLog? = TryOnUsageLog()
    ) {
        self.backend = backend
        let oaTrimmed = openAIKey.trimmingCharacters(in: .whitespacesAndNewlines)
        let orTrimmed = openRouterKey.trimmingCharacters(in: .whitespacesAndNewlines)
        self.openAIClient = oaTrimmed.isEmpty ? nil : OpenAIClient(key: oaTrimmed)
        self.openRouterClient = orTrimmed.isEmpty ? nil : OpenRouterClient(key: orTrimmed)
        self.usageLog = usageLog
    }

    public func edit(
        prompt: String,
        images: [String],
        size: (width: Int, height: Int)? = nil,
        aspectRatio: String = "2:3",
        user: String? = nil,
        pid: String? = nil,
        pose: String? = nil
    ) async throws -> TryOnGenerationResult {
        switch backend {
        case .openAI(let model):
            guard let client = openAIClient else {
                throw TryOnError.noKey
            }
            // Note: OpenAIClient.swift reads TryOnConfig.model; ensure TryOnConfig.model matches `model`
            // or extend OpenAIClient.edit to take an explicit `model` parameter.
            let (png, requestID) = try await client.edit(prompt: prompt, images: images, size: size)
            let usage = TryOnUsage(
                backend: "openai",
                model: model,
                generationID: requestID,
                pid: pid,
                pose: pose,
                userTag: user
            )
            await usageLog?.record(usage)
            return TryOnGenerationResult(imageData: png, requestID: requestID, usage: usage)

        case .openRouterMAI(let maiModel):
            guard let client = openRouterClient else {
                throw TryOnError("OpenRouter API key missing. Add OPENROUTER_API_KEY in TryOnSecrets.plist or env.")
            }
            // Enforce MAI 5-reference ceiling cleanly by trimming trailing duplicate refs if caller passed 6.
            let boundedImages = Array(images.prefix(maiModel.maxInputReferences))
            let (imageData, generationID, varUsage) = try await client.edit(
                prompt: prompt,
                images: boundedImages,
                model: maiModel,
                aspectRatio: aspectRatio,
                user: user,
                pid: pid,
                pose: pose
            )
            await usageLog?.record(varUsage)
            return TryOnGenerationResult(imageData: imageData, requestID: generationID, usage: varUsage)
        }
    }
}
