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
#if canImport(UIKit)
        let params: [String: Any] = [SKStoreProductParameterITunesItemIdentifier: productIdentifier]
#else
        // The header documents this parameter as an NSNumber. UIKit accepts a string too,
        // but on macOS pass a number when the identifier is numeric, as documented.
        let identifierValue: Any = Int(productIdentifier).map { NSNumber(value: $0) } ?? productIdentifier
        let params: [String: Any] = [SKStoreProductParameterITunesItemIdentifier: identifierValue]
#endif

        storeController.loadProduct(withParameters: params) { success, error in
            guard !success || error != nil else {
#if !canImport(UIKit)
                Task { @MainActor in
                    self.makeStoreContentResizable()
                }
#endif
                return
            }

            // macOS reports failures in other domains (e.g. SKUIMacErrorDomain) rather than as
            // SKError, so wrap anything else in one; otherwise the failure would go unhandled,
            // leaving the store view in place and the catalog blocked behind it.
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
    /// The window showing the store page.
    private var storeWindow: NSWindow?

    /// Initial size of the store window. The store controller reports a zero size, and
    /// its page (with a sidebar) needs more room than a typical sheet.
    private static let defaultStoreWindowSize = NSSize(width: 1024, height: 768)

    override func viewDidAppear() {
        super.viewDidAppear()
        guard let storeController, storeWindow == nil else { return }

        // On macOS, the store page has no Done button of its own, so if it were presented as
        // a sheet there'd be no way to close it. Instead, show it in its own window, whose
        // close button (or Command-W) returns to the catalog. Show it right away: on macOS,
        // loadProduct doesn't actually start until the store controller's view is loaded.
        let window = NSWindow(contentViewController: storeController)
        window.styleMask = [.titled, .closable, .miniaturizable, .resizable]
        window.title = "App Store"
        window.isReleasedWhenClosed = false
        window.setContentSize(Self.defaultStoreWindowSize)
        makeStoreContentResizable()
        if let parentFrame = view.window?.frame {
            // Center it over the catalog.
            window.setFrameOrigin(NSPoint(x: parentFrame.midX - window.frame.width / 2,
                                          y: parentFrame.midY - window.frame.height / 2))
        } else {
            window.center()
        }
        NotificationCenter.default.addObserver(self,
                                               selector: #selector(storeWindowWillClose(_:)),
                                               name: NSWindow.willCloseNotification,
                                               object: window)
        storeWindow = window
        window.makeKeyAndOrderFront(nil)
    }

    /// The store page is drawn by a remote view (NSRemoteView) inside the store controller's
    /// view, with a fixed frame and no autoresizing, so it wouldn't follow the window when
    /// the user resizes it. Make it fill its superview and track its size.
    private func makeStoreContentResizable() {
        guard let contentView = storeController?.view else { return }
        for subview in contentView.subviews where subview.autoresizingMask != [.width, .height] {
            subview.frame = contentView.bounds
            subview.autoresizingMask = [.width, .height]
        }
    }

    override func viewDidDisappear() {
        super.viewDidDisappear()
        // Don't leave the store window behind if the catalog goes away while it's open.
        platformDismiss()
    }

    /// The user closed the store window, so they're done with the store page.
    @objc private func storeWindowWillClose(_ notification: Notification) {
        NotificationCenter.default.removeObserver(self, name: NSWindow.willCloseNotification, object: storeWindow)
        storeWindow = nil
        coordinator.storeWindowDidClose()
    }

    /// Closes the store window without reporting that the user finished, e.g. after a load failure.
    func platformDismiss() {
        guard let storeWindow else { return }
        NotificationCenter.default.removeObserver(self, name: NSWindow.willCloseNotification, object: storeWindow)
        self.storeWindow = nil
        storeWindow.close()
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
        // hosting StoreView takes care of it, but on macOS the page is in its own window.
        // Closing that window leads to storeWindowDidClose(), which calls the handler.
        // StoreKit calls its delegate on the main thread.
        let closedWindow = MainActor.assumeIsolated { () -> Bool in
            guard let window = viewController.view.window else { return false }
            window.close()
            return true
        }
        if closedWindow { return }
#endif
        storePresentationErrorHandler(nil)
    }

#if os(macOS)
    /// Called when the user closes the macOS store window, which is how they finish with it.
    func storeWindowDidClose() {
        storePresentationErrorHandler(nil)
    }
#endif

    func productViewControllerDidFail(_ viewController: SKStoreProductViewController, error: SKError) {
        storePresentationErrorHandler(error)
    }
}
