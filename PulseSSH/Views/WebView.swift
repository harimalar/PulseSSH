// WebView.swift
// PulseSSH — WKWebView wrapper for SwiftUI.

import SwiftUI
import WebKit

struct WebView: NSViewRepresentable {
    let url: URL
    @Binding var canGoBack: Bool
    @Binding var canGoForward: Bool
    @Binding var isLoading: Bool
    @Binding var title: String
    var onURLChange: ((String) -> Void)? = nil
    
    let webView = WKWebView()
    
    func makeNSView(context: Context) -> WKWebView {
        webView.navigationDelegate = context.coordinator
        let request = URLRequest(url: url)
        webView.load(request)
        return webView
    }
    
    func updateNSView(_ nsView: WKWebView, context: Context) {
        // Handle external URL updates if needed
    }
    
    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }
    
    func goBack() {
        webView.goBack()
    }
    
    func goForward() {
        webView.goForward()
    }
    
    func reload() {
        webView.reload()
    }
    
    func load(url: URL) {
        let request = URLRequest(url: url)
        webView.load(request)
    }
    
    class Coordinator: NSObject, WKNavigationDelegate {
        var parent: WebView
        var observers: [NSKeyValueObservation] = []
        
        init(_ parent: WebView) {
            self.parent = parent
            super.init()
            
            // Observe loading state and navigation properties
            observers.append(parent.webView.observe(\.canGoBack, options: [.new]) { webView, _ in
                DispatchQueue.main.async { parent.canGoBack = webView.canGoBack }
            })
            observers.append(parent.webView.observe(\.canGoForward, options: [.new]) { webView, _ in
                DispatchQueue.main.async { parent.canGoForward = webView.canGoForward }
            })
            observers.append(parent.webView.observe(\.isLoading, options: [.new]) { webView, _ in
                DispatchQueue.main.async { parent.isLoading = webView.isLoading }
            })
            observers.append(parent.webView.observe(\.title, options: [.new]) { webView, _ in
                DispatchQueue.main.async { parent.title = webView.title ?? "" }
            })
            observers.append(parent.webView.observe(\.url, options: [.new]) { webView, _ in
                DispatchQueue.main.async {
                    if let newURL = webView.url?.absoluteString {
                        parent.onURLChange?(newURL)
                    }
                }
            })
        }
    }
}
