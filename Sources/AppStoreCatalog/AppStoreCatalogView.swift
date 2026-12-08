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
 
 On narrow screens such as an iPhone, `AppStoreCatalogView` will show a single-column grid, but the view will adapt to show more columns on wider screens.

 Depending on how this view is displayed in an app, it may or may not be desirable to have a floating close-button in the upper right corner to dismiss it. This can be enabled with the `enableCloseButton` parameter.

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

    /// AppStoreCatalog initializer
    /// - Parameters:
    ///   - catalog: A valid instance of ``AppStoreCatalog``
    ///   - enableCloseButton: Set this to `true` if the display should include a floating close-button.
    ///   - productFailureHandler: An optional closure to call in case of an error occuring with StoreKit. This may be called multiple times; one time for each "cell" that generates an error when the user taps on it.
    public init(catalog: AppStoreCatalog,
                enableCloseButton: Bool = false,
                productFailureHandler: ProductFailureHandler? = nil) {
        self.catalog = catalog
        self.enableCloseButton = enableCloseButton
        self.productFailureHandler = productFailureHandler
    }

    public var body: some View {
        let showCloseButton = vm.selectedProduct == nil
        
        ZStack {
            VStack {
                ScrollView {
                    ForEach (catalog.productGroups) { group in
                        ProductGroupView(group: group)
                            .environment(vm)
                            .cornerRadius(16)
                    }
                }
                Spacer()
            }

            if let selectedProduct = vm.selectedProduct {
                StoreView(productIdentifier: selectedProduct.identifier) { error in
                    if let error {
                        productFailureHandler?(selectedProduct.identifier, error)
                        vm.failedProducts.insert(selectedProduct)
                    }
                    vm.selectedProduct = nil
                }
            }
            
            if (enableCloseButton) {
                Button {
                    dismiss()
                } label: {
                    Image(systemName: "xmark.circle")
                        .imageScale(.large)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                .padding(8)
                .opacity(showCloseButton ? 1 : 0)
                .animation(.default, value: showCloseButton)
            }
        }
    }
}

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

