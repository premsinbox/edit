import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    GeneratedPluginRegistrant.register(with: self)
    if let controller = window?.rootViewController as? FlutterViewController {
      let channel = FlutterMethodChannel(name: "com.widgettree.bulkimage/printing", binaryMessenger: controller.binaryMessenger)
      channel.setMethodCallHandler { call, result in
        guard call.method == "printPdf" else { result(FlutterMethodNotImplemented); return }
        guard let args = call.arguments as? [String: Any], let path = args["path"] as? String,
              FileManager.default.fileExists(atPath: path), UIPrintInteractionController.isPrintingAvailable else {
          result(FlutterError(code: "PRINT_UNAVAILABLE", message: "The PDF or printing service is unavailable.", details: nil)); return
        }
        let printer = UIPrintInteractionController.shared
        let info = UIPrintInfo(dictionary: nil)
        info.jobName = URL(fileURLWithPath: path).lastPathComponent
        info.outputType = .general
        printer.printInfo = info
        printer.printingItem = URL(fileURLWithPath: path)
        let completion: UIPrintInteractionController.CompletionHandler = { _, _, error in
          if let error = error { result(FlutterError(code: "PRINT_FAILED", message: error.localizedDescription, details: nil)) }
          else { result(nil) }
        }
        if UIDevice.current.userInterfaceIdiom == .pad {
          printer.present(from: CGRect(x: controller.view.bounds.midX, y: controller.view.bounds.maxY - 1, width: 1, height: 1), in: controller.view, animated: true, completionHandler: completion)
        } else { printer.present(animated: true, completionHandler: completion) }
      }
    }
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }
}
