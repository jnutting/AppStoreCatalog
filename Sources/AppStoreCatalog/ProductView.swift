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

/// One product's cell. The icon sits in the upper left corner, with an optional link button
/// in the upper right, and the name and details flow around both. Long text starts collapsed
/// to about the icon's height, with a chevron button to expand and collapse it.
struct ProductView: View {
    let product: Product
    @Environment(ViewModel.self) private var vm
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.openURL) private var openURL

    /// The link button's size, which grows along with the text.
    @ScaledMetric(relativeTo: .body) private var linkButtonSize: CGFloat = 26
    /// The width of the text area, needed to find out whether the text gets truncated.
    @State private var textWidth: CGFloat = 0

    static let iconSize: CGFloat = 100
    /// Space between the icon and the text flowing beside and below it.
    private static let iconGutter: CGFloat = 12
    /// Space between the link button and the text flowing beside and below it.
    private static let linkGutter: CGFloat = 6

    var body: some View {
        let storeKitFailure = vm.failedProducts.contains(product)
        let isExpanded = vm.expandedProducts.contains(product.id)
        let content = textContent
        let metrics = textWidth > 0
            ? content.metrics(width: textWidth, collapsedHeightLimit: Self.iconSize)
            : nil
        let canExpand = metrics?.isTruncatedWhenCollapsed ?? false
        let maximumLines = canExpand && !isExpanded ? (metrics?.collapsedLineCount ?? 0) : 0

        VStack(alignment: .trailing, spacing: 4) {
            ZStack(alignment: .topLeading) {
                FlowingTextView(content: content, maximumLines: maximumLines)
                    .onGeometryChange(for: CGFloat.self) { proxy in
                        proxy.size.width
                    } action: { newValue in
                        textWidth = newValue
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(Text(product.name))
                    .accessibilityValue(Text(product.details))
                    .accessibilityAddTraits(.isButton)
                    .accessibilityAction { selectProduct() }

                icon

                if let externalURL = product.externalURL {
                    linkButton(for: externalURL)
                        .frame(maxWidth: .infinity, alignment: .trailing)
                }
            }

            if canExpand {
                expandButton(isExpanded: isExpanded)
            }
        }
        // Only included on failure (rather than faded out with opacity), so the error
        // text isn't in the accessibility tree for VoiceOver to read otherwise.
        .overlay {
            if storeKitFailure {
                failureOverlay
                    .transition(.scale(scale: 1.2).combined(with: .opacity))
            }
        }
        .animation(.snappy, value: storeKitFailure)
        .padding(16)
        .contentShape(Rectangle())
        .onTapGesture {
            selectProduct()
        }
    }

    private func selectProduct() {
        guard !vm.failedProducts.contains(product) else { return }
        vm.selectedProduct = product
    }

    /// The name and details, with room left at the top corners for the icon and link button.
    private var textContent: FlowingTextContent {
        let iconExclusion = CGSize(width: Self.iconSize + Self.iconGutter,
                                   height: Self.iconSize + Self.iconGutter / 2)
        let linkExclusion = product.externalURL == nil
            ? CGSize.zero
            : CGSize(width: linkButtonSize + Self.linkGutter, height: linkButtonSize + Self.linkGutter / 2)
        return FlowingTextContent(
            text: Self.flowingText(name: product.name, details: product.details, dynamicTypeSize: dynamicTypeSize),
            leadingExclusion: iconExclusion,
            trailingExclusion: linkExclusion
        )
    }

    /// The name, as a headline, followed by the details in body text.
    static func flowingText(name: String, details: String, dynamicTypeSize: DynamicTypeSize) -> NSAttributedString {
        let nameStyle = NSMutableParagraphStyle()
        nameStyle.paragraphSpacing = 2
        let text = NSMutableAttributedString(string: name + "\n", attributes: [
            .font: PlatformFont.preferredFont(for: .headline, dynamicTypeSize: dynamicTypeSize),
            .foregroundColor: PlatformColor.flowingTextColor,
            .paragraphStyle: nameStyle,
        ])
        text.append(NSAttributedString(string: details, attributes: [
            .font: PlatformFont.preferredFont(for: .body, dynamicTypeSize: dynamicTypeSize),
            .foregroundColor: PlatformColor.flowingTextColor,
        ]))
        return text
    }

    private var icon: some View {
        AsyncImage(url: product.imageURL) { phase in
            if let image = phase.image {
                image
                    .resizable()
                    .aspectRatio(contentMode: .fit)
            } else if phase.error != nil {
                Image(packageResource: "failedIcon-noalpha", ofType: "png")
                    .resizable()
                    .aspectRatio(contentMode: .fit)
            } else { // placeholder during load
                ProgressView().progressViewStyle(.circular)
            }
        }
        .frame(width: Self.iconSize, height: Self.iconSize, alignment: .topLeading)
        .cornerRadius(16)
        .accessibilityHidden(true)
    }

    private func linkButton(for url: URL) -> some View {
        Button {
            openURL(url)
        } label: {
            Image(systemName: "arrow.up.forward.square")
                .resizable()
                .scaledToFit()
                .frame(width: linkButtonSize, height: linkButtonSize)
                .foregroundStyle(.tint)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("Website for \(product.name)"))
        .help(url.absoluteString)
    }

    private func expandButton(isExpanded: Bool) -> some View {
        Button {
            withAnimation(.snappy) {
                vm.toggleExpanded(product)
            }
        } label: {
            Image(systemName: "chevron.down")
                .font(.body.weight(.semibold))
                .rotationEffect(.degrees(isExpanded ? 180 : 0))
                .frame(minWidth: 44, minHeight: 24)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .foregroundStyle(.secondary)
        .accessibilityLabel(Text(isExpanded ? "Show less" : "Show more"))
    }

    private var failureOverlay: some View {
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
    }
}

#if DEBUG
/// A single cell as it appears in the grid, at a typical cell width.
///
/// The cell is pinned to the top of a scroll view in a fixed-size preview, so expanding it
/// grows it downward (scrolling if it's taller than the preview). With a fitted preview
/// layout, the window would keep its starting size and clip the expanded cell at both ends.
private struct CellPreview: View {
    let product: Product
    var viewModel = ViewModel()

    var body: some View {
        ScrollView {
            ProductView(product: product)
                .background(backgroundColor)
                .cornerRadius(16)
                .frame(width: 360)
                .padding()
        }
        .environment(viewModel)
    }
}

private extension PreviewTrait where T == Preview.ViewTraits {
    /// Room for a 360-point cell plus padding, and for most cells when expanded.
    static var cellPreviewLayout: Self { .fixedLayout(width: 400, height: 640) }
}

#Preview("Short, no link", traits: .cellPreviewLayout) {
    CellPreview(product: PreviewData.shortNoLink)
}

