//
//  ProductView.swift
//  AppStoreCatalog
//
//  Created by Jack Nutting on 2025-07-23.
//

import SwiftUI

let errorFillColor = Color(red: 0.8, green: 0.1, blue: 0.1, opacity: 0.95)
let errorStrokeColor = Color.red
let errorStrokeStyle = StrokeStyle(
    lineWidth: 5,
    lineCap: .round,
    lineJoin: .miter,
    miterLimit: 0,
    dash: [5, 10],
    dashPhase: 0
)

struct ProductView: View {
    let product: Product
    let failedIconURL = Bundle.module.url(forResource: "failedIcon", withExtension: "png")!
    @Environment(ViewModel.self) var vm
    @Environment(\.dismiss) var dismiss

    var body: some View {
        let storeKitFailure = vm.failedProducts.contains(product)
        
        VStack {
            Text(product.name)
                .font(.headline)
            
            ZStack {
                HStack(spacing: 16) {
                    AsyncImage(url: product.imageURL) { phase in
                        if let image = phase.image {
                            image
                                .resizable()
                                .aspectRatio(contentMode: .fit)
                                .frame(width: 100, height: 100, alignment: .topLeading)
                        } else if phase.error != nil {
                            Image(packageResource: "failedIcon-noalpha", ofType: "png")
                                .resizable()
                                .aspectRatio(contentMode: .fit)
                                .frame(width: 100, height: 100, alignment: .topLeading)
                        } else { // placeholder during load
                            ProgressView().progressViewStyle(.circular)
                                .frame(width: 100, height: 100)
                        }
                    }
                    .cornerRadius(16)
                    
                    Text(product.details)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                
                // Only included on failure (rather than faded out with opacity), so the
                // error text isn't in the accessibility tree for VoiceOver to read otherwise.
                if storeKitFailure {
                    ZStack {
                        RoundedRectangle(cornerRadius: 16)
                            .fill(errorFillColor)
                            .stroke(
                                errorStrokeColor,
                                style: errorStrokeStyle
                            )

                        Text("No product with the identifier \"\(product.identifier)\" could be found on the App Store.")
                            .foregroundStyle(.white)
                            .font(.callout)
                            .padding(16)
                    }
                    .transition(.scale(scale: 1.2).combined(with: .opacity))
                }
            }
            .animation(.snappy, value: storeKitFailure)
            .frame(maxHeight: 120)
            
        }
        .padding(16)
        .onTapGesture {
            guard !vm.failedProducts.contains(product) else { return }

            vm.selectedProduct = product
        }
    }
}

#Preview("Light") {
    ProductView(product: PreviewData.product1)
        .environment(ViewModel())
        .preferredColorScheme(.light)
}
#Preview("Dark") {
    ProductView(product: PreviewData.product1)
        .environment(ViewModel())
        .preferredColorScheme(.dark)
}
