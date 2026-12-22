//
//  AdamantNotificationsService.swift
//  Adamant
//
//  Created by Anokhov Pavel on 09.03.2018.
//  Copyright © 2018 Adamant. All rights reserved.
//

import AVFoundation
import Combine
import CommonKit
@preconcurrency import CoreData
import Foundation
import UIKit
import UserNotifications

extension NotificationsMode {
    func toRaw() -> String {
        return String(self.rawValue)
    }

    init?(string: String) {
        guard let int = Int(string: string), let mode = NotificationsMode(rawValue: int) else {
            return nil
        }

        self = mode
    }
}

enum NotificationTarget: CaseIterable {
    case baseMessage
    case reaction

    var storeId: String {
        switch self {
        case .baseMessage:
            return StoreKey.notificationsService.notificationsSound
        case .reaction:
            return StoreKey.notificationsService.notificationsReactionSound
        }
    }
}

@MainActor
final class AdamantNotificationsService: NSObject, NotificationsService {
    // MARK: Dependencies
    private let SecureStore: SecureStore
    private let vibroService: VibroService
    weak var accountService: AccountService?
    weak var chatsProvider: ChatsProvider?

    // MARK: Properties
    private let defaultNotificationsSound: NotificationSound = .inputDefault
    private let defaultNotificationsReactionSound: NotificationSound = .none
    private let defaultInAppSound: Bool = false
    private let defaultInAppVibrate: Bool = true
    private let defaultInAppToasts: Bool = true

    private(set) var notificationsMode: NotificationsMode = .disabled
    private(set) var customBadgeNumber = 0
    private(set) var notificationsSound: NotificationSound = .inputDefault
    private(set) var notificationsReactionSound: NotificationSound = .none
    private(set) var inAppSound: Bool = false
    private(set) var inAppVibrate: Bool = true
    private(set) var inAppToasts: Bool = true

    private var isBackgroundSession = false
    private var backgroundNotifications = 0
    private var subscriptions = Set<AnyCancellable>()

    private var preservedBadgeNumber: Int?
    private var audioPlayer: AVAudioPlayer?
    private var unreadController: NSFetchedResultsController<ChatTransaction>?

    // MARK: Lifecycle
    init(
        SecureStore: SecureStore,
        vibroService: VibroService
    ) {
        self.SecureStore = SecureStore
        self.vibroService = vibroService
        super.init()

        NotificationCenter.default
            .notifications(named: .AdamantAccountService.userLoggedIn, object: nil)
            .sink { [weak self] _ in await self?.onUserLoggedIn() }
            .store(in: &subscriptions)

        NotificationCenter.default
            .notifications(named: .AdamantAccountService.userLoggedOut, object: nil)
            .sink { [weak self] _ in await self?.onUserLoggedOut() }
            .store(in: &subscriptions)
    }

    func setInAppSound(_ value: Bool) {
        setValue(for: StoreKey.notificationsService.inAppSounds, value: value)
        inAppSound = value
    }

    func setInAppVibrate(_ value: Bool) {
        setValue(for: StoreKey.notificationsService.inAppVibrate, value: value)
        inAppVibrate = value
    }

    func setInAppToasts(_ value: Bool) {
        setValue(for: StoreKey.notificationsService.inAppToasts, value: value)
        inAppToasts = value
    }
}

// MARK: - Notifications Sound {
extension AdamantNotificationsService {
    func setNotificationSound(
        _ sound: NotificationSound,
        for target: NotificationTarget
    ) {
        switch target {
        case .baseMessage:
            notificationsSound = sound
        case .reaction:
            notificationsReactionSound = sound
        }

        SecureStore.set(
            sound.fileName,
            for: target.storeId
        )

        NotificationCenter.default.post(
            name: .AdamantNotificationService.notificationsSoundChanged,
            object: self,
            userInfo: nil
        )
    }
}

// MARK: - Notifications mode {
extension AdamantNotificationsService {
    func setNotificationsMode(_ mode: NotificationsMode, completion: ((NotificationsServiceResult) -> Void)?) {
        switch mode {
        case .disabled:
            AdamantNotificationsService.configureUIApplicationFor(mode: mode)
            SecureStore.remove(StoreKey.notificationsService.notificationsMode)
            notificationsMode = mode

            NotificationCenter.default.post(
                name: Notification.Name.AdamantNotificationService.notificationsModeChanged,
                object: self,
                userInfo: [AdamantUserInfoKey.NotificationsService.newNotificationsMode: mode]
            )

            completion?(.success)
            return

        case .push:
            guard let account = accountService?.account, account.balance > AdamantApiService.KvsFee else {
                completion?(.failure(error: .notEnoughMoney))
                return
            }

            fallthrough

        case .backgroundFetch:
            guard accountService?.hasStayInAccount ?? false else {
                completion?(.failure(error: .notStayedLoggedIn))
                return
            }

            authorizeNotifications { [weak self] (success, error) in
                guard success else {
                    completion?(.failure(error: .denied(error: error)))
                    return
                }

                Task { @MainActor in
                    AdamantNotificationsService.configureUIApplicationFor(mode: mode)
                }

                self?.SecureStore.set(
                    mode.toRaw(),
                    for: StoreKey.notificationsService.notificationsMode
                )

                self?.notificationsMode = mode

                NotificationCenter.default.post(
                    name: .AdamantNotificationService.notificationsModeChanged,
                    object: self,
                    userInfo: [AdamantUserInfoKey.NotificationsService.newNotificationsMode: mode]
                )

                completion?(.success)
            }
        }
    }

