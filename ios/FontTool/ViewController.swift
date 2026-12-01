import UIKit
import WebKit
import UniformTypeIdentifiers

class ViewController: UIViewController, WKUIDelegate, WKNavigationDelegate, WKDownloadDelegate, UIDocumentPickerDelegate {

    private var webView: WKWebView!
    private var statusLabel: UILabel!
    private var retryButton: UIButton!
    private var diagPanel: UIView!
    private var diagText: UITextView!
    private var diagOpenButton: UIButton!
    private var pendingFileCompletion: (([URL]?) -> Void)?
    private var pendingDownloadURL: URL?

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .white

        let configuration = WKWebViewConfiguration()
        configuration.defaultWebpagePreferences.allowsContentJavaScript = true
        let web = WKWebView(frame: .zero, configuration: configuration)
        web.uiDelegate = self
        web.navigationDelegate = self
        web.scrollView.bounces = false
        web.backgroundColor = .black
        web.scrollView.backgroundColor = .black
        web.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(web)
        self.webView = web

        NSLayoutConstraint.activate([
            web.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            web.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            web.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            web.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])

        let label = UILabel()
        label.text = "页面加载失败"
        label.textColor = .white
        label.numberOfLines = 0
        label.textAlignment = .center
        label.font = .systemFont(ofSize: 15)
        label.translatesAutoresizingMaskIntoConstraints = false
        label.isHidden = true
        view.addSubview(label)
        self.statusLabel = label

        let button = UIButton(type: .system)
        button.setTitle("重新加载", for: .normal)
        button.titleLabel?.font = .systemFont(ofSize: 16, weight: .semibold)
        button.setTitleColor(.white, for: .normal)
        button.backgroundColor = UIColor(white: 1, alpha: 0.12)
        button.layer.cornerRadius = 10
        button.contentEdgeInsets = UIEdgeInsets(top: 10, left: 22, bottom: 10, right: 22)
        button.addTarget(self, action: #selector(reloadPage), for: .touchUpInside)
        button.translatesAutoresizingMaskIntoConstraints = false
        button.isHidden = true
        view.addSubview(button)
        self.retryButton = button

        NSLayoutConstraint.activate([
            label.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            label.centerYAnchor.constraint(equalTo: view.centerYAnchor, constant: 40),
            label.leadingAnchor.constraint(greaterThanOrEqualTo: view.leadingAnchor, constant: 36),
            label.trailingAnchor.constraint(lessThanOrEqualTo: view.trailingAnchor, constant: -36),
            button.topAnchor.constraint(equalTo: label.bottomAnchor, constant: 18),
            button.centerXAnchor.constraint(equalTo: view.centerXAnchor)
        ])

        let panel = UIView()
        panel.backgroundColor = .white
        panel.layer.borderColor = UIColor.systemGray.cgColor
        panel.layer.borderWidth = 1
        panel.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(panel)
        self.diagPanel = panel

        let close = UIButton(type: .system)
        close.setTitle("关闭诊断", for: .normal)
        close.titleLabel?.font = .systemFont(ofSize: 13, weight: .semibold)
        close.addTarget(self, action: #selector(closeDiag), for: .touchUpInside)
        close.translatesAutoresizingMaskIntoConstraints = false
        panel.addSubview(close)

        let tv = UITextView()
        tv.isEditable = false
        tv.isSelectable = true
        tv.backgroundColor = .white
        tv.textColor = .black
        tv.font = .systemFont(ofSize: 11)
        tv.translatesAutoresizingMaskIntoConstraints = false
        panel.addSubview(tv)
        self.diagText = tv

        NSLayoutConstraint.activate([
            panel.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            panel.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            panel.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            panel.heightAnchor.constraint(equalTo: view.heightAnchor, multiplier: 0.46),
            close.topAnchor.constraint(equalTo: panel.topAnchor, constant: 6),
            close.trailingAnchor.constraint(equalTo: panel.trailingAnchor, constant: -12),
            close.heightAnchor.constraint(equalToConstant: 28),
            tv.topAnchor.constraint(equalTo: close.bottomAnchor, constant: 2),
            tv.leadingAnchor.constraint(equalTo: panel.leadingAnchor, constant: 10),
            tv.trailingAnchor.constraint(equalTo: panel.trailingAnchor, constant: -10),
            tv.bottomAnchor.constraint(equalTo: panel.bottomAnchor, constant: -8)
        ])

        let open = UIButton(type: .system)
        open.setTitle("诊断", for: .normal)
        open.titleLabel?.font = .systemFont(ofSize: 13, weight: .semibold)
        open.setTitleColor(.white, for: .normal)
        open.backgroundColor = UIColor.black.withAlphaComponent(0.7)
        open.layer.cornerRadius = 14
        open.contentEdgeInsets = UIEdgeInsets(top: 6, left: 14, bottom: 6, right: 14)
        open.addTarget(self, action: #selector(openDiag), for: .touchUpInside)
        open.translatesAutoresizingMaskIntoConstraints = false
        open.isHidden = true
        view.addSubview(open)
        self.diagOpenButton = open

        NSLayoutConstraint.activate([
            open.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),
            open.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -12)
        ])

        log("FontTool 诊断版 v3-diag 启动")
        log("iOS \(UIDevice.current.systemVersion) / \(UIDevice.current.model)")
        log("bundle=\(Bundle.main.bundlePath)")
        if let url = Bundle.main.url(forResource: "index", withExtension: "html") {
            let size = (try? FileManager.default.attributesOfItem(atPath: url.path)[.size] as? NSNumber)?.intValue ?? -1
            log("index.html OK size=\(size)")
        } else {
            log("!! Bundle 内未找到 index.html")
        }

        loadLocalPage()
    }

