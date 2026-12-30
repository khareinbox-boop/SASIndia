import AVFoundation
import UIKit
import WebKit

/// One website page area: progress bar, offline screen, and pop-ups used by payments.
final class WebPane: UIViewController {

    /// Called when an address has finished loading or the page changed its own address.
    var onPageShown: ((WebPane, URL) -> Void)?
    /// Set for pages opened from the home screen, which need a way back.
    var onClose: (() -> Void)?

    private let start: URL
    private var web: WKWebView!
    private var popup: WKWebView?
    private let progress = UIProgressView(progressViewStyle: .bar)
    private let problem = UIStackView()
    private let problemTitle = UILabel()
    private let problemText = UILabel()
    private var watchers: [NSKeyValueObservation] = []
    private var failed = false
    private var lastDonateHandover = Date.distantPast
    private var downloads: [ObjectIdentifier: URL] = [:]

    init(title: String, path: String) {
        start = Site.url(path)
        super.init(nibName: nil, bundle: nil)
        navigationItem.title = title
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("Not used") }

    // Tabs create their view only when first opened, so pages load on demand.
    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .sasPage

        let settings = WKWebViewConfiguration()
        settings.allowsInlineMediaPlayback = true               // live camera preview
        settings.mediaTypesRequiringUserActionForPlayback = []
        settings.preferences.javaScriptCanOpenWindowsAutomatically = true // bank pages
        settings.applicationNameForUserAgent = "Mobile/15E148 SASIndiaApp/1.0"
        web = WKWebView(frame: .zero, configuration: settings)
        prepare(web)
        buildProblemScreen()

        progress.progressTintColor = .sasGold
        progress.trackTintColor = .clear
        progress.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(progress)
        NSLayoutConstraint.activate([
            progress.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            progress.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            progress.trailingAnchor.constraint(equalTo: view.trailingAnchor),
        ])

