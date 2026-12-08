//
//  AppStoreCatalogView.swift
//  AppStoreCatalog
//
//  Created by Jack Nutting on 2025-07-23.
//

import StoreKit
import SwiftUI

@Observable class ViewModel {
    var selectedProduct: Product? = nil
    var failedProducts = Set<Product>()
}

/**
 A view that shows the contents of an ``AppStoreCatalog`` in a vertically scrolling grid, and lets the user tap one to open a corresponding App Store page using StoreKit.
 
 On narrow screens such as an iPhone, `AppStoreCatalogView` will show a single-column grid, but the view will adapt to show more columns on wider screens, or in a wider Mac window.

 Depending on how this view is displayed in an app, it may or may not be desirable to have a close button to dismiss it. This can be enabled with the `enableCloseButton` parameter, which puts a close button in the toolbar. To provide that toolbar, the view wraps its content in a `NavigationStack`, so don't enable the close button when pushing this view onto an existing navigation stack (where the Back button serves that purpose anyway).

 If an optional ``ProductFailureHandler`` is passed to the initializer, it will be called if StoreKit can't successfully open a detail page for one of the identifiers in the given ``AppStoreCatalog``. You might use this to log an error remotely, in order to alert yourself to the problem.
 */
public struct AppStoreCatalogView: View {
    /// A closure or function that takes a string containing a product identifier and an `SKError` instance in case of StoreKit errors
    public typealias ProductFailureHandler = ((String, SKError) -> Void)
    
    let catalog: AppStoreCatalog
    let enableCloseButton: Bool
    let productFailureHandler: ProductFailureHandler?

    @State private var vm = ViewModel()
    @Environment(\.dismiss) var dismiss
#if os(iOS)
    /// The top safe-area inset outside the navigation bar (i.e. just the status bar).
    @State private var topInsetOutsideNavigationBar: CGFloat = 0
    /// The first group's title's frame, relative to the top of that group.
    @State private var firstTitleFrame: CGRect?
    /// The scroll view's height, used to size the fills beyond the first and last groups.
    @State private var scrollViewHeight: CGFloat = 0

    /// Distance from the top of the navigation bar to the vertical center of its buttons.
    /// Bar buttons are drawn natively, so SwiftUI can't measure them; this is the center of
    /// the standard 44pt bar content height, which also holds for the taller iOS 26 bar.
    private static let barButtonCenterOffset: CGFloat = 22

    /// How far down the scroll content starts. Normally that's just below the status bar,
    /// but if possible it's adjusted so the first group's title is vertically centered on
    /// the close button, making them look like a single row. The title text itself is
    /// never pushed up under the status bar, though the group's top edge may be.
    private var contentTopPadding: CGFloat {
        guard enableCloseButton else { return 0 }
        guard let firstTitleFrame else { return topInsetOutsideNavigationBar }
        let closeButtonMidY = topInsetOutsideNavigationBar + Self.barButtonCenterOffset
        let aligned = closeButtonMidY - firstTitleFrame.midY
        return max(topInsetOutsideNavigationBar - firstTitleFrame.minY, aligned)
    }
#endif

    /// AppStoreCatalog initializer
    /// - Parameters:
    ///   - catalog: A valid instance of ``AppStoreCatalog``
    ///   - enableCloseButton: Set this to `true` if the display should include a close button in the toolbar.
    ///   - productFailureHandler: An optional closure to call in case of an error occuring with StoreKit. This may be called multiple times; one time for each "cell" that generates an error when the user taps on it.
    public init(catalog: AppStoreCatalog,
                enableCloseButton: Bool = false,
                productFailureHandler: ProductFailureHandler? = nil) {
        self.catalog = catalog
        self.enableCloseButton = enableCloseButton
        self.productFailureHandler = productFailureHandler
    }

    public var body: some View {
        Group {
            if enableCloseButton {
                // A toolbar needs a navigation container to appear in, so provide one.
                NavigationStack {
                    catalogContent
                        .toolbar {
                            ToolbarItem(placement: .cancellationAction) {
                                closeButton
                            }
                        }
#if os(iOS)
                        .navigationBarTitleDisplayMode(.inline)
#endif
                }
#if os(iOS)
                .onGeometryChange(for: CGFloat.self) { proxy in
                    proxy.safeAreaInsets.top
                } action: { newValue in
                    topInsetOutsideNavigationBar = newValue
                }
#endif
            } else {
                catalogContent
            }
        }
#if os(macOS)
        // Mac windows and sheets size themselves to the content's ideal size, which for a
        // ScrollView is tiny. Give the view a reasonable minimum and ideal size instead.
        .frame(minWidth: 360, idealWidth: 960, minHeight: 400, idealHeight: 700)
        .macOSFittedSheetSizing()
#endif
    }

