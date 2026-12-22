//
//  AppDelegate.swift
//  Adamant
//
//  Created by Anokhov Pavel on 05.01.2018.
//  Copyright © 2018 Adamant. All rights reserved.
//

import CommonKit
import CoreData
import Swinject
import UIKit

// MARK: - Constants
extension String.adamant {
    struct application {
        static let deviceTokenSendFailed = String.localized(
            "Application.deviceTokenErrorFormat",
            comment: "Application: Failed to send deviceToken to ANS error format. %@ for error description"
        )
    }
}

extension StoreKey {
    struct application {
        static let welcomeScreensIsShown = "app.welcomeScreensIsShown"
        static let eulaAccepted = "app.eulaAccepted"

        private init() {}
    }
}

extension AppDelegate {
    enum Constants {
        static let updateChatsInterval: TimeInterval = 10
    }
}

// MARK: - Application
@main
class AppDelegate: UIResponder, UIApplicationDelegate {
    weak var interface: MainInterface?
    var repeater: RepeaterService!
    var container: AppContainer!
    var screensFactory: ScreensFactory!

    // MARK: Dependencies
    var accountService: AccountService!
    var notificationService: NotificationsService!
    var dialogService: DialogService!
    var addressBookService: AddressBookService!
    var pushNotificationsTokenService: PushNotificationsTokenService!

    // MARK: - Lifecycle

    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        // MARK: 1. Initiating Swinject
        container = AppContainer()
        screensFactory = AdamantScreensFactory(assembler: container.assembler)
        accountService = container.resolve(AccountService.self)
        notificationService = container.resolve(NotificationsService.self)
        dialogService = container.resolve(DialogService.self)
        addressBookService = container.resolve(AddressBookService.self)
        pushNotificationsTokenService = container.resolve(PushNotificationsTokenService.self)

        // MARK: 1.1 Configure Firebase if needed

        container
            .resolve(CrashlyticsService.self)?
            .configureIfNeeded()

        // MARK: 2. Reachability & Autoupdate
        repeater = container.resolve(RepeaterService.self)

        // Configure reachability
        if let reachability = container.resolve(ReachabilityMonitor.self) {
            reachability.start()

            if reachability.connection {
                dialogService.dissmisNoConnectionNotification()
            } else {
                dialogService.showNoConnectionNotification()
                repeater.pauseAll()
            }

            NotificationCenter.default.addObserver(
                forName: Notification.Name.AdamantReachabilityMonitor.reachabilityChanged,
                object: reachability,
                queue: OperationQueue.main
            ) { [weak self] notification in
                MainActor.assumeIsolatedSafe {
                    guard let connection = notification.userInfo?[AdamantUserInfoKey.ReachabilityMonitor.connection] as? Bool,
                        let repeater = self?.repeater
                    else {
                        return
                    }

                    if connection {
                        self?.dialogService.dissmisNoConnectionNotification()
                        repeater.resumeAll()
                    } else {
                        self?.dialogService.showNoConnectionNotification()
                        repeater.pauseAll()
                    }
                }
            }
        }

        // Setup transactions statuses observing
        if let service = container.resolve(TransactionsStatusServiceComposeProtocol.self) {
            Task { await service.startObserving() }
        }

        // Setup transactions reply observing
        if let service = container.resolve(RichTransactionReplyService.self) {
            Task { await service.startObserving() }
        }

        // Setup transactions react observing
        if let service = container.resolve(RichTransactionReactService.self) {
            Task { await service.startObserving() }
        }

        // Register repeater services
        if let chatsProvider = container.resolve(ChatsProvider.self) {
            repeater.registerForegroundCall(
                label: "chatsProvider",
                interval: Constants.updateChatsInterval,
                queue: .global(qos: .utility),
                callback: {
                    Task {
                        await chatsProvider.update(notifyState: false)
                    }
                }
            )

        } else {
            dialogService.showError(withMessage: "Failed to register ChatsProvider autoupdate. Please, report a bug", supportEmail: true, error: nil)
        }

