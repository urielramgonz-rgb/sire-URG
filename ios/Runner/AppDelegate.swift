import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    let canal = FlutterMethodChannel(
      name: "sire/archivos",
      binaryMessenger: engineBridge.applicationRegistrar.messenger()
    )
    canal.setMethodCallHandler { call, result in
      guard call.method == "guardarPdf" else {
        result(FlutterMethodNotImplemented)
        return
      }
      guard let datos = call.arguments as? [String: Any],
        let nombre = datos["nombre"] as? String,
        let bytes = datos["bytes"] as? FlutterStandardTypedData,
        let ventana = UIApplication.shared.connectedScenes
          .compactMap({ $0 as? UIWindowScene })
          .flatMap({ $0.windows })
          .first(where: { $0.isKeyWindow }),
        let raiz = ventana.rootViewController else {
        result(FlutterError(code: "pdf_no_disponible", message: nil, details: nil))
        return
      }
      var vista = raiz
      while let presentada = vista.presentedViewController {
        vista = presentada
      }
      let carpeta = FileManager.default.temporaryDirectory
        .appendingPathComponent(UUID().uuidString, isDirectory: true)
      let archivo = carpeta.appendingPathComponent(URL(fileURLWithPath: nombre).lastPathComponent)
      do {
        try FileManager.default.createDirectory(at: carpeta, withIntermediateDirectories: true)
        try bytes.data.write(to: archivo, options: .atomic)
      } catch {
        try? FileManager.default.removeItem(at: carpeta)
        result(FlutterError(code: "pdf_no_guardado", message: nil, details: nil))
        return
      }
      let opciones = UIActivityViewController(activityItems: [archivo], applicationActivities: nil)
      opciones.popoverPresentationController?.sourceView = vista.view
      opciones.popoverPresentationController?.sourceRect = CGRect(
        x: vista.view.bounds.midX, y: vista.view.bounds.midY, width: 1, height: 1
      )
      opciones.completionWithItemsHandler = { _, completado, _, error in
        try? FileManager.default.removeItem(at: carpeta)
        if error != nil {
          result(FlutterError(code: "pdf_no_guardado", message: nil, details: nil))
        } else {
          result(completado)
        }
      }
      vista.present(opciones, animated: true)
    }
  }
}
