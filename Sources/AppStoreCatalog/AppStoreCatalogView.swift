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
    /// Products whose cells have been expanded to show all of their text.
    var expandedProducts = Set<Product.ID>()

    func toggleExpanded(_ product: Product) {
        if expandedProducts.contains(product.id) {
            expandedProducts.remove(product.id)
        } else {
            expandedProducts.insert(product.id)
        }
    }
}

/**
 A view that shows the contents of an ``AppStoreCatalog`` in a vertically scrolling grid, and lets the user tap one to open a corresponding App Store page using StoreKit.
 
 On narrow screens such as an iPhone, `AppStoreCatalogView` will show a single-column grid, but the view will adapt to show more columns on wider screens, or in a wider Mac window. It never shows more columns than the largest product group has products, and cells don't stretch beyond a comfortable width, so a small catalog stays compact and centered.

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
    /// The leading edge of the navigation bar's content (inside the safe area), in global coordinates.
    @State private var barLeadingEdge: CGFloat = 0
    /// The first group's title's leading edge, in global coordinates.
    @State private var firstTitleGlobalMinX: CGFloat?
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    /// Distance from the top of the navigation bar to the vertical center of its buttons.
    /// Bar buttons are drawn natively, so SwiftUI can't measure them; this is the center of
    /// the standard 44pt bar content height, which also holds for the taller iOS 26 bar.
    private static let barButtonCenterOffset: CGFloat = 22
    /// The close button's width; like its height, it can't be measured.
    private static let barButtonWidth: CGFloat = 44
    /// Space to leave between the close button and the first group's title.
    private static let closeButtonTitleSpacing: CGFloat = 8

    /// Since the first group's title shares a row with the close button, shift the title
    /// right if needed so the button doesn't cover it. Grids that are centered well away
    /// from the button aren't affected.
    private var firstTitleLeadingInset: CGFloat {
        guard enableCloseButton, let firstTitleGlobalMinX else { return 0 }
        // The bar insets its buttons by the standard layout margin for the size class.
        let barMargin: CGFloat = horizontalSizeClass == .regular ? 20 : 16
        let clearance = barLeadingEdge + barMargin + Self.barButtonWidth + Self.closeButtonTitleSpacing
        return max(0, clearance - firstTitleGlobalMinX)
    }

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
#if os(macOS)
    /// The height of all the groups, used so a short catalog doesn't get a needlessly tall sheet or window.
    @State private var contentHeight: CGFloat = 0

    /// Room for the group boxes' insets around the grid.
    private static let groupChromeWidth: CGFloat = 48
    private static let defaultIdealHeight: CGFloat = 700

    private var idealWidth: CGFloat {
        GridMetrics.idealGridWidth(maxItemsPerGroup: catalog.maxProductsPerGroup) + Self.groupChromeWidth
    }

    private var idealHeight: CGFloat {
        contentHeight > 0 ? min(contentHeight, Self.defaultIdealHeight) : Self.defaultIdealHeight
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
                .onGeometryChange(for: CGFloat.self) { proxy in
                    proxy.frame(in: .global).minX + proxy.safeAreaInsets.leading
                } action: { newValue in
                    barLeadingEdge = newValue
                }
#endif
            } else {
                catalogContent
            }
        }
#if os(macOS)
        // Mac windows and sheets size themselves to the content's ideal size, which for a
        // ScrollView is tiny. Instead, ideally fit the useful number of columns, and the
        // content's height up to a limit.
        .frame(minWidth: 360,
               idealWidth: idealWidth,
               minHeight: min(400, idealHeight),
               idealHeight: idealHeight)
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
                VStack {
                    ForEach (catalog.productGroups) { group in
                        productGroupView(for: group)
                    }
                }
#if os(macOS)
                .onGeometryChange(for: CGFloat.self) { proxy in
                    proxy.size.height
                } action: { newValue in
                    contentHeight = newValue
                }
#endif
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
        let titleLeadingInset = isFirst ? firstTitleLeadingInset : 0
        let onTitleGlobalMinXChange: ((CGFloat) -> Void)? = isFirst && enableCloseButton ? { firstTitleGlobalMinX = $0 } : nil
#else
        let onTitleFrameChange: ((CGRect) -> Void)? = nil
        let titleLeadingInset: CGFloat = 0
        let onTitleGlobalMinXChange: ((CGFloat) -> Void)? = nil
#endif
        return ProductGroupView(group: group,
                                maxItemsPerGroup: catalog.maxProductsPerGroup,
                                onTitleFrameChange: onTitleFrameChange,
                                titleLeadingInset: titleLeadingInset,
                                onTitleGlobalMinXChange: onTitleGlobalMinXChange)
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

// Previews. #Preview can't choose a device, so the iPhone and iPad previews use fixed layouts
// matching those devices' screen sizes, and render on any iOS canvas device. The Mac previews
// appear when the canvas targets My Mac. All the catalogs come from PreviewData.

#if DEBUG
#if os(iOS)
private enum PreviewSize {
    static let iPhonePortrait = (width: 393.0, height: 852.0)
    static let iPadPortrait = (width: 820.0, height: 1180.0)
}

#Preview("iPhone – Snapshot",
         traits: .fixedLayout(width: PreviewSize.iPhonePortrait.width, height: PreviewSize.iPhonePortrait.height)) {
    AppStoreCatalogView(catalog: PreviewData.snapshot)
}

#Preview("iPhone – Enriched",
         traits: .fixedLayout(width: PreviewSize.iPhonePortrait.width, height: PreviewSize.iPhonePortrait.height)) {
    AppStoreCatalogView(catalog: PreviewData.enriched)
}

#Preview("iPhone – Landscape Mixed",
         traits: .fixedLayout(width: PreviewSize.iPhonePortrait.height, height: PreviewSize.iPhonePortrait.width)) {
    AppStoreCatalogView(catalog: PreviewData.mixed)
}

#Preview("iPhone – Accessibility XXXL",
         traits: .fixedLayout(width: PreviewSize.iPhonePortrait.width, height: PreviewSize.iPhonePortrait.height)) {
    AppStoreCatalogView(catalog: PreviewData.enriched)
        .dynamicTypeSize(.accessibility3)
}

#Preview("iPhone – Dark Enriched",
         traits: .fixedLayout(width: PreviewSize.iPhonePortrait.width, height: PreviewSize.iPhonePortrait.height)) {
    AppStoreCatalogView(catalog: PreviewData.enriched)
        .preferredColorScheme(.dark)
}

#Preview("iPad – Landscape Snapshot",
         traits: .fixedLayout(width: PreviewSize.iPadPortrait.height, height: PreviewSize.iPadPortrait.width)) {
    AppStoreCatalogView(catalog: PreviewData.snapshot)
}

#Preview("iPad – Landscape Two Per Group",
         traits: .fixedLayout(width: PreviewSize.iPadPortrait.height, height: PreviewSize.iPadPortrait.width)) {
    AppStoreCatalogView(catalog: PreviewData.twoPerGroup)
}

#Preview("iPad – Landscape One Per Group",
         traits: .fixedLayout(width: PreviewSize.iPadPortrait.height, height: PreviewSize.iPadPortrait.width)) {
    AppStoreCatalogView(catalog: PreviewData.onePerGroup)
}

#Preview("iPad – Portrait Mixed",
         traits: .fixedLayout(width: PreviewSize.iPadPortrait.width, height: PreviewSize.iPadPortrait.height)) {
    AppStoreCatalogView(catalog: PreviewData.mixed)
}

#Preview("iPad – Close Button Enriched",
         traits: .fixedLayout(width: PreviewSize.iPadPortrait.height, height: PreviewSize.iPadPortrait.width)) {
    AppStoreCatalogView(catalog: PreviewData.enriched, enableCloseButton: true)
}

/// Live preview for trying the More/Less chevrons (each row animates to its tallest cell)
/// and the link buttons. Tapping a product reaches StoreKit, which fails in previews just
/// as it does in the Simulator.
#Preview("iPad – Interactive Mixed",
         traits: .fixedLayout(width: PreviewSize.iPadPortrait.height, height: PreviewSize.iPadPortrait.width)) {
    AppStoreCatalogView(catalog: PreviewData.mixed)
}
#endif

#if os(macOS)
// The fitted previews use the view's ideal size, which is what a window or a
// `.fitted` sheet starts at.
#Preview("Mac – Fitted Snapshot", traits: .sizeThatFitsLayout) {
    AppStoreCatalogView(catalog: PreviewData.snapshot)
        .fixedSize()
}

#Preview("Mac – Fitted Two Per Group", traits: .sizeThatFitsLayout) {
    AppStoreCatalogView(catalog: PreviewData.twoPerGroup)
        .fixedSize()
}

#Preview("Mac – Fitted One Per Group", traits: .sizeThatFitsLayout) {
    AppStoreCatalogView(catalog: PreviewData.onePerGroup)
        .fixedSize()
}

#Preview("Mac – Wide Window Enriched", traits: .fixedLayout(width: 1400, height: 800)) {
    AppStoreCatalogView(catalog: PreviewData.enriched)
}

#Preview("Mac – Narrow Window Mixed", traits: .fixedLayout(width: 500, height: 700)) {
    AppStoreCatalogView(catalog: PreviewData.mixed)
}

#Preview("Mac – Dark Close Button Mixed", traits: .fixedLayout(width: 1000, height: 700)) {
    AppStoreCatalogView(catalog: PreviewData.mixed, enableCloseButton: true)
        .preferredColorScheme(.dark)
}
#endif
#endif

