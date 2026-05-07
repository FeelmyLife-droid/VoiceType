import Foundation
import ServiceManagement

final class AutoLauncher {
    static let shared = AutoLauncher()
    
    private let logger = Logger.shared
    private let launcherIdentifier = "com.voicetype.launcher"
    private let plistPath: String
    private let plistName = "com.voicetype.autolaunch.plist"
    
    private init() {
        let libraryDir = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/LaunchAgents")
            .path
        plistPath = (libraryDir as NSString).appendingPathComponent(plistName)
        ensureLaunchAgentsDirectoryExists()
    }
    
    private func ensureLaunchAgentsDirectoryExists() {
        let launchAgentsDir = (plistPath as NSString).deletingLastPathComponent
        if !FileManager.default.fileExists(atPath: launchAgentsDir) {
            do {
                try FileManager.default.createDirectory(atPath: launchAgentsDir,
                                                         withIntermediateDirectories: true)
                logger.info("Created LaunchAgents directory")
            } catch {
                logger.logError(error)
            }
        }
    }
    
    // MARK: - SMLoginItemSetEnabled (Primary)
    
    @discardableResult
    func enableAutoLaunch() -> Bool {
        logger.info("Enabling auto-launch...")
        
        if #available(macOS 13.0, *) {
            do {
                let service = SMAppService.loginItem(identifier: launcherIdentifier)
                try service.register()
                logger.info("Auto-launch enabled via SMAppService")
                return true
            } catch {
                logger.warning("SMAppService registration failed: \(error.localizedDescription)")
                return enableViaLaunchAgent()
            }
        } else {
            let success = SMLoginItemSetEnabled(launcherIdentifier as CFString, true)
            if success {
                logger.info("Auto-launch enabled via SMLoginItemSetEnabled")
                return true
            } else {
                logger.warning("SMLoginItemSetEnabled failed, trying LaunchAgent fallback")
                return enableViaLaunchAgent()
            }
        }
    }
    
    @discardableResult
    func disableAutoLaunch() -> Bool {
        logger.info("Disabling auto-launch...")
        
        if #available(macOS 13.0, *) {
            do {
                let service = SMAppService.loginItem(identifier: launcherIdentifier)
                try service.unregister()
                logger.info("Auto-launch disabled via SMAppService")
                removeLaunchAgentPlist()
                return true
            } catch {
                logger.warning("SMAppService unregistration failed: \(error.localizedDescription)")
                return disableViaLaunchAgent()
            }
        } else {
            let success = SMLoginItemSetEnabled(launcherIdentifier as CFString, false)
            removeLaunchAgentPlist()
            if success {
                logger.info("Auto-launch disabled via SMLoginItemSetEnabled")
                return true
            } else {
                return disableViaLaunchAgent()
            }
        }
    }
    
    var isEnabled: Bool {
        if #available(macOS 13.0, *) {
            let service = SMAppService.loginItem(identifier: launcherIdentifier)
            return service.status == .enabled
        } else {
            return isLaunchAgentPlistExists()
        }
    }
    
    // MARK: - LaunchAgent Plist Fallback
    
    private func enableViaLaunchAgent() -> Bool {
        logger.info("Setting up LaunchAgent plist...")
        
        let executablePath = Bundle.main.executablePath ?? ""
        guard !executablePath.isEmpty else {
            logger.error("Could not determine executable path")
            return false
        }
        
        let plist: [String: Any] = [
            "Label": launcherIdentifier,
            "ProgramArguments": [executablePath],
            "RunAtLoad": true,
            "KeepAlive": false,
            "StandardOutPath": "/tmp/voicetype.log",
            "StandardErrorPath": "/tmp/voicetype_error.log"
        ]
        
        do {
            let data = try PropertyListSerialization.data(fromPropertyList: plist,
                                                           format: .xml,
                                                           options: 0)
            try data.write(to: URL(fileURLWithPath: plistPath))
            logger.info("LaunchAgent plist written to \(plistPath)")
            
            loadLaunchAgent()
            return true
        } catch {
            logger.logError(error)
            return false
        }
    }
    
    private func disableViaLaunchAgent() -> Bool {
        unloadLaunchAgent()
        return removeLaunchAgentPlist()
    }
    
    private func loadLaunchAgent() {
        let task = Process()
        task.launchPath = "/bin/launchctl"
        task.arguments = ["load", plistPath]
        task.standardOutput = FileHandle.nullDevice
        task.standardError = FileHandle.nullDevice
        do {
            try task.run()
            task.waitUntilExit()
            logger.info("LaunchAgent loaded (exit code: \(task.terminationStatus))")
        } catch {
            logger.logError(error)
        }
    }
    
    private func unloadLaunchAgent() {
        let task = Process()
        task.launchPath = "/bin/launchctl"
        task.arguments = ["unload", plistPath]
        task.standardOutput = FileHandle.nullDevice
        task.standardError = FileHandle.nullDevice
        do {
            try task.run()
            task.waitUntilExit()
            logger.info("LaunchAgent unloaded (exit code: \(task.terminationStatus))")
        } catch {
            logger.logError(error)
        }
    }
    
    private func removeLaunchAgentPlist() -> Bool {
        if FileManager.default.fileExists(atPath: plistPath) {
            do {
                try FileManager.default.removeItem(atPath: plistPath)
                logger.info("LaunchAgent plist removed")
                return true
            } catch {
                logger.logError(error)
                return false
            }
        }
        return true
    }
    
    private func isLaunchAgentPlistExists() -> Bool {
        return FileManager.default.fileExists(atPath: plistPath)
    }
}
