//
//  MainInterface.swift
//  Adamant
//
//  Copyright © 2026 Adamant. All rights reserved.
//

import Combine
import CommonKit
import UIKit

extension String.adamant {
    enum tabItems {
        static var account: String {
            String.localized("Tabs.Account", comment: "Main tab bar: Account page")
        }

        static var chats: String {
            String.localized("Tabs.Chats", comment: "Main tab bar: Chats page")
        }
    }
}

/// Screens of the main window: tabs, login and navigation from links and push notifications
@MainActor
final class MainInterface {
    private enum Tabs {
        case split(chats: UISplitViewController, account: UISplitViewController)
        case navigation(chats: UINavigationController, account: UINavigationController)

        var viewControllers: [UIViewController] {
            switch self {
            case .split(let chats, let account): [chats, account]
            case .navigation(let chats, let account): [chats, account]
            }
        }
    }

    let rootViewController = UITabBarController()

    private let screensFactory: ScreensFactory
    private let accountService: AccountService
    private let dialogService: DialogService
    private let chatListNavigation: UINavigationController
    private let accountNavigation: UINavigationController
    private let tabs: Tabs
    private var subscriptions = Set<AnyCancellable>()

    private var chatListViewController: ChatListViewController? {
        chatListNavigation.viewControllers.first as? ChatListViewController
    }

    init(
        screensFactory: ScreensFactory,
        accountService: AccountService,
        dialogService: DialogService
    ) {
        self.screensFactory = screensFactory
        self.accountService = accountService
        self.dialogService = dialogService

        chatListNavigation = UINavigationController(rootViewController: screensFactory.makeChatList())
        accountNavigation = UINavigationController(rootViewController: screensFactory.makeAccount())

        tabs =
            UIDevice.current.userInterfaceIdiom == .pad
            ? .split(
                chats: MainSplitViewController(storageKey: .leftSplitViewController),
                account: MainSplitViewController(storageKey: .rightSplitViewController)
            )
            : .navigation(chats: chatListNavigation, account: accountNavigation)

        setupAppearance()
        setupTabs()
        resetScreens()

        NotificationCenter.default
            .notifications(named: .AdamantAccountService.userLoggedOut)
            .sink { [weak self] _ in await self?.resetScreens() }
            .store(in: &subscriptions)
    }

    func presentLoginIfNeeded() {
        // The system may close the window of a running app and open it again later
        guard accountService.account == nil else { return }

        let login = screensFactory.makeLogin()
        let isWelcomeShown = UserDefaults.standard.bool(forKey: StoreKey.application.welcomeScreensIsShown)

        login.requestBiometryOnFirstTimeActive = isWelcomeShown
        login.modalPresentationStyle = .overFullScreen
        rootViewController.present(login, animated: false)

        guard !isWelcomeShown else { return }

        let welcome = screensFactory.makeOnboard()
        welcome.modalPresentationStyle = .overFullScreen
        login.present(welcome, animated: true)
        UserDefaults.standard.set(true, forKey: StoreKey.application.welcomeScreensIsShown)
    }
}

// MARK: - Setup

extension MainInterface {
    private func setupAppearance() {
        let tabBarAppearance = UITabBarAppearance()
        tabBarAppearance.configureWithDefaultBackground()
        UITabBar.appearance().standardAppearance = tabBarAppearance
        UITabBar.appearance().scrollEdgeAppearance = tabBarAppearance

        let navigationBarAppearance = UINavigationBarAppearance()
        navigationBarAppearance.configureWithDefaultBackground()
        UINavigationBar.appearance().standardAppearance = navigationBarAppearance
        UINavigationBar.appearance().scrollEdgeAppearance = navigationBarAppearance

        setupBackgroundOfFormRows()
    }

    private func setupTabs() {
        if #available(iOS 18.0, *) {
            rootViewController.mode = .tabSidebar
            rootViewController.traitOverrides.horizontalSizeClass = .unspecified
        }

        let items: [(title: String, image: String)] = [
            (.adamant.tabItems.chats, "chats_tab"),
            (.adamant.tabItems.account, "account-tab")
        ]

        for (viewController, item) in zip(tabs.viewControllers, items) {
            viewController.tabBarItem.title = item.title
            viewController.tabBarItem.image = .asset(named: item.image)
            viewController.tabBarItem.badgeColor = .adamant.primary
            viewController.tabBarItem.accessibilityIdentifier = item.image
        }

        rootViewController.view.backgroundColor = .adamant.backgroundColor
        rootViewController.setViewControllers(tabs.viewControllers, animated: false)
    }

    private func resetScreens() {
        switch tabs {
        case .split(let chats, let account):
            chats.viewControllers = [chatListNavigation, WelcomeViewController()]
            account.viewControllers = [accountNavigation, WelcomeViewController()]
        case .navigation(let chats, let account):
            chats.popToRootViewController(animated: false)
            account.popToRootViewController(animated: false)
        }
    }
}

// MARK: - Navigation

extension MainInterface {
    /// Opens the chat from a push notification
    func openChat(with address: String, messageId: String) {
        chatListViewController?.performOnMessagesLoaded { [weak self] in
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                self?.dialogService.dismissProgress()
                self?.showChat(with: address, messageId: messageId)
            }
        }
    }

    /// Opens a new chat from an ADAMANT link
    func open(url: URL) {
        guard
            let address = url.absoluteString.getAdamantAddress()
                ?? url.absoluteString.getLegacyAdamantAddress()
        else { return }

        chatListViewController?.performOnMessagesLoaded { [weak self] in
            DispatchQueue.main.asyncAfter(deadline: .now() + 1) {
                self?.showNewChat(with: address)
            }
        }
    }

    private func showChat(with address: String, messageId: String) {
        guard let chatListViewController else { return }

        let openedViewController =
            (chatListNavigation.viewControllers.last as? UINavigationController)?.viewControllers.first
            ?? chatListNavigation.viewControllers.last

        if let chat = openedViewController as? ChatViewController,
            chat.viewModel.chatroom?.partner?.address == address
        {
            chat.messagesCollectionView.scrollToBottom(animated: true)
            return
        }

        guard
            let chatroom = chatListViewController.chatsController?.fetchedObjects?.first(
                where: { $0.partner?.address == address }
            )
        else { return }

        chatListNavigation.popToRootViewController(animated: true)
        chatListNavigation.dismiss(animated: true)
        rootViewController.selectedIndex = .zero

        let chat = chatListViewController.chatViewController(
            for: chatroom,
            with: messageId,
            enterFromNotification: true
        )
        chat.hidesBottomBarWhenPushed = true

        if let split = chatListViewController.splitViewController {
            split.showDetailViewController(
                UINavigationController(rootViewController: chat),
                sender: chatListViewController
            )
        } else {
            chatListNavigation.pushViewController(chat, animated: true)
        }

        chatListViewController.selectChatroomRow(chatroom: chatroom)
    }

    private func showNewChat(with address: AdamantAddress) {
        guard let chatListViewController else { return }

        chatListNavigation.popToRootViewController(animated: false)
        chatListNavigation.dismiss(animated: false)
        rootViewController.selectedIndex = .zero

        let newChat = screensFactory.makeNewChat()
        newChat.delegate = chatListViewController

        if let split = chatListViewController.splitViewController {
            split.showDetailViewController(newChat, sender: chatListViewController)
        } else {
            chatListNavigation.pushViewController(newChat, animated: true)
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 1) {
            newChat.startNewChat(with: address.address, name: address.name, message: address.message)
        }
    }
}
