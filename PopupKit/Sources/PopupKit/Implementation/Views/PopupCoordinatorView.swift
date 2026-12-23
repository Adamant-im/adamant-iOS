//
//  PopupCoordinatorView.swift
//
//
//  Created by Andrey Golubenko on 06.12.2022.
//

import CommonKit
import SwiftUI

struct PopupCoordinatorView: View {
    @ObservedObject var model: PopupCoordinatorModel

    var body: some View {
        GeometryReader { geomerty in
            ZStack {
                if !(model.alert?.userInteractionEnabled ?? true) {
                    BlockingView()
                }

                makeNotificationView(geometry: geomerty)
                makeAlertView()
                makeAdvancedAlertView()
                makeToastView(safeAreaInsets: geomerty.safeAreaInsets)
            }
            .expanded()
            .ignoresSafeArea()
        }
    }
}

extension PopupCoordinatorView {
    fileprivate func makeNotificationView(geometry: GeometryProxy) -> some View {
        VStack {
            if let notificationModel = model.notification {
                NotificationPresenterView(
                    model: notificationModel,
                    safeAreaInsets: geometry.safeAreaInsets,
                    maxTextHeight: geometry.size.height * maxNotificationHeightRatio,
                    dismissAction: { [weak model] in
                        model?.notification = nil
                    }
                )
                .id(model.notification?.hashValue)
            }
            Spacer()
        }
        .animation(.easeInOut(duration: animationDuration), value: model.notification?.hashValue)
    }

    fileprivate func makeAlertView() -> some View {
        VStack {
            if let alertModel = model.alert, model.advancedAlert == nil {
                AlertView(model: alertModel)
                    .id(model.alert?.hashValue)
                    .transition(.scale)
            }
        }
        .animation(.easeInOut(duration: animationDuration), value: model.alert?.hashValue)
    }

    fileprivate func makeAdvancedAlertView() -> some View {
        VStack {
            if let advancedAlertModel = model.advancedAlert {
                AdvancedAlertView(model: advancedAlertModel)
                    .id(model.advancedAlert?.hashValue)
                    .transition(.scale)
            }
        }
        .animation(.easeInOut(duration: animationDuration), value: model.advancedAlert?.hashValue)
    }

    fileprivate func makeToastView(safeAreaInsets: EdgeInsets) -> some View {
        VStack {
            Spacer()
            if let message = model.toastMessage {
                ToastView(message: message)
                    .padding(.bottom, safeAreaInsets.bottom)
                    .id(model.toastMessage?.hashValue)
                    .transition(.move(edge: .bottom))
            }
        }
        .animation(.easeInOut(duration: animationDuration), value: model.toastMessage?.hashValue)
    }
}

private let animationDuration: TimeInterval = 0.2
private let maxNotificationHeightRatio: CGFloat = 0.6