    private func authorizeNotifications(completion: @escaping (Bool, Error?) -> Void) {
        UNUserNotificationCenter.current().getNotificationSettings { settings in
            switch settings.authorizationStatus {
            case .authorized, .ephemeral:
                completion(true, nil)

            case .denied, .provisional:
                completion(false, nil)

            case .notDetermined:
                UNUserNotificationCenter.current().requestAuthorization(
                    options: [.alert, .badge, .sound],
                    completionHandler: { (granted, error) in
                        completion(granted, error)
                    }
                )
            @unknown default:
                completion(false, nil)
            }
        }
    }

    private static func configureUIApplicationFor(mode: NotificationsMode) {
        switch mode {
        case .disabled:
            UIApplication.shared.unregisterForRemoteNotifications()
            UIApplication.shared.setMinimumBackgroundFetchInterval(UIApplication.backgroundFetchIntervalNever)

        case .backgroundFetch:
            UIApplication.shared.unregisterForRemoteNotifications()
            UIApplication.shared.setMinimumBackgroundFetchInterval(UIApplication.backgroundFetchIntervalMinimum)

        case .push:
            UIApplication.shared.registerForRemoteNotifications()
            UIApplication.shared.setMinimumBackgroundFetchInterval(UIApplication.backgroundFetchIntervalNever)
        }
    }
}

// MARK: - Posting & removing Notifications
extension AdamantNotificationsService {
    func showNotification(title: String, body: String, type: AdamantNotificationType) {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body

        if notificationsSound == .none {
            content.sound = nil
        } else {
            content.sound = UNNotificationSound(named: UNNotificationSoundName(notificationsSound.fileName))
        }

        if let number = type.badge {
            DispatchQueue.onMainThreadSyncSafe {
                content.badge = NSNumber(
                    value: isMacOS
                        ? getBadgeForLeftSplitViewController() ?? 0 : UIApplication.shared.applicationIconBadgeNumber + backgroundNotifications + number
                )
            }

            if isBackgroundSession {
                backgroundNotifications += number
            }
        }

        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 1, repeats: false)
        let request = UNNotificationRequest(identifier: type.identifier, content: content, trigger: trigger)

        UNUserNotificationCenter.current().add(request) { error in
            if let error = error {
                print(error)
            }
        }
    }

    func setBadge(number: Int?) {
        let appIconBadgeNumber: Int

        if let number = number {
            customBadgeNumber = number
            appIconBadgeNumber = number
            SecureStore.set(String(number), for: StoreKey.notificationsService.customBadgeNumber)
        } else {
            customBadgeNumber = 0
            appIconBadgeNumber = 0
            SecureStore.remove(StoreKey.notificationsService.customBadgeNumber)
        }

        DispatchQueue.onMainAsync { [weak self] in
            UIApplication.shared.applicationIconBadgeNumber = appIconBadgeNumber

            guard let self = self else { return }
            self.setBadgeForLeftSplitViewController(count: appIconBadgeNumber)
        }
    }

    func removeAllPendingNotificationRequests() {
        UNUserNotificationCenter.current().removeAllPendingNotificationRequests()
        UIApplication.shared.applicationIconBadgeNumber = customBadgeNumber
        setBadgeForLeftSplitViewController(count: customBadgeNumber)
    }

    func removeAllDeliveredNotifications() {
        UNUserNotificationCenter.current().removeAllDeliveredNotifications()
        UIApplication.shared.applicationIconBadgeNumber = customBadgeNumber
        setBadgeForLeftSplitViewController(count: customBadgeNumber)
    }

    func setValue(for key: String, value: Bool) {
        SecureStore.set(value, for: key)
    }

    private func setBadgeForLeftSplitViewController(count: Int) {
        if let window = UIApplication.shared
            .connectedScenes
            .compactMap({ $0 as? UIWindowScene })
            .first?
            .windows
            .first(where: \.isKeyWindow),
            let tabBar = window.rootViewController as? UITabBarController,
            let split = tabBar.viewControllers?.first(where: { $0 is UISplitViewController }) as? UISplitViewController
        {
            split.tabBarItem.badgeValue = count > 0 ? String(count) : nil
        }
    }

    private func getBadgeForLeftSplitViewController() -> Int? {
        if let window = UIApplication.shared
            .connectedScenes
            .compactMap({ $0 as? UIWindowScene })
            .first?
            .windows
            .first(where: \.isKeyWindow),
            let tabBar = window.rootViewController as? UITabBarController,
            let split = tabBar.viewControllers?.first(where: { $0 is UISplitViewController }) as? UISplitViewController
        {
            if let badgeValue = split.tabBarItem.badgeValue, let badge = Int(badgeValue) {
                return badge
            }
            return nil
        }
        return nil
    }
}