        if let transfersProvider = container.resolve(TransfersProvider.self) {
            repeater.registerForegroundCall(
                label: "transfersProvider",
                interval: 15,
                queue: .global(qos: .utility),
                callback: {
                    Task {
                        await transfersProvider.update()
                    }
                }
            )
        } else {
            dialogService.showError(withMessage: "Failed to register TransfersProvider autoupdate. Please, report a bug", supportEmail: true, error: nil)
        }
        
        // Setup wallet auto update
        if let service = container.resolve(WalletAutoUpdateService.self) {
            Task { await service.start()}
        }

        if let addressBookService = container.resolve(AddressBookService.self) {
            repeater.registerForegroundCall(
                label: "addressBookService",
                interval: 15,
                queue: .global(qos: .utility),
                callback: {
                    Task {
                        await addressBookService.update()
                    }
                }
            )
        } else {
            dialogService.showError(withMessage: "Failed to register AddressBookService autoupdate. Please, report a bug", supportEmail: true, error: nil)
        }

        if let currencyInfoService = container.resolve(InfoServiceProtocol.self) {
            currencyInfoService.update()  // Initial update
            repeater.registerForegroundCall(
                label: "currencyInfoService",
                interval: 60,
                queue: .global(qos: .utility)
            ) {
                Task {
                    await currencyInfoService.update()
                }
            }
        } else {
            dialogService.showError(withMessage: "Failed to register InfoServiceProtocol autoupdate. Please, report a bug", supportEmail: true, error: nil)
        }

        // MARK: 3. Welcome messages
        Task {
            for await notification in NotificationCenter.default.notifications(
                named: .AdamantChatsProvider.initiallySyncedChanged
            ) {
                await handleWelcomeMessages(notification: notification)
            }
        }

        // MARK: 4. Notifications
        pushNotificationsTokenService.sendTokenDeletionTransactions()
        UNUserNotificationCenter.current().delegate = self

        setupInitialUserDefaults()

        return true
    }

    // MARK: Timers

    func pauseUpdates() {
        repeater.pauseAll()
    }

    func resumeUpdates() {
        if accountService.account != nil {
            notificationService.removeAllDeliveredNotifications()
        }

        guard container.resolve(ReachabilityMonitor.self)?.connection == true
        else { return }

        repeater.resumeAll()
    }

    func saveAddressBook() {
        Task {
            await addressBookService.saveIfNeeded()
        }
    }

    func application(
        _: UIApplication,
        shouldAllowExtensionPointIdentifier extensionPointIdentifier: UIApplication.ExtensionPointIdentifier
    ) -> Bool {
        switch extensionPointIdentifier {
        case .keyboard:
            false
        default:
            true
        }
    }
}

// MARK: - Remote notifications
extension AppDelegate {
    func application(
        _ application: UIApplication,
        didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data
    ) {
        pushNotificationsTokenService.setToken(deviceToken)
    }

    func application(_ application: UIApplication, didFailToRegisterForRemoteNotificationsWithError error: Error) {
        if let service = container.resolve(DialogService.self) {
            service.showError(
                withMessage: String.localizedStringWithFormat(NotificationStrings.registrationRemotesFormat, error.localizedDescription),
                supportEmail: true,
                error: error
            )
        }
    }
}

extension AppDelegate: UNUserNotificationCenterDelegate {
    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        let completionHandler: @Sendable () -> Void = {
            [atomicCompletionHandler = Atomic(completionHandler)] in
            atomicCompletionHandler.isolated { $0() }
        }

        Task { @MainActor in
            let userInfo = response.notification.request.content.userInfo

            guard let transactionID = userInfo[AdamantNotificationUserInfoKeys.transactionId] as? String,
                let transactionRaw = userInfo[AdamantNotificationUserInfoKeys.transaction] as? String,
                let data = transactionRaw.data(using: .utf8),
                let trs = try? JSONDecoder().decode(Transaction.self, from: data)
            else {
                completionHandler()
                return
            }

            interface?.openChat(with: trs.senderId, messageId: transactionID)
            completionHandler()
        }
    }
}

