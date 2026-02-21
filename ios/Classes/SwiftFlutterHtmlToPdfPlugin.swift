import Flutter
import UIKit
import WebKit

public class SwiftFlutterHtmlToPdfPlugin: NSObject, FlutterPlugin{
    var wkWebView : WKWebView!
    var urlObservation: NSKeyValueObservation?

    public static func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(name: "flutter_html_to_pdf", binaryMessenger: registrar.messenger())
    let instance = SwiftFlutterHtmlToPdfPlugin()
    registrar.addMethodCallDelegate(instance, channel: channel)
  }

    /// Gets the root view controller safely across all iOS versions.
    /// Uses UIWindowScene API for iOS 13+ (Scene lifecycle),
    /// falls back to UIApplication.shared.delegate?.window for older versions.
    private func getRootViewController() -> UIViewController? {
        if #available(iOS 13.0, *) {
            return UIApplication.shared.connectedScenes
                .compactMap { $0 as? UIWindowScene }
                .flatMap { $0.windows }
                .first(where: { $0.isKeyWindow })?
                .rootViewController
        }
        return UIApplication.shared.delegate?.window??.rootViewController
    }

    public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "convertHtmlToPdf":
        guard let args = call.arguments as? [String: Any],
              let htmlFilePath = args["htmlFilePath"] as? String else {
            result(FlutterError(code: "INVALID_ARGUMENTS",
                                message: "Missing or invalid arguments",
                                details: nil))
            return
        }

        guard let viewControler = getRootViewController() else {
            result(FlutterError(code: "NO_ROOT_VIEW_CONTROLLER",
                                message: "Could not find root view controller",
                                details: nil))
            return
        }

        wkWebView = WKWebView.init(frame: viewControler.view.bounds)
        wkWebView.isHidden = true
        wkWebView.tag = 100
        viewControler.view.addSubview(wkWebView)

        let htmlFileContent = FileHelper.getContent(from: htmlFilePath)
        wkWebView.loadHTMLString(htmlFileContent, baseURL: Bundle.main.bundleURL)

        urlObservation = wkWebView.observe(\.isLoading, changeHandler: { (webView, change) in
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                let convertedFileURL = PDFCreator.create(printFormatter: self.wkWebView.viewPrintFormatter())
                let convertedFilePath = convertedFileURL.absoluteString.replacingOccurrences(of: "file://", with: "")
                if let viewWithTag = viewControler.view.viewWithTag(100) {
                    viewWithTag.removeFromSuperview()

                    WKWebsiteDataStore.default().fetchDataRecords(ofTypes: WKWebsiteDataStore.allWebsiteDataTypes()) { records in
                        records.forEach { record in
                            WKWebsiteDataStore.default().removeData(ofTypes: record.dataTypes, for: [record], completionHandler: {})
                        }
                    }
                }

                self.urlObservation = nil
                self.wkWebView = nil
                result(convertedFilePath)
            }
        })
    default:
        result(FlutterMethodNotImplemented)
    }
  }
}
