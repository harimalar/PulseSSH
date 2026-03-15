// TerminalView.swift
// PulseSSH — Embedded terminal view using SwiftTerm.

import SwiftUI
import SwiftTerm

#if os(macOS)
import AppKit

struct TerminalView: NSViewRepresentable {
    let host: String
    let command: String
    var foregroundColor: NSColor = .textColor
    var backgroundColor: NSColor = .black
    var fontSize: Double? = nil
    var onTerminate: (() -> Void)?

    private var resolvedFontSize: CGFloat {
        let saved = UserDefaults.standard.double(forKey: "PulseSSH.fontSize")
        let base = fontSize ?? (saved == 0 ? 12.0 : saved)
        return CGFloat(max(10.0, base))
    }
    
    func makeNSView(context: Context) -> LocalProcessTerminalView {
        let view = LocalProcessTerminalView(frame: .zero)
        view.processDelegate = context.coordinator
        
        // Configure Colors
        view.nativeForegroundColor = foregroundColor
        view.nativeBackgroundColor = backgroundColor
        view.font = NSFont.monospacedSystemFont(ofSize: resolvedFontSize, weight: .regular)
        
        // Use zsh -c to handle pipes and quotes correctly
        let executable = "/bin/zsh"
        let args = ["-c", command]
        let env = [
            "TERM=xterm-256color",
            "PATH=/usr/bin:/bin:/usr/sbin:/sbin",
            "HOME=\(NSHomeDirectory())",
            "USER=\(NSUserName())",
            "SHELL=/bin/zsh"
        ]
        
        view.startProcess(executable: executable, args: args, environment: env, execName: nil)
        
        // Auto-focus the terminal when it appears
        DispatchQueue.main.async {
            view.window?.makeFirstResponder(view)
        }
        
        return view
    }
    
    func updateNSView(_ nsView: LocalProcessTerminalView, context: Context) {
        nsView.nativeForegroundColor = foregroundColor
        nsView.nativeBackgroundColor = backgroundColor
        nsView.font = NSFont.monospacedSystemFont(ofSize: resolvedFontSize, weight: .regular)
    }
    
    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }
    
    // Previous parseCommandArgs was too simple and broke complex shell commands.
    // We now rely on zsh -c to handle the parsing.
    
    class Coordinator: LocalProcessTerminalViewDelegate {
        var parent: TerminalView
        
        init(_ parent: TerminalView) {
            self.parent = parent
        }
        
        func sizeChanged(source: LocalProcessTerminalView, newCols: Int, newRows: Int) {}
        func setTerminalTitle(source: LocalProcessTerminalView, title: String) {}
        
        func hostCurrentDirectoryUpdate(source: SwiftTerm.TerminalView, directory: String?) {}
        func processTerminated(source: SwiftTerm.TerminalView, exitCode: Int32?) {
            DispatchQueue.main.async {
                self.parent.onTerminate?()
            }
        }
        func processExecutableDied() {}
    }
}
#endif
