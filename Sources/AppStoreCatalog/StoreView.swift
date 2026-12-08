//
//  StoreView.swift
//  AppStoreCatalog
//
//  Created by Jack Nutting on 2025-07-31.
//

import StoreKit
import SwiftUI

#if canImport(UIKit)
typealias PlatformViewController = UIViewController
typealias PlatformViewControllerRepresentable = UIViewControllerRepresentable
#elseif canImport(AppKit)
typealias PlatformViewController = NSViewController
typealias PlatformViewControllerRepresentable = NSViewControllerRepresentable
#endif

struct StoreView: PlatformViewControllerRepresentable {
    /// Identifier for an App Store product
    let productIdentifier: String
    /// Error handler. It is called with a nil if StoreKit successfully presents a product page, or with a non-nil `SKError` if it fails to do so (e.g. due to an invalid identifier)
    var storePresentationResultHandler: StorePresentationErrorHandler
    
#if canImport(UIKit)
    func makeUIViewController(context: Context) -> StoreViewController {
        return StoreViewController(productIdentifier: productIdentifier, coordinator: context.coordinator)
    }
    
    func updateUIViewController(_ uiViewController: StoreViewController, context: Context) {
    }
#elseif canImport(AppKit)
    func makeNSViewController(context: Context) -> StoreViewController {
        return StoreViewController(productIdentifier: productIdentifier, coordinator: context.coordinator)
    }

    func updateNSViewController(_ nsViewController: StoreViewController, context: Context) {
    }
#endif
    
    public func makeCoordinator() -> StoreViewCoordinator {
        .init(storePresentationResultHandler: storePresentationResultHandler)
    }
}

class StoreViewController: PlatformViewController {
    private let productIdentifier: String
    private let coordinator: StoreViewCoordinator
    private var storeController: SKStoreProductViewController?
    
    init(productIdentifier: String, coordinator: StoreViewCoordinator) {
        self.productIdentifier = productIdentifier
        self.coordinator = coordinator
        
        super.init(nibName: nil, bundle: nil)
    }
    
    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
    
    override func viewDidLoad() {
        super.viewDidLoad()
        
        let storeController = SKStoreProductViewController()
        self.storeController = storeController
        
        storeController.delegate = coordinator
        let params = [SKStoreProductParameterITunesItemIdentifier: productIdentifier]

        storeController.loadProduct(withParameters: params) { success, error in
            guard !success || error != nil else { return }

            // macOS reports failures in other domains (e.g. SKUIMacErrorDomain) rather than as
            // SKError, so wrap anything else in one; otherwise the failure would go unhandled,
            // leaving the empty store sheet up and the catalog blocked behind it.
            let skError = (error as? SKError)
                ?? SKError(.unknown, userInfo: error.map { [NSUnderlyingErrorKey: $0] } ?? [:])
            Task { @MainActor in
                self.platformDismiss()
                // Make sure a load that fails before viewDidAppear doesn't get presented later.
                self.storeController = nil
                self.coordinator.productViewControllerDidFail(storeController, error: skError)
            }
        }
    }
   
#if canImport(UIKit)
    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        guard let storeController = storeController else { return }
        present(storeController, animated: true)
    }
    
    func platformDismiss() {
        self.dismiss(animated: true)
    }
#elseif canImport(AppKit)
    override func viewDidAppear() {
        super.viewDidAppear()
        guard let storeController = storeController else { return }
        presentAsSheet(storeController)
    }
    
    func platformDismiss() {
        // Unlike UIKit's dismiss(animated:), AppKit's dismiss(_:) dismisses the controller
        // that's passed in, so it has to be the presented store controller, not self.
        guard let storeController,
              presentedViewControllers?.contains(storeController) == true else { return }
        dismiss(storeController)
    }
#endif
}

typealias StorePresentationErrorHandler = ((SKError?) -> Void)

class StoreViewCoordinator: NSObject, SKStoreProductViewControllerDelegate {
    private let storePresentationErrorHandler: StorePresentationErrorHandler
    
    init(storePresentationResultHandler: @escaping StorePresentationErrorHandler) {
        self.storePresentationErrorHandler = storePresentationResultHandler
    }
    
    func productViewControllerDidFinish(_ viewController: SKStoreProductViewController) {
#if os(macOS)
        // The delegate is responsible for dismissing the store page. On iOS, removing the
        // hosting StoreView takes care of it, but an AppKit sheet must be dismissed explicitly.
        viewController.presentingViewController?.dismiss(viewController)
#endif
        storePresentationErrorHandler(nil)
    }

    func productViewControllerDidFail(_ viewController: SKStoreProductViewController, error: SKError) {
        storePresentationErrorHandler(error)
    }
}
