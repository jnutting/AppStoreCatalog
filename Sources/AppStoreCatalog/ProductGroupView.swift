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
    /// Called with the frame of the title, relative to the top of this view.
    var onTitleFrameChange: ((CGRect) -> Void)? = nil

    nonisolated private static let coordinateSpaceName = "ProductGroupView"

    var body: some View {
        GroupBox {
            Text(group.title)
                .font(.title)
                .onGeometryChange(for: CGRect.self) { proxy in
                    proxy.frame(in: .named(Self.coordinateSpaceName))
                } action: { newValue in
                    onTitleFrameChange?(newValue)
                }
            LazyVGrid(columns: [.init(.adaptive(minimum: 300, maximum: 600), spacing: 8)],
                      spacing: 8) {
                ForEach(group.products) { product in
                    ProductView(product: product)
                        .background(backgroundColor)
                        .cornerRadius(16)
                }
            }
        }
        .coordinateSpace(.named(Self.coordinateSpaceName))
    }
}

#Preview("Portrait Light") {
    ProductGroupView(group: PreviewData.productGroup)
        .environment(ViewModel())
        .preferredColorScheme(.light)
}
#Preview("Landscape Light", traits: .landscapeLeft) {
    ProductGroupView(group: PreviewData.productGroup)
        .environment(ViewModel())
        .preferredColorScheme(.light)
}
#Preview("Portrait Dark") {
    ProductGroupView(group: PreviewData.productGroup)
        .environment(ViewModel())
        .preferredColorScheme(.dark)
}
#Preview("Landscape Dark", traits: .landscapeLeft) {
    ProductGroupView(group: PreviewData.productGroup)
        .environment(ViewModel())
        .preferredColorScheme(.dark)
}
