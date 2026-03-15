// BrowserView.swift
// PulseSSH — In-app lightweight browser.

import SwiftUI

@MainActor
struct BrowserView: View {
    @EnvironmentObject var container: Container
    @State private var urlString = "https://www.google.com"
    @State private var canGoBack = false
    @State private var canGoForward = false
    @State private var isLoading = false
    @State private var pageTitle = "Browser"
    
    @State private var webView: WebView?
    
    private var bookmarkStore: BrowserBookmarkStore {
        container.browserBookmarkStore
    }
    
    var body: some View {
        VStack(spacing: 0) {
            // Browser Toolbar
            HStack(spacing: 12) {
                HStack(spacing: 8) {
                    Button { webView?.goBack() } label: {
                        Image(systemName: "chevron.left")
                    }
                    .disabled(!canGoBack)
                    .buttonStyle(.plain)
                    
                    Button { webView?.goForward() } label: {
                        Image(systemName: "chevron.right")
                    }
                    .disabled(!canGoForward)
                    .buttonStyle(.plain)
                    
                    Button { webView?.reload() } label: {
                        Image(systemName: "arrow.clockwise")
                    }
                    .buttonStyle(.plain)
                }
                .foregroundStyle(.secondary)
                .font(.title3)
                
                // Address Bar
                HStack {
                    Image(systemName: "lock.fill")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .opacity(urlString.hasPrefix("https") ? 1 : 0)
                    
                    TextField("Search or enter address", text: $urlString)
                        .textFieldStyle(.plain)
                        .onSubmit { loadURL() }
                    
                    if isLoading {
                        ProgressView()
                            .controlSize(.small)
                            .scaleEffect(0.6)
                    }
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(Color.primary.opacity(0.05))
                .clipShape(RoundedRectangle(cornerRadius: 8))
                .overlay(
                    RoundedRectangle(cornerRadius: 8)
                        .stroke(Color.primary.opacity(0.1), lineWidth: 1)
                )
                
                // Unified Bookmark Button (Labeled for easy access)
                Button {
                    let normalizedURL = normalizeURL(urlString)
                    bookmarkStore.toggle(name: pageTitle == "Browser" ? domainFromURL(normalizedURL) : pageTitle, url: normalizedURL)
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: bookmarkStore.isBookmarked(normalizeURL(urlString)) ? "star.fill" : "star")
                        Text(bookmarkStore.isBookmarked(normalizeURL(urlString)) ? "Bookmarked" : "Bookmark")
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(bookmarkStore.isBookmarked(normalizeURL(urlString)) ? Color.yellow.opacity(0.2) : Color.accentColor.opacity(0.1))
                    .foregroundStyle(bookmarkStore.isBookmarked(normalizeURL(urlString)) ? .yellow : .accentColor)
                    .clipShape(RoundedRectangle(cornerRadius: 8))
                }
                .buttonStyle(.plain)
                .help("Add current page to bookmarks")
                
                Spacer()
            }
            .padding(10)
            .background(.ultraThinMaterial)
            
            Divider()
            
            // Bookmarks Bar
            if !bookmarkStore.bookmarks.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 12) {
                        ForEach(bookmarkStore.bookmarks) { bookmark in
                            Button {
                                urlString = bookmark.url
                                loadURL()
                            } label: {
                                HStack(spacing: 4) {
                                    Image(systemName: "globe")
                                        .font(.caption)
                                    Text(bookmark.name)
                                        .lineLimit(1)
                                }
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(Color.accentColor.opacity(0.1))
                                .clipShape(Capsule())
                            }
                            .buttonStyle(.plain)
                            .contextMenu {
                                Button("Remove Bookmark") {
                                    bookmarkStore.remove(id: bookmark.id)
                                }
                            }
                        }
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                }
                .background(Color.primary.opacity(0.02))
                Divider()
            }
            
            // Web Content
            ZStack {
                let wv = WebView(
                    url: URL(string: "https://www.google.com")!,
                    canGoBack: $canGoBack,
                    canGoForward: $canGoForward,
                    isLoading: $isLoading,
                    title: $pageTitle,
                    onURLChange: { newURL in
                        self.urlString = newURL
                    }
                )
                
                wv.onAppear {
                    self.webView = wv
                }
                
                if isLoading && (pageTitle == "Browser" || pageTitle.isEmpty) {
                    VStack(spacing: 15) {
                        ProgressView()
                        Text("Loading...")
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
    
    private func loadURL() {
        var correctedStr = urlString.trimmingCharacters(in: .whitespacesAndNewlines)
        if correctedStr.isEmpty { return }
        
        if !correctedStr.contains("://") {
            if correctedStr.contains(".") && !correctedStr.contains(" ") {
                correctedStr = "https://" + correctedStr
            } else {
                correctedStr = "https://www.google.com/search?q=" + correctedStr.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed)!
            }
        }
        
        if let url = URL(string: correctedStr) {
            webView?.load(url: url)
        }
    }
    
    private func normalizeURL(_ url: String) -> String {
        var str = url.trimmingCharacters(in: .whitespacesAndNewlines)
        if str.hasSuffix("/") {
            str.removeLast()
        }
        return str.lowercased()
    }
    
    private func domainFromURL(_ url: String) -> String {
        if let host = URL(string: url)?.host {
            return host.replacingOccurrences(of: "www.", with: "")
        }
        return "New Bookmark"
    }
}