// MARK: - Background batch notifications
extension AdamantNotificationsService {
    func startBackgroundBatchNotifications() {
        isBackgroundSession = true
        backgroundNotifications = 0
    }

    func stopBackgroundBatchNotifications() {
        isBackgroundSession = false
        backgroundNotifications = 0
    }
}

extension AdamantNotificationsService {
    fileprivate func onUserLoggedIn() {
        UNUserNotificationCenter.current().removeAllDeliveredNotifications()
        UIApplication.shared.applicationIconBadgeNumber = 0
        setBadgeForLeftSplitViewController(count: 0)

        if let raw: String = SecureStore.get(StoreKey.notificationsService.notificationsMode),
            let mode = NotificationsMode(string: raw)
        {
            setNotificationsMode(mode, completion: nil)
        } else {
            setNotificationsMode(.disabled, completion: nil)
        }

        NotificationTarget.allCases.forEach { target in
            if let raw: String = SecureStore.get(target.storeId),
                let sound = NotificationSound(fileName: raw)
            {
                setNotificationSound(sound, for: target)
            }
        }

        inAppSound = SecureStore.get(StoreKey.notificationsService.inAppSounds) ?? defaultInAppSound
        inAppVibrate = SecureStore.get(StoreKey.notificationsService.inAppVibrate) ?? defaultInAppVibrate
        inAppToasts = SecureStore.get(StoreKey.notificationsService.inAppToasts) ?? defaultInAppToasts

        preservedBadgeNumber = nil

        Task {
            await setupUnreadController()
        }
    }

    fileprivate func onUserLoggedOut() {
        setNotificationsMode(.disabled, completion: nil)
        setNotificationSound(defaultNotificationsSound, for: .baseMessage)
        setNotificationSound(defaultNotificationsReactionSound, for: .reaction)
        SecureStore.remove(StoreKey.notificationsService.notificationsMode)
        SecureStore.remove(StoreKey.notificationsService.notificationsSound)
        SecureStore.remove(StoreKey.notificationsService.notificationsReactionSound)
        SecureStore.remove(StoreKey.notificationsService.inAppSounds)
        SecureStore.remove(StoreKey.notificationsService.inAppVibrate)
        SecureStore.remove(StoreKey.notificationsService.inAppToasts)
        preservedBadgeNumber = nil

        resetUnreadController()
    }

    fileprivate func setupUnreadController() async {
        unreadController = await chatsProvider?.getUnreadMessagesController()
        unreadController?.delegate = self
        try? unreadController?.performFetch()
    }

    fileprivate func resetUnreadController() {
        unreadController = nil
        unreadController?.delegate = nil
    }

    fileprivate func playSound(by fileName: String) {
        guard let url = Bundle.main.url(forResource: fileName.replacingOccurrences(of: ".mp3", with: ""), withExtension: "mp3") else {
            return
        }

        try? AVAudioSession.sharedInstance().setCategory(.soloAmbient)
        try? AVAudioSession.sharedInstance().setActive(true)
        audioPlayer = try? AVAudioPlayer(contentsOf: url, fileTypeHint: AVFileType.mp3.rawValue)
        audioPlayer?.volume = 1.0
        audioPlayer?.play()
    }
}

extension AdamantNotificationsService: NSFetchedResultsControllerDelegate {
    nonisolated func controller(
        _ controller: NSFetchedResultsController<NSFetchRequestResult>,
        didChange anObject: Any,
        at indexPath: IndexPath?,
        for type: NSFetchedResultsChangeType,
        newIndexPath: IndexPath?
    ) {
        Task { @MainActor in
            guard
                let transaction = anObject as? ChatTransaction,
                type == .insert
            else { return }

            if inAppVibrate {
                vibroService.applyVibration(.medium)
            }

            if inAppSound {
                switch transaction {
                case let tx as RichMessageTransaction where tx.additionalType == .reaction:
                    playSound(by: notificationsReactionSound.fileName)
                default:
                    playSound(by: notificationsSound.fileName)
                }
            }
        }
    }
}