#Preview("Short, link", traits: .cellPreviewLayout) {
    CellPreview(product: PreviewData.shortWithLink)
}

#Preview("Long, link, collapsed", traits: .cellPreviewLayout) {
    CellPreview(product: PreviewData.longWithLink)
}

#Preview("Long, link, expanded", traits: .cellPreviewLayout) {
    CellPreview(product: PreviewData.longWithLink,
                viewModel: PreviewData.viewModel(expanding: [PreviewData.longWithLink]))
}

#Preview("Long, no link, collapsed", traits: .cellPreviewLayout) {
    CellPreview(product: PreviewData.longNoLink)
}

// macOS has no Dynamic Type (the size "does not affect the text size" there), so these
// would look the same as the standard-size previews on the Mac.
#if os(iOS)
#Preview("Accessibility XXXL, collapsed", traits: .cellPreviewLayout) {
    CellPreview(product: PreviewData.longWithLink)
        .dynamicTypeSize(.accessibility3)
}

#Preview("Accessibility XXXL, expanded", traits: .cellPreviewLayout) {
    CellPreview(product: PreviewData.longWithLink,
                viewModel: PreviewData.viewModel(expanding: [PreviewData.longWithLink]))
        .dynamicTypeSize(.accessibility3)
}
#endif

#Preview("Failed", traits: .cellPreviewLayout) {
    CellPreview(product: PreviewData.shortWithLink,
                viewModel: PreviewData.viewModel(failing: [PreviewData.shortWithLink]))
}

#Preview("Dark, long, link", traits: .cellPreviewLayout) {
    CellPreview(product: PreviewData.longWithLink)
        .preferredColorScheme(.dark)
}
#endif
