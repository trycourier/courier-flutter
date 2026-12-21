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
    
    // MARK: Init
    
    override init() {
        super.init()
        
        // Set the api agent version
        Courier.agent = CourierAgent.flutterIOS("5.2.0")
        
        // Handle notification registration
        app.registerForRemoteNotifications()
        notificationCenter.delegate = self
        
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
        
        // It's already on its way to Dart. Send it again only if no listener takes it.
        if push.isSending {
            push.retryChannel = channel
            return
        }
        
        push.isSending = true
        push.retryChannel = nil
        
        // Dart replies true when a click listener got the push, or with an error when one threw.
        // Any other reply means no listener has it yet, so keep it for the next addPushListener.
        channel.invokeMethod("push.clicked", arguments: push.payload) { [weak self] reply in
            
            // A newer click replaces this one
            guard let self = self, self.lastClickedPush === push else {
                return
            }
            
            push.isSending = false
            
            if reply as? Bool == true || reply is FlutterError {
                self.lastClickedPush = nil
            } else if let retryChannel = push.retryChannel {
                self.sendLastClickedPushNotification(on: retryChannel)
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
        
        Task {
            
            await handleNotification(
                content: response.notification.request.content,
                event: .clicked
            )
            
            completionHandler()

        }
        
    }
    
    private func handleNotification(content: UNNotificationContent, event: CourierTrackingEvent) async {
        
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
            
            lastClickedPush = ClickedPush(payload: pushNotification)
            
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

// A clicked push that no Dart listener has handled yet
private final class ClickedPush {
    
    let payload: [AnyHashable : Any?]
    
    // True until Dart replies
    var isSending = false
    
    // Set when Dart asks for the clicked push while it's being sent
    var retryChannel: FlutterMethodChannel? = nil
    
    init(payload: [AnyHashable : Any?]) {
        self.payload = payload
    }
    
}
