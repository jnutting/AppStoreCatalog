//
//  ProductGroupView.swift
//  AppStoreCatalog
//
//  Created by Jack Nutting on 2025-07-23.
//

import SwiftUI

#if canImport(UIKit)
let backgroundColor = Color(UIColor.systemBackground)
#elseif canImport(AppKit)
// windowBackgroundColor is nearly identical to a GroupBox's fill on macOS, so the cells
// wouldn't stand out; controlBackgroundColor is white (or dark gray in Dark Mode), like iOS.
let backgroundColor = Color(NSColor.controlBackgroundColor)
#endif

struct ProductGroupView: View {
    let group: ProductGroup
    /// The product count of the catalog's largest group, which limits the number of columns.
    /// Every group in a catalog should get the same value, so their columns line up. If `nil`,
    /// this group's own product count is used.
    var maxItemsPerGroup: Int? = nil
    /// Called with the frame of the title, relative to the top of this view.
    var onTitleFrameChange: ((CGRect) -> Void)? = nil
    /// Extra space before the title, e.g. to keep it clear of a close button in the same row.
    var titleLeadingInset: CGFloat = 0
    /// Called with the title's leading edge (before `titleLeadingInset`) in global coordinates.
    var onTitleGlobalMinXChange: ((CGFloat) -> Void)? = nil

    nonisolated private static let coordinateSpaceName = "ProductGroupView"

    var body: some View {
        GroupBox {
            // The title lines up with the grid's leading edge, and the two are centered
            // together when the grid is narrower than the group box.
            VStack(alignment: .leading) {
                Text(group.title)
                    .font(.title)
                    // Measured outside the inset, so the reported leading edge doesn't
                    // move when the inset changes.
                    .padding(.leading, titleLeadingInset)
                    .onGeometryChange(for: CGRect.self) { proxy in
                        proxy.frame(in: .named(Self.coordinateSpaceName))
                    } action: { newValue in
                        onTitleFrameChange?(newValue)
                    }
                    .onGeometryChange(for: CGFloat.self) { proxy in
                        proxy.frame(in: .global).minX
                    } action: { newValue in
                        onTitleGlobalMinXChange?(newValue)
                    }
                ProductGridLayout(maxItemsPerGroup: maxItemsPerGroup ?? group.products.count) {
                    ForEach(group.products) { product in
                        ProductView(product: product)
                            // Fill the row, so every cell in a row matches the tallest one.
                            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                            .background(backgroundColor)
                            .cornerRadius(16)
                    }
                }
            }
            .frame(maxWidth: .infinity)
        }
        .coordinateSpace(.named(Self.coordinateSpaceName))
    }
}

#if DEBUG
#Preview("Mixed group", traits: .fixedLayout(width: 1180, height: 820)) {
    ProductGroupView(group: PreviewData.mixed.productGroups[0])
        .environment(ViewModel())
}

#Preview("Mixed group, two expanded", traits: .fixedLayout(width: 1180, height: 820)) {
    let group = PreviewData.mixed.productGroups[0]
    ProductGroupView(group: group)
        .environment(PreviewData.viewModel(expanding: [group.products[0], group.products[2]]))
}

#Preview("Mixed group, dark", traits: .fixedLayout(width: 820, height: 1180)) {
    ProductGroupView(group: PreviewData.mixed.productGroups[1])
        .environment(ViewModel())
        .preferredColorScheme(.dark)
}
#endif
