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
let backgroundColor = Color(NSColor.windowBackgroundColor)
#endif

struct ProductGroupView: View {
    let group: ProductGroup
    
    var body: some View {
        GroupBox {
            Text(group.title)
                .font(.title)
            LazyVGrid(columns: [.init(.adaptive(minimum: 300, maximum: 600), spacing: 8)],
                      spacing: 8) {
                ForEach(group.products) { product in
                    ProductView(product: product)
                        .background(backgroundColor)
                        .cornerRadius(16)
                }
            }
        }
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
