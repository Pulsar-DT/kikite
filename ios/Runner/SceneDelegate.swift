import Flutter
import UIKit

class SceneDelegate: FlutterSceneDelegate {
  override func scene(
    _ scene: UIScene,
    willConnectTo session: UISceneSession,
    options connectionOptions: UIScene.ConnectionOptions
  ) {
    if let windowScene = scene as? UIWindowScene,
       let appDelegate = AppDelegate.shared ?? (UIApplication.shared.delegate as? AppDelegate) {
      let engine = appDelegate.ensureFlutterEngine()
      if engine.viewController != nil {
        engine.viewController = nil
      }
      let flutterViewController = FlutterViewController(
        engine: engine,
        nibName: nil,
        bundle: nil
      )
      let window = UIWindow(windowScene: windowScene)
      window.rootViewController = flutterViewController
      self.window = window
      window.makeKeyAndVisible()
    }

    super.scene(scene, willConnectTo: session, options: connectionOptions)

    if let url = connectionOptions.urlContexts.first?.url {
      AppDelegate.shared?.handleIncomingDeepLink(url.absoluteString, isInitial: true)
    } else if let userActivity = connectionOptions.userActivities.first(where: {
      $0.activityType == NSUserActivityTypeBrowsingWeb && $0.webpageURL != nil
    }), let url = userActivity.webpageURL {
      AppDelegate.shared?.handleIncomingDeepLink(url.absoluteString, isInitial: true)
    }
  }

  override func sceneDidDisconnect(_ scene: UIScene) {
    if let fvc = window?.rootViewController as? FlutterViewController,
       fvc.engine.viewController === fvc {
      fvc.engine.viewController = nil
    }
    super.sceneDidDisconnect(scene)
  }

  override func scene(
    _ scene: UIScene,
    openURLContexts URLContexts: Set<UIOpenURLContext>
  ) {
    super.scene(scene, openURLContexts: URLContexts)

    if let url = URLContexts.first?.url {
      AppDelegate.shared?.handleIncomingDeepLink(url.absoluteString, isInitial: false)
    }
  }

  override func scene(
    _ scene: UIScene,
    continue userActivity: NSUserActivity
  ) {
    super.scene(scene, continue: userActivity)

    if userActivity.activityType == NSUserActivityTypeBrowsingWeb,
       let url = userActivity.webpageURL {
      AppDelegate.shared?.handleIncomingDeepLink(url.absoluteString, isInitial: false)
    }
  }
}
