import Foundation
import OSLog

enum LogLevel: Int, CaseIterable {
    case debug = 0
    case info = 1
    case warning = 2
    case error = 3
    
    var osLogType: OSLogType {
        switch self {
        case .debug:   return .debug
        case .info:    return .info
        case .warning: return .default
        case .error:   return .error
        }
    }
    
    var emoji: String {
        switch self {
        case .debug:   return "🔍"
        case .info:    return "ℹ️"
        case .warning: return "⚠️"
        case .error:   return "❌"
        }
    }
}

final class Logger {
    static let shared = Logger()
    
    private let osLog: OSLog
    private let subsystem: String
    private var minimumLogLevel: LogLevel = .debug
    
    private init() {
        self.subsystem = "com.voicetype.app"
        self.osLog = OSLog(subsystem: subsystem, category: "VoiceType")
    }
    
    func setMinimumLevel(_ level: LogLevel) {
        minimumLogLevel = level
    }
    
    func debug(_ message: String, file: String = #file, function: String = #function, line: Int = #line) {
        log(message, level: .debug, file: file, function: function, line: line)
    }
    
    func info(_ message: String, file: String = #file, function: String = #function, line: Int = #line) {
        log(message, level: .info, file: file, function: function, line: line)
    }
    
    func warning(_ message: String, file: String = #file, function: String = #function, line: Int = #line) {
        log(message, level: .warning, file: file, function: function, line: line)
    }
    
    func error(_ message: String, file: String = #file, function: String = #function, line: Int = #line) {
        log(message, level: .error, file: file, function: function, line: line)
    }
    
    func log(_ message: String, level: LogLevel = .info, file: String = #file, function: String = #function, line: Int = #line) {
        guard level.rawValue >= minimumLogLevel.rawValue else { return }
        
        let filename = (file as NSString).lastPathComponent
        let logMessage = "\(level.emoji) [\(filename):\(line)] \(function) — \(message)"
        
        os_log("%{public}@", log: osLog, type: level.osLogType, logMessage)
        
        #if DEBUG
        print(logMessage)
        #endif
    }
    
    func logError(_ error: Error, file: String = #file, function: String = #function, line: Int = #line) {
        let nsError = error as NSError
        let message = "Error: \(nsError.localizedDescription) (Domain: \(nsError.domain), Code: \(nsError.code))"
        log(message, level: .error, file: file, function: function, line: line)
        
        if !nsError.userInfo.isEmpty {
            debug("User info: \(nsError.userInfo)", file: file, function: function, line: line)
        }
    }
}
