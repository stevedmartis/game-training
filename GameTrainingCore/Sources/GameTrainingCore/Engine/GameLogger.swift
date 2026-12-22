import Foundation
import os

/// Sistema unificado de logging para la consola de Xcode, `os.Logger` (Consola.app / `log stream`)
/// y un archivo local consultable desde la propia app en "Ver registro de diagnóstico".
public enum GameLogger {
    private static let subsystem = "com.danmartis.gametraining"
    private static let maxBufferLines = 900
    private static let maxFileBytes = 256 * 1024
    private static let maxMessageChars = 1_500

    // MARK: Loggers os.Log (visibles en Xcode y en Consola.app)

    private static let micOSLog = Logger(subsystem: subsystem, category: "ArrianeMic")
    private static let sttOSLog = Logger(subsystem: subsystem, category: "ArrianeSTT")
    private static let parserOSLog = Logger(subsystem: subsystem, category: "ArrianeParser")
    private static let engineOSLog = Logger(subsystem: subsystem, category: "ArrianeEngine")
    private static let ttsOSLog = Logger(subsystem: subsystem, category: "ArrianeTTS")
    private static let stateOSLog = Logger(subsystem: subsystem, category: "ArrianeState")
    private static let liveOSLog = Logger(subsystem: subsystem, category: "ArrianeLive")
    private static let audioOSLog = Logger(subsystem: subsystem, category: "ArrianeAudio")
    private static let conversationOSLog = Logger(subsystem: subsystem, category: "ArrianeConversation")
    private static let debriefOSLog = Logger(subsystem: subsystem, category: "ArrianeDebrief")

    // MARK: Estado compartido (buffer en memoria + archivo)

    private static let lock = NSLock()
    private static var buffer: [String] = []
    private static let fileQueue = DispatchQueue(label: "com.danmartis.gametraining.logger.file", qos: .utility)

    private static let timestampFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm:ss.SSS"
        return formatter
    }()

    // MARK: API por categoría

    public static func mic(_ message: String) { log(category: "MIC 🎙️", osCategory: "Mic", message: message) }

    public static func stt(_ message: String) { log(category: "STT 📝", osCategory: "STT", message: message) }

    public static func parser(_ message: String) { log(category: "PARSER 🧠", osCategory: "Parser", message: message) }

    public static func engine(_ message: String) { log(category: "ENGINE ⚖️", osCategory: "Engine", message: message) }

    public static func tts(_ message: String) { log(category: "TTS 🔊", osCategory: "TTS", message: message) }

    public static func state(_ message: String) { log(category: "STATE ⚡", osCategory: "State", message: message) }

    /// Ciclo de vida de Gemini Live (conexión, setup, eventos del servidor, cierres).
    public static func live(_ message: String) { log(category: "LIVE 📡", osCategory: "Live", message: message) }

    /// Audio: arranque de AVAudioEngine, echo-gate, reproducción, interrupciones.
    public static func audio(_ message: String) { log(category: "AUDIO 🎧", osCategory: "Audio", message: message) }

    /// Sesión de conversación: turnos, transcripciones, fallback a texto, XP.
    public static func conversation(_ message: String) { log(category: "CHAT 💬", osCategory: "Conversation", message: message) }

    /// Debrief y evaluación.
    public static func debrief(_ message: String) { log(category: "DEBRIEF 📊", osCategory: "Debrief", message: message) }

    // MARK: Acceso al registro

    /// Últimas líneas del registro (para mostrar/compartir desde la app).
    /// Usa el buffer en memoria de esta ejecución; si está vacío, lee el archivo persistido.
    public static func recentLogText(limit: Int = 600) -> String {
        lock.lock()
        let lines = Array(buffer.suffix(max(1, limit)))
        lock.unlock()
        if !lines.isEmpty {
            return lines.joined(separator: "\n")
        }
        guard let url = logFileURL(),
              let contents = try? String(contentsOf: url, encoding: .utf8),
              !contents.isEmpty else {
            return ""
        }
        let fileLines = contents.split(separator: "\n", omittingEmptySubsequences: true).map(String.init)
        return fileLines.suffix(max(1, limit)).joined(separator: "\n")
    }

    /// Ruta del archivo de diagnóstico local (para mostrarla o compartirla).
    public static var logFilePath: String {
        logFileURL()?.path ?? "No disponible"
    }

    /// Vacía el buffer en memoria y borra el archivo de diagnóstico.
    public static func clearLogs() {
        lock.lock()
        buffer.removeAll()
        lock.unlock()
        fileQueue.sync {
            guard let url = logFileURL() else { return }
            try? FileManager.default.removeItem(at: url)
        }
    }

    // MARK: Implementación

    private static func log(category: String, osCategory: String, message: String) {
        let cleanMessage: String
        if message.count > maxMessageChars {
            cleanMessage = String(message.prefix(maxMessageChars)) + "…"
        } else {
            cleanMessage = message
        }

        let timestamp: String = {
            lock.lock()
            defer { lock.unlock() }
            return timestampFormatter.string(from: Date())
        }()
        let line = "[\(timestamp)] [\(category)] \(cleanMessage)"

        // 1. os.Logger (visible en la consola de Xcode, Consola.app y `log stream`).
        //    Se evita `print` para no duplicar cada línea en la consola.
        let osLogger = logger(for: osCategory)
        osLogger.log(level: .default, "\(line, privacy: .public)")

        // 3. Buffer en memoria + archivo local.
        lock.lock()
        buffer.append(line)
        if buffer.count > maxBufferLines {
            buffer.removeFirst(buffer.count - maxBufferLines)
        }
        lock.unlock()

        fileQueue.async {
            appendToFile(line)
        }
    }

    private static func logger(for osCategory: String) -> Logger {
        switch osCategory {
        case "Mic": return micOSLog
        case "STT": return sttOSLog
        case "Parser": return parserOSLog
        case "Engine": return engineOSLog
        case "TTS": return ttsOSLog
        case "State": return stateOSLog
        case "Live": return liveOSLog
        case "Audio": return audioOSLog
        case "Conversation": return conversationOSLog
        case "Debrief": return debriefOSLog
        default: return stateOSLog
        }
    }

    private static func logFileURL() -> URL? {
        guard let base = try? FileManager.default.url(
            for: .applicationSupportDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: true
        ) else { return nil }
        let directory = base.appendingPathComponent("GameTraining", isDirectory: true)
        if !FileManager.default.fileExists(atPath: directory.path) {
            try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        }
        return directory.appendingPathComponent("arriane-diagnostics.log")
    }

    private static func appendToFile(_ line: String) {
        guard let url = logFileURL() else { return }
        guard let data = (line + "\n").data(using: .utf8) else { return }

        let fileManager = FileManager.default
        var existing = (try? Data(contentsOf: url)) ?? Data()

        if existing.count + data.count > maxFileBytes {
            // Rotación sencilla: conservar la mitad más reciente y cortar por salto de línea.
            let keepBytes = maxFileBytes / 2
            let suffix = existing.suffix(keepBytes)
            if let newlineIndex = suffix.firstIndex(of: 0x0A), newlineIndex < suffix.endIndex {
                existing = Data(suffix[suffix.index(after: newlineIndex)...])
            } else {
                existing = Data(suffix)
            }
            try? existing.write(to: url, options: .atomic)
        }

        if let handle = try? FileHandle(forWritingTo: url) {
            defer { try? handle.close() }
            _ = try? handle.seekToEnd()
            try? handle.write(contentsOf: data)
        } else {
            try? (existing + data).write(to: url, options: .atomic)
        }
    }
}
