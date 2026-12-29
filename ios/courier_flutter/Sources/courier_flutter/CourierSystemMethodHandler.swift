//
//  CourierSystemMethodHandler.swift
//  courier_flutter
//

@preconcurrency import Courier_iOS
import Flutter
import UIKit

// Handles the courier_flutter_system channel: notification permission, app settings, the last
// clicked push and the foreground presentation options.
//
// The plugin registers it on the engine's messenger, so it works on both app lifecycles.
// CourierFlutterDelegate used to register it from its window in didFinishLaunching, and apps on
// the UIScene lifecycle have no app delegate window at launch, so the channel never existed there.
internal class CourierSystemMethodHandler: CourierFlutterMethodHandler, FlutterPlugin {
    
    static func getChannel(with registrar: FlutterPluginRegistrar) -> FlutterMethodChannel {
        return FlutterMethodChannel(
            name: CourierFlutterChannel.system.rawValue,
            binaryMessenger: registrar.messenger()
        )
    }
    
    static func register(with registrar: any FlutterPluginRegistrar) {
        registrar.addMethodCallDelegate(
            CourierSystemMethodHandler(messenger: registrar.messenger()),
            channel: CourierSystemMethodHandler.getChannel(with: registrar)
        )
    }
    
    // The events channel on the engine that called. CourierFlutterChannel.events.channel looks it up
    // from the key window, so it's nil while a window that isn't Flutter's is key.
    private let eventsChannel: FlutterMethodChannel
    
    init(messenger: FlutterBinaryMessenger) {
        eventsChannel = FlutterMethodChannel(
            name: CourierFlutterChannel.events.rawValue,
            binaryMessenger: messenger
        )
        super.init()
    }
    
    // CourierFlutterDelegate holds the clicked push and the foreground presentation options,
    // since it receives the notification callbacks. Nil when the app delegate doesn't subclass it.
    @MainActor private var delegate: CourierFlutterDelegate? {
        return UIApplication.shared.delegate as? CourierFlutterDelegate
    }
    
    public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        
        // Run on the main actor, like the other handlers. The app delegate is main thread only.
        Task { @MainActor in
            
            switch call.method {
            
            case "notifications.request_permission":
                
                Courier.requestNotificationPermission { status in
                    result(status.name)
                }
            
            case "notifications.get_permission_status":
                
                Courier.getNotificationPermissionStatus { status in
                    result(status.name)
                }
            
            case "app.open_settings":
                
                Courier.openSettingsForApp()
                result(nil)
            
            case "notifications.get_clicked_notification":
                
                // Without CourierFlutterDelegate no click was recorded, so there's nothing to send
                self.delegate?.sendLastClickedPushNotification(on: self.eventsChannel)
                result(nil)
            
            case "ios.set_foreground_presentation_options":
                
                guard let params = call.arguments as? Dictionary<String, Any>, let options = params["options"] as? [String] else {
                    result(nil)
                    return
                }
                
                // The options only apply through CourierFlutterDelegate, which answers willPresent
                guard let delegate = self.delegate else {
                    result(FlutterError(
                        code: "COURIER_IOS_SDK_ERROR",
                        message: "Foreground presentation options need your AppDelegate to subclass CourierFlutterDelegate.",
                        details: nil
                    ))
                    return
                }
                
                delegate.setForegroundPresentationOptions(options)
                result(options)
            
            default:
                
                result(FlutterMethodNotImplemented)
                
            }
            
        }
        
    }
    
}
