//
//  CourierFlutterAppDelegate.swift
//  courier_flutter
//
//  Created by Michael Miller on 10/3/22.
//

import UIKit
import Flutter
import Courier_iOS

@available(iOSApplicationExtension, unavailable)
open class CourierFlutterDelegate: FlutterAppDelegate {
    
    // MARK: Getters
    
    private var app: UIApplication {
        get {
            return UIApplication.shared
        }
    }
    
    private var notificationCenter: UNUserNotificationCenter {
        get {
            return UNUserNotificationCenter.current()
        }
    }
    
    // MARK: Props
    private var channel: FlutterMethodChannel? {
        get {
            return CourierFlutterChannel.shared.channel
        }
    }
    private var lastClickedPush: ClickedPush? = nil
    private var foregroundPresentationOptions: UNNotificationPresentationOptions = []
    
    // False until the app is first on screen. A push clicked before that opened the app.
    private var hasBecomeActive = false
    
    // MARK: Init
    
    override init() {
        super.init()
        
        // Set the api agent version
        Courier.agent = CourierAgent.flutterIOS("5.2.0")
        
        // Handle notification registration
        app.registerForRemoteNotifications()
        notificationCenter.delegate = self
        
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(onDidBecomeActive),
            name: UIApplication.didBecomeActiveNotification,
            object: nil
        )
        
    }
    
    @objc private func onDidBecomeActive() {
        hasBecomeActive = true
    }
    
    // MARK: Events
    
    open override func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey : Any]? = nil) -> Bool {
        
        // The courier_flutter_system channel is registered by CourierPlugin, on the engine's
        // messenger, not from this delegate's window. Apps on the UIScene lifecycle have no window
        // here at launch. See CourierSystemMethodHandler.
        return super.application(application, didFinishLaunchingWithOptions: launchOptions)
        
    }
    
    // MARK: System Channel
    
    // Called by CourierSystemMethodHandler, on the main actor
    
    internal func sendLastClickedPushNotification(on channel: FlutterMethodChannel) {
        
        // Fetch the last push notification that was clicked
        guard let push = lastClickedPush else {
            return
        }
        
        // Dart gives each listener a click id once, so sending the same click again is safe.
        // It replies true when at least one more click listener got it.
        channel.invokeMethod("push.clicked", arguments: push.arguments) { [weak self] reply in
            
            // A newer click replaces this one
            guard let self = self, self.lastClickedPush === push, reply as? Bool == true else {
                return
            }
            
            push.deliveriesLeft -= 1
            
            if push.deliveriesLeft == 0 {
                self.lastClickedPush = nil
            }
            
        }
        
    }
    
    internal func setForegroundPresentationOptions(_ options: [String]) {
        
        // Clear out and add presentation optionset
        foregroundPresentationOptions = []
        options.forEach { option in
            switch option {
            case "sound": foregroundPresentationOptions.insert(.sound)
            case "badge": foregroundPresentationOptions.insert(.badge)
            case "list": if #available(iOS 14.0, *) { foregroundPresentationOptions.insert(.list) } else { foregroundPresentationOptions.insert(.alert) }
            case "banner": if #available(iOS 14.0, *) { foregroundPresentationOptions.insert(.banner) } else { foregroundPresentationOptions.insert(.alert) }
            default: break
            }
        }
        
    }
    
    // MARK: Messaging
    
    open override func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification, withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        
        Task {
            
            await handleNotification(
                content: notification.request.content,
                event: .delivered
            )
            
            completionHandler(foregroundPresentationOptions)

        }
        
    }
    
    open override func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse, withCompletionHandler completionHandler: @escaping () -> Void) {
        
        // Read it now. The app can become active while the task below runs.
        let openedApp = !hasBecomeActive
        
        Task {
            
            await handleNotification(
                content: response.notification.request.content,
                event: .clicked,
                openedApp: openedApp
            )
            
            completionHandler()

        }
        
    }
    
    private func handleNotification(content: UNNotificationContent, event: CourierTrackingEvent, openedApp: Bool = false) async {
        
        let message = content.userInfo
        
        do {
            if let trackingUrl = message["trackingUrl"] as? String {
                try await CourierClient.default.tracking.postTrackingUrl(
                    url: trackingUrl,
                    event: event
                )
            }
        } catch {
            await Courier.shared.client?.options.error(error.localizedDescription)
        }
        
        // Format the payload sent back to dart
        let pushNotification = Courier.formatPushNotification(content: content)
        
        let channel = CourierFlutterChannel.events.channel
        
        // Handle the event
        switch (event) {
            
        case .clicked:
            
            lastClickedPush = ClickedPush(payload: pushNotification, openedApp: openedApp)
            
            if let channel = channel {
                sendLastClickedPushNotification(on: channel)
            }
            
        case .delivered:
            
            channel?.invokeMethod("push.delivered", arguments: pushNotification)
            
        default:
            break
        }
        
    }
    
    // MARK: Token Management

    open override func application(_ application: UIApplication, didFailToRegisterForRemoteNotificationsWithError error: Error) {
        Task {
            await Courier.shared.client?.error("Unable to register for remote notifications: \(error.localizedDescription)")
        }
    }

    open override func application(_ application: UIApplication, didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data) {
        Task {
            do {
                try await Courier.shared.setAPNSToken(deviceToken)
            } catch {
                await Courier.shared.client?.error(String(describing: error))
            }
        }
    }
    
}

// The last clicked push, kept until Dart confirms its listeners got it
private final class ClickedPush {
    
    private static var lastId = 0
    
    let arguments: [AnyHashable : Any?]
    
    // How many more times Dart can confirm a new listener got it before it's dropped.
    // The click that opened the app gets one extra, for a screen that adds its listener later,
    // after sign in for example. Only one, so a listener that opens a screen that adds another
    // listener can't loop.
    var deliveriesLeft: Int
    
    init(payload: [AnyHashable : Any?], openedApp: Bool) {
        ClickedPush.lastId += 1
        
        // Dart removes the id before it calls the listeners
        var arguments = payload
        arguments["courier_click_id"] = ClickedPush.lastId
        self.arguments = arguments
        
        deliveriesLeft = openedApp ? 2 : 1
    }
    
}