    @ViewBuilder private var closeButton: some View {
        Group {
            if #available(iOS 26.0, macOS 26.0, *) {
                Button(role: .close) {
                    dismiss()
                }
            } else {
                Button {
                    dismiss()
                } label: {
                    Label("Close", systemImage: "xmark")
                }
            }
        }
        .disabled(vm.selectedProduct != nil)
#if os(macOS)
        .keyboardShortcut(.cancelAction)
#endif
    }

    private var catalogContent: some View {
        ZStack {
            // The ScrollView must not be wrapped in a stack with anything below it, or it
            // can't extend under the bottom safe area (the home indicator), leaving a blank bar.
            ScrollView {
                ForEach (catalog.productGroups) { group in
                    productGroupView(for: group)
                }
            }
#if os(iOS)
            // The navigation bar holds nothing but the close button, so rather than
            // pushing all the content down below it, let the content start near the top
            // and scroll underneath the (transparent) bar.
            .safeAreaPadding(.top, contentTopPadding)
            // Measured inside ignoresSafeArea, so this is the scroll view's full height.
            .onGeometryChange(for: CGFloat.self) { proxy in
                proxy.size.height
            } action: { newValue in
                scrollViewHeight = newValue
            }
            .ignoresSafeArea(.container, edges: enableCloseButton ? .top : [])
#endif

            if let selectedProduct = vm.selectedProduct {
                StoreView(productIdentifier: selectedProduct.identifier) { error in
                    if let error {
                        productFailureHandler?(selectedProduct.identifier, error)
                        vm.failedProducts.insert(selectedProduct)
                    }
                    vm.selectedProduct = nil
                }
            }
        }
    }

    private func productGroupView(for group: ProductGroup) -> some View {
        let isFirst = group.id == catalog.productGroups.first?.id
        let isLast = group.id == catalog.productGroups.last?.id
#if os(iOS)
        let onTitleFrameChange: ((CGRect) -> Void)? = isFirst ? { firstTitleFrame = $0 } : nil
#else
        let onTitleFrameChange: ((CGRect) -> Void)? = nil
#endif
        return ProductGroupView(group: group, onTitleFrameChange: onTitleFrameChange)
            .environment(vm)
            .cornerRadius(16)
#if os(iOS)
            // Extend the GroupBox color above the first group and below the last one, filling
            // the space behind the status bar, below short content, and revealed by bouncing.
            // Each fill is a viewport tall, and overlaps the group by the corner radius so the
            // rounded corners at the edges don't show the background through.
            .background(alignment: .top) {
                if isFirst {
                    Color(UIColor.secondarySystemBackground)
                        .frame(height: scrollViewHeight)
                        .offset(y: 16 - scrollViewHeight)
                }
            }
            .background(alignment: .bottom) {
                if isLast {
                    Color(UIColor.secondarySystemBackground)
                        .frame(height: scrollViewHeight)
                        .offset(y: scrollViewHeight - 16)
                }
            }
#endif
    }
}

#if os(macOS)
private extension View {
    /// By default, macOS sheets use `.form` sizing, which fixes the width (at roughly
    /// 470 points) regardless of the content's ideal width, leaving room for only one
    /// column of products. Size the sheet to the content's ideal size instead. This has
    /// no effect when the view isn't presented in a sheet.
    @ViewBuilder func macOSFittedSheetSizing() -> some View {
        if #available(macOS 15.0, *) {
            presentationSizing(.fitted)
        } else {
            self
        }
    }
}
#endif

#Preview("Portrait Light") {
    let catalog = try! AppStoreCatalog(data: PreviewData.jsonData)
    AppStoreCatalogView(catalog: catalog)
        .environment(ViewModel())
        .preferredColorScheme(.light)
}

#Preview("Landscape Light", traits: .landscapeLeft) {
    let catalog = try! AppStoreCatalog(data: PreviewData.jsonData)
    AppStoreCatalogView(catalog: catalog)
        .environment(ViewModel())
        .preferredColorScheme(.light)
}

#Preview("Portrait Dark") {
    let catalog = try! AppStoreCatalog(data: PreviewData.jsonData)
    AppStoreCatalogView(catalog: catalog)
        .environment(ViewModel())
        .preferredColorScheme(.dark)
}

#Preview("Landscape Dark", traits: .landscapeLeft) {
    let catalog = try! AppStoreCatalog(data: PreviewData.jsonData)
    AppStoreCatalogView(catalog: catalog)
        .environment(ViewModel())
        .preferredColorScheme(.dark)
}