    @objc private func closeDiag() {
        diagPanel.isHidden = true
        diagOpenButton.isHidden = false
    }

    @objc private func openDiag() {
        diagPanel.isHidden = false
        diagOpenButton.isHidden = true
    }

    private func log(_ msg: String) {
        let ts = DateFormatter.localizedString(from: Date(), dateStyle: .none, timeStyle: .medium)
        let line = "[\(ts)] \(msg)\n"
        DispatchQueue.main.async {
            self.diagText.text += line
            let loc = max(0, self.diagText.text.count - 1)
            self.diagText.scrollRangeToVisible(NSRange(location: loc, length: 1))
        }
    }

    @objc private func reloadPage() {
        statusLabel.isHidden = true
        retryButton.isHidden = true
        loadLocalPage()
    }

    private func loadLocalPage() {
        if let url = Bundle.main.url(forResource: "index", withExtension: "html") {
            log("loadFileURL -> \(url.lastPathComponent)")
            webView.loadFileURL(url, allowingReadAccessTo: url.deletingLastPathComponent())
        } else {
            log("loadLocalPage 失败：无 index.html")
            showLoadError("未找到 index.html 资源，请重新构建并安装 App。")
        }
    }

    private func showLoadError(_ message: String) {
        statusLabel.text = message
        statusLabel.isHidden = false
        retryButton.isHidden = false
    }

    // MARK: - WKNavigationDelegate

    func webView(_ webView: WKWebView,
                 decidePolicyFor navigationAction: WKNavigationAction,
                 decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        if navigationAction.targetFrame?.isMainFrame == true,
           let url = navigationAction.request.url,
           url.scheme == "http" || url.scheme == "https" {
            UIApplication.shared.open(url, options: [:], completionHandler: nil)
            decisionHandler(.cancel)
            return
        }
        decisionHandler(.allow)
    }

    func webView(_ webView: WKWebView,
                 navigationAction: WKNavigationAction,
                 didBecome download: WKDownload) {
        download.delegate = self
    }

    func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
        log("导航开始 didStart")
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        log("导航完成 didFinish")
        statusLabel.isHidden = true
        retryButton.isHidden = true
    }

    func webView(_ webView: WKWebView,
                 didFailProvisionalNavigation navigation: WKNavigation!,
                 withError error: Error) {
        log("provisional 失败: \(error.localizedDescription)")
        showLoadError("页面加载失败：\(error.localizedDescription)")
    }

    func webView(_ webView: WKWebView,
                 didFail navigation: WKNavigation!,
                 withError error: Error) {
        log("导航失败: \(error.localizedDescription)")
        showLoadError("页面加载失败：\(error.localizedDescription)")
    }

    // MARK: - WKUIDelegate

    func webView(_ webView: WKWebView,
                 createWebViewWith configuration: WKWebViewConfiguration,
                 for navigationAction: WKNavigationAction,
                 windowFeatures: WKWindowFeatures) -> WKWebView? {
        if let url = navigationAction.request.url {
            if url.scheme == "http" || url.scheme == "https" {
                UIApplication.shared.open(url, options: [:], completionHandler: nil)
                return nil
            }
            if navigationAction.targetFrame == nil {
                webView.load(navigationAction.request)
            }
        }
        return nil
    }

    @available(iOS 18.4, *)
    func webView(_ webView: WKWebView,
                 runOpenPanelWith parameters: WKOpenPanelParameters,
                 initiatedByFrame frame: WKFrameInfo,
                 completionHandler: @escaping ([URL]?) -> Void) {
        pendingFileCompletion = completionHandler
        let picker = UIDocumentPickerViewController(forOpeningContentTypes: [.item], asCopy: true)
        picker.delegate = self
        picker.allowsMultipleSelection = parameters.allowsMultipleSelection
        present(picker, animated: true)
    }

    // MARK: - UIDocumentPickerDelegate

    func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
        pendingFileCompletion?(urls)
        pendingFileCompletion = nil
    }

    func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
        pendingFileCompletion?(nil)
        pendingFileCompletion = nil
    }

    // MARK: - WKDownloadDelegate

    func download(_ download: WKDownload,
                  decideDestinationUsing response: URLResponse,
                  suggestedFilename: String,
                  completionHandler: @escaping (URL?) -> Void) {
        let fileName = suggestedFilename.isEmpty ? "download.bin" : suggestedFilename
        let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        var destination = documents.appendingPathComponent(fileName)
        if FileManager.default.fileExists(atPath: destination.path) {
            let stem = (fileName as NSString).deletingPathExtension
            let ext = (fileName as NSString).pathExtension
            let timestamp = Int(Date().timeIntervalSince1970)
            destination = documents.appendingPathComponent("\(stem)_\(timestamp).\(ext)")
        }
        pendingDownloadURL = destination
        completionHandler(destination)
    }

    func downloadDidFinish(_ download: WKDownload) {
        let url = pendingDownloadURL
        pendingDownloadURL = nil
        DispatchQueue.main.async {
            guard let url = url else { return }
            let activity = UIActivityViewController(activityItems: [url], applicationActivities: nil)
            if let popover = activity.popoverPresentationController {
                popover.sourceView = self.view
                popover.sourceRect = CGRect(x: self.view.bounds.midX, y: self.view.bounds.midY, width: 0, height: 0)
            }
            self.present(activity, animated: true)
        }
    }

    func download(_ download: WKDownload, didFailWithError error: Error) {
        pendingDownloadURL = nil
    }
}