        watchers = [
            web.observe(\.estimatedProgress) { [weak self] _, _ in
                MainActor.assumeIsolated { self?.updateProgress() }
            },
            web.observe(\.canGoBack) { [weak self] _, _ in
                MainActor.assumeIsolated { self?.updateBackButton() }
            },
            // The site changes pages without a full load, so watch the address itself.
            web.observe(\.url) { [weak self] _, _ in
                MainActor.assumeIsolated { self?.addressChanged() }
            },
        ]
        updateBackButton()
        web.load(URLRequest(url: start))
    }

    /// True when this address is open and loaded properly, not an error page.
    func isShowing(_ url: URL) -> Bool {
        !failed && !web.isLoading && web.url == url
    }

    private func prepare(_ page: WKWebView) {
        page.navigationDelegate = self
        page.uiDelegate = self
        page.allowsBackForwardNavigationGestures = true
        page.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(page)
        fill(page)
    }

    private func fill(_ child: UIView) {
        let area = view.safeAreaLayoutGuide
        NSLayoutConstraint.activate([
            child.topAnchor.constraint(equalTo: area.topAnchor),
            child.bottomAnchor.constraint(equalTo: area.bottomAnchor),
            child.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            child.trailingAnchor.constraint(equalTo: view.trailingAnchor),
        ])
    }

    // MARK: Back button and progress

    private func updateProgress() {
        progress.progress = Float(web.estimatedProgress)
        progress.isHidden = web.estimatedProgress >= 1
    }

    private func updateBackButton() {
        if popup != nil {
            navigationItem.leftBarButtonItem = UIBarButtonItem(
                title: "Close", style: .plain, target: self, action: #selector(goBack))
        } else if web.canGoBack || onClose != nil {
            let button = UIBarButtonItem(image: UIImage(systemName: "chevron.backward"),
                                         style: .plain, target: self, action: #selector(goBack))
            button.accessibilityLabel = "Back"
            navigationItem.leftBarButtonItem = button
        } else {
            navigationItem.leftBarButtonItem = nil
        }
    }

    @objc private func goBack() {
        if popup != nil {
            closePopup()
        } else if problem.isHidden && web.canGoBack {
            web.goBack()
        } else if let onClose = onClose {
            onClose()
        } else if web.canGoBack {
            problem.isHidden = true
            web.goBack()
        }
    }

    private func closePopup() {
        popup?.removeFromSuperview()
        popup = nil
        updateBackButton()
    }

    // MARK: Address changes

    private func addressChanged() {
        guard let url = web.url else { return }
        if Site.isDonate(url) {
            if web.canGoBack { web.goBack() }
            openDonatePage()
        } else if !web.isLoading {
            onPageShown?(self, url)
        }
    }

    /// Donations are taken in Safari; see DonateView.
    private func openDonatePage() {
        guard Date().timeIntervalSince(lastDonateHandover) > 2 else { return }
        lastDonateHandover = Date()
        openOutside(Site.donate)
    }

    // MARK: Problem screen

    private func buildProblemScreen() {
        problemTitle.font = .preferredFont(forTextStyle: .title3)
        problemTitle.textColor = .sasNavy
        problemText.font = .preferredFont(forTextStyle: .body)
        problemText.textColor = .sasMuted
        for label in [problemTitle, problemText] {
            label.numberOfLines = 0
            label.textAlignment = .center
            label.adjustsFontForContentSizeCategory = true
        }
        let retry = UIButton(type: .system)
        retry.setTitle("Try again", for: .normal)
        retry.titleLabel?.font = .preferredFont(forTextStyle: .headline)
        retry.tintColor = .sasIndigo
        retry.heightAnchor.constraint(greaterThanOrEqualToConstant: 44).isActive = true
        retry.addTarget(self, action: #selector(tryAgain), for: .touchUpInside)

        let space = [UIView(), UIView()]
        for part in [space[0], problemTitle, problemText, retry, space[1]] {
            problem.addArrangedSubview(part)
        }
        space[0].heightAnchor.constraint(equalTo: space[1].heightAnchor).isActive = true
        problem.axis = .vertical
        problem.spacing = 10
        problem.isLayoutMarginsRelativeArrangement = true
        problem.directionalLayoutMargins = .init(top: 0, leading: 32, bottom: 0, trailing: 32)
        problem.backgroundColor = .sasPage
        problem.isHidden = true
        problem.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(problem)
        fill(problem)
    }

    private func showProblem(_ title: String, _ text: String) {
        failed = true
        problemTitle.text = title
        problemText.text = text
        problem.isHidden = false
        progress.isHidden = true
    }

    @objc private func tryAgain() {
        problem.isHidden = true
        web.load(URLRequest(url: web.url ?? start))
    }
}

// MARK: - Which links stay in the app

extension WebPane: WKNavigationDelegate {

    func webView(_ webView: WKWebView,
                 decidePolicyFor action: WKNavigationAction) async -> WKNavigationActionPolicy {
        if action.shouldPerformDownload { return .download }
        guard let url = action.request.url else { return .cancel }

        switch url.scheme?.lowercased() ?? "" {
        case "https", "http":
            break
        case "about", "blob", "data":
            return .allow
        case "file", "javascript":
            return .cancel
        default: // upi:, phonepe:, tel:, mailto:, whatsapp: and the like
            openOutside(url)
            return .cancel
        }

        // A link that opens a new window is handled in createWebViewWith below.
        guard let frame = action.targetFrame, frame.isMainFrame else { return .allow }
        if Site.isDonate(url) {
            openDonatePage()
            return .cancel
        }
        if Site.isOwn(url) || Site.host(url, isIn: "razorpay.com") { return .allow }

        // Links from our pages to other sites go to Safari. Once a payment has moved on to
        // Razorpay or a bank, every redirect must stay in this window.
        if Site.isOwn(webView.url) && action.navigationType == .linkActivated {
            openOutside(url)
            return .cancel
        }
        return .allow
    }

    func webView(_ webView: WKWebView,
                 decidePolicyFor response: WKNavigationResponse) async -> WKNavigationResponsePolicy {
        if webView === web, response.isForMainFrame,
           let http = response.response as? HTTPURLResponse, http.statusCode >= 400 {
            failed = true
        }
        return response.canShowMIMEType ? .allow : .download
    }

    func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
        if webView === web { failed = false }
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        guard webView === web, let url = web.url else { return }
        problem.isHidden = true
        onPageShown?(self, url)
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!,
                 withError error: Error) {
        let error = error as NSError
        // Not failures: a load replaced by another, or handed to Safari or a download.
        let cancelled = error.domain == NSURLErrorDomain && error.code == NSURLErrorCancelled
        let handedOver = error.domain == "WebKitErrorDomain" && error.code == 102
        guard webView === web, !cancelled, !handedOver else { return }
        showProblem("This page didn't load", "Check your internet connection and try again.")
    }

    /// iOS stopped this page, usually because memory was low.
    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        if webView === popup { closePopup() }
        showProblem("This page was closed", "The phone was low on memory. Please open it again.")
    }

    func webView(_ webView: WKWebView, navigationAction: WKNavigationAction,
                 didBecome download: WKDownload) {
        download.delegate = self
    }

    func webView(_ webView: WKWebView, navigationResponse: WKNavigationResponse,
                 didBecome download: WKDownload) {
        download.delegate = self
    }
}