// MARK: - Background Fetch
extension AppDelegate {
    func application(_ application: UIApplication, performFetchWithCompletionHandler completionHandler: @escaping (UIBackgroundFetchResult) -> Void) {
        guard let notificationsService = container.resolve(NotificationsService.self) else {
            UIApplication.shared.setMinimumBackgroundFetchInterval(UIApplication.backgroundFetchIntervalNever)
            completionHandler(.failed)
            return
        }

        notificationsService.startBackgroundBatchNotifications()

        Task {
            let results = await fetchBackgroundData(notificationsService: notificationsService)

            notificationsService.stopBackgroundBatchNotifications()

            for result in results {
                switch result {
                case .newData:
                    completionHandler(.newData)
                    return

                case .noData:
                    break

                case .failed:
                    completionHandler(.failed)
                    return
                }
            }

            completionHandler(.noData)
        }
    }

    func fetchBackgroundData(notificationsService: NotificationsService) async -> [FetchResult] {
        let services: [BackgroundFetchService] = [
            container.resolve(ChatsProvider.self) as! BackgroundFetchService,
            container.resolve(TransfersProvider.self) as! BackgroundFetchService
        ]

        return await withTaskGroup(of: FetchResult.self) { group in
            for case let service in services {
                group.addTask { @Sendable in
                    let result = await service.fetchBackgroundData(notificationsService: notificationsService)
                    return result
                }
            }

            var results: [FetchResult] = []

            for await result in group {
                results.append(result)
            }

            return results
        }
    }
}

// MARK: - Welcome messages
extension AppDelegate {
    @MainActor
    private func handleWelcomeMessages(notification: Notification) async {
        guard let synced = notification.userInfo?[AdamantUserInfoKey.ChatProvider.initiallySynced] as? Bool, synced else {
            return
        }

        guard let stack = container.resolve(CoreDataStack.self), let chatProvider = container.resolve(ChatsProvider.self) else {
            fatalError("Whoa...")
        }

        let request = NSFetchRequest<MessageTransaction>(entityName: MessageTransaction.entityName)

        let unread: Bool
        if let count = try? stack.container.viewContext.count(for: request), count > 0 {
            unread = false
        } else {
            unread = true
        }

        if let adelina = AdamantContacts.adelina.welcomeMessage {
            _ = try? await chatProvider.fakeReceived(
                message: adelina.message,
                senderId: AdamantContacts.adelina.address,
                date: .adamantNullDate,
                unread: false,
                silent: adelina.silentNotification,
                showsChatroom: true
            )
        }

        if let exchenge = AdamantContacts.adamantExchange.welcomeMessage {
            _ = try? await chatProvider.fakeReceived(
                message: exchenge.message,
                senderId: AdamantContacts.adamantExchange.address,
                date: .adamantNullDate,
                unread: false,
                silent: exchenge.silentNotification,
                showsChatroom: true
            )
        }

        if let betOnBitcoin = AdamantContacts.betOnBitcoin.welcomeMessage {
            _ = try? await chatProvider.fakeReceived(
                message: betOnBitcoin.message,
                senderId: AdamantContacts.betOnBitcoin.address,
                date: .adamantNullDate,
                unread: false,
                silent: betOnBitcoin.silentNotification,
                showsChatroom: false
            )
        }

        if let welcome = AdamantContacts.donate.welcomeMessage {
            _ = try? await chatProvider.fakeReceived(
                message: welcome.message,
                senderId: AdamantContacts.donate.address,
                date: .adamantNullDate,
                unread: false,
                silent: true,
                showsChatroom: true
            )
        }

        // TODO: Figireout why we cant use AdamantContacts.adamantWelcomeWallet.address for senderId (chat is not shown)
        if let welcome = AdamantContacts.adamantWelcomeWallet.welcomeMessage {
            _ = try? await chatProvider.fakeReceived(
                message: welcome.message,
                senderId: AdamantContacts.adamantWelcomeWallet.name,
                date: .adamantNullDate,
                unread: unread,
                silent: welcome.silentNotification,
                showsChatroom: true
            )
        }
    }
}

extension AppDelegate {
    fileprivate func setupInitialUserDefaults() {
        UserDefaultsManager.setInitialUserDefaults()
    }
}
