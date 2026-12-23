//
//  SceneDelegate.swift
//  Adamant
//
//  Copyright © 2026 Adamant. All rights reserved.
//

import UIKit

final class SceneDelegate: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?

    private var coverWindow: UIWindow?
    private var interface: MainInterface?

    private var appDelegate: AppDelegate? {
        UIApplication.shared.delegate as? AppDelegate
    }

    func scene(
        _ scene: UIScene,
        willConnectTo session: UISceneSession,
        options connectionOptions: UIScene.ConnectionOptions
    ) {
        guard let windowScene = scene as? UIWindowScene, let appDelegate else { return }

        let window = UIWindow(windowScene: windowScene)
        window.tintColor = .adamant.primary
        self.window = window

        let interface = MainInterface(
            screensFactory: appDelegate.screensFactory,
            accountService: appDelegate.accountService,
            dialogService: appDelegate.dialogService
        )
        self.interface = interface
        appDelegate.interface = interface

        window.rootViewController = interface.rootViewController
        window.makeKeyAndVisible()
        appDelegate.dialogService.setup(window: window)
        interface.presentLoginIfNeeded()

        openLinks(from: connectionOptions.urlContexts)
        connectionOptions.userActivities.forEach(openLink)
    }

    func sceneDidBecomeActive(_: UIScene) {
        appDelegate?.resumeUpdates()
    }

    func sceneWillResignActive(_: UIScene) {
        appDelegate?.pauseUpdates()
    }

    func sceneWillEnterForeground(_: UIScene) {
        coverWindow?.isHidden = true
        coverWindow = nil
    }

    func sceneDidEnterBackground(_ scene: UIScene) {
        appDelegate?.pauseUpdates()
        appDelegate?.saveAddressBook()
        coverContent(of: scene)
    }

    /// The system makes a screenshot for the app switcher and saves it. It must not contain chats and passphrases.
    private func coverContent(of scene: UIScene) {
        guard coverWindow == nil, let windowScene = scene as? UIWindowScene else { return }

        let window = UIWindow(windowScene: windowScene)
        window.windowLevel = .alert + 1
        window.rootViewController = UIStoryboard(name: "LaunchScreen", bundle: nil).instantiateInitialViewController()
        window.isHidden = false
        coverWindow = window
    }

    // MARK: - Links

    func scene(_: UIScene, openURLContexts contexts: Set<UIOpenURLContext>) {
        openLinks(from: contexts)
    }

    func scene(_: UIScene, continue userActivity: NSUserActivity) {
        openLink(from: userActivity)
    }

    private func openLinks(from contexts: Set<UIOpenURLContext>) {
        contexts.forEach { interface?.open(url: $0.url) }
    }

    private func openLink(from userActivity: NSUserActivity) {
        guard userActivity.activityType == NSUserActivityTypeBrowsingWeb,
            let url = userActivity.webpageURL
        else { return }

        interface?.open(url: url)
    }
}