// MARK: - Pop-ups, page messages, camera

extension WebPane: WKUIDelegate {

    func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration,
                 for action: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
        let url = action.request.url
        if Site.isDonate(url) {
            openDonatePage()
            return nil
        }
        if let url = url, action.navigationType == .linkActivated {
            if Site.isOwn(url) {
                webView.load(action.request)
                return nil
            }
            if Site.isOwn(webView.url), !Site.host(url, isIn: "razorpay.com") {
                openOutside(url)
                return nil
            }
        }
        closePopup()
        let page = WKWebView(frame: .zero, configuration: configuration)
        prepare(page)
        popup = page
        updateBackButton()
        return page
    }

    func webViewDidClose(_ webView: WKWebView) {
        if webView === popup { closePopup() }
    }

    func webView(_ webView: WKWebView, runJavaScriptAlertPanelWithMessage message: String,
                 initiatedByFrame frame: WKFrameInfo,
                 completionHandler: @escaping @MainActor @Sendable () -> Void) {
        guard canPresent else { return completionHandler() }
        let alert = UIAlertController(title: nil, message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "OK", style: .default) { _ in completionHandler() })
        present(alert, animated: true)
    }

    func webView(_ webView: WKWebView, runJavaScriptConfirmPanelWithMessage message: String,
                 initiatedByFrame frame: WKFrameInfo,
                 completionHandler: @escaping @MainActor @Sendable (Bool) -> Void) {
        guard canPresent else { return completionHandler(false) }
        let alert = UIAlertController(title: nil, message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel) { _ in completionHandler(false) })
        alert.addAction(UIAlertAction(title: "OK", style: .default) { _ in completionHandler(true) })
        present(alert, animated: true)
    }

    private var canPresent: Bool { view.window != nil && presentedViewController == nil }

    /// The case form records a short video inside the page. iOS still asks the person.
    func webView(_ webView: WKWebView, requestMediaCapturePermissionFor origin: WKSecurityOrigin,
                 initiatedByFrame frame: WKFrameInfo, type: WKMediaCaptureType,
                 decisionHandler: @escaping @MainActor @Sendable (WKPermissionDecision) -> Void) {
        let site = URL(string: "\(origin.protocol)://\(origin.host)")
        guard Site.isOwn(site) else { return decisionHandler(.deny) }

        let types: [AVMediaType] = [.video, .audio]
        let refused = types.contains { type in
            let status = AVCaptureDevice.authorizationStatus(for: type)
            return status == .denied || status == .restricted
        }
        if refused && canPresent {
            let alert = UIAlertController(
                title: "Camera and microphone are off",
                message: "To record the video, turn on Camera and Microphone for SAS India in Settings.",
                preferredStyle: .alert)
            alert.addAction(UIAlertAction(title: "Not now", style: .cancel))
            alert.addAction(UIAlertAction(title: "Open Settings", style: .default) { _ in
                if let settings = URL(string: UIApplication.openSettingsURLString) {
                    UIApplication.shared.open(settings)
                }
            })
            present(alert, animated: true)
        }
        decisionHandler(refused ? .deny : .grant)
    }
}

// MARK: - Downloads such as receipts, offered through the share sheet

extension WebPane: WKDownloadDelegate {

    func download(_ download: WKDownload, decideDestinationUsing response: URLResponse,
                  suggestedFilename: String) async -> URL? {
        let folder = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        } catch {
            return nil
        }
        let name = (suggestedFilename as NSString).lastPathComponent
        let file = folder.appendingPathComponent(name.isEmpty ? "download" : name)
        downloads[ObjectIdentifier(download)] = file
        return file
    }

    func downloadDidFinish(_ download: WKDownload) {
        guard let file = downloads.removeValue(forKey: ObjectIdentifier(download)),
              canPresent else { return }
        let share = UIActivityViewController(activityItems: [file], applicationActivities: nil)
        share.popoverPresentationController?.sourceView = view // needed if run on an iPad
        present(share, animated: true)
    }

    func download(_ download: WKDownload, didFailWithError error: Error, resumeData: Data?) {
        downloads[ObjectIdentifier(download)] = nil
        showMessage("The file didn't download.", "Please try again.")
    }
}
