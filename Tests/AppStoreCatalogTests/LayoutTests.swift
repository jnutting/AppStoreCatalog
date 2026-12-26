import Foundation
import SwiftUI
import Testing
@testable import AppStoreCatalog

@Suite
struct GridMetricsTests {
    @Test func narrowWidthShowsOneColumn() {
        #expect(GridMetrics.columnCount(availableWidth: 393, maxItemsPerGroup: 4) == 1)
    }

    @Test func columnsAreCappedByLargestGroup() {
        #expect(GridMetrics.columnCount(availableWidth: 1400, maxItemsPerGroup: 2) == 2)
        #expect(GridMetrics.columnCount(availableWidth: 1400, maxItemsPerGroup: 1) == 1)
    }

    @Test func columnsAreCappedAtMaximum() {
        #expect(GridMetrics.columnCount(availableWidth: 3000, maxItemsPerGroup: 10) == GridMetrics.maxColumns)
    }

    @Test func columnsAreLimitedByAvailableWidth() {
        // Two minimum-width cells plus spacing fit, three don't.
        let twoColumns = 2 * GridMetrics.minCellWidth + GridMetrics.spacing
        #expect(GridMetrics.columnCount(availableWidth: twoColumns, maxItemsPerGroup: 4) == 2)
        #expect(GridMetrics.columnCount(availableWidth: twoColumns - 1, maxItemsPerGroup: 4) == 1)
    }

    @Test func fewColumnsArePulledInRatherThanStretched() {
        let width = GridMetrics.gridWidth(availableWidth: 1400, maxItemsPerGroup: 2)
        #expect(width == 2 * GridMetrics.maxCellWidth + GridMetrics.spacing)
    }

    @Test(arguments: [200.0, 393.0, 700.0, 1024.0, 1400.0])
    func gridNeverExceedsAvailableWidth(availableWidth: CGFloat) {
        for maxItems in 1...5 {
            #expect(GridMetrics.gridWidth(availableWidth: availableWidth, maxItemsPerGroup: maxItems) <= availableWidth)
        }
    }

    @Test func idealWidthFitsUsefulColumns() {
        #expect(GridMetrics.idealGridWidth(maxItemsPerGroup: 1) == GridMetrics.maxCellWidth)
        #expect(GridMetrics.idealGridWidth(maxItemsPerGroup: 8)
                == 3 * GridMetrics.maxCellWidth + 2 * GridMetrics.spacing)
    }
}

@Suite
struct ExternalURLTests {
    private func decodeProduct(externalUrlField: String) throws -> Product {
        let json = """
        { "name" : "Goldy", "details" : "A private web browser.", "identifier" : "417317449",
          "imageURL" : "https://rebisoft.com/_Media/Goldy-icon-360.png" \(externalUrlField) }
        """
        return try JSONDecoder().decode(Product.self, from: Data(json.utf8))
    }

    @Test func externalUrlDecodes() throws {
        let product = try decodeProduct(externalUrlField: #", "externalUrl" : "https://rebisoft.com/software/goldy.html""#)
        #expect(product.externalURL == URL(string: "https://rebisoft.com/software/goldy.html"))
    }

    @Test func missingExternalUrlIsNil() throws {
        #expect(try decodeProduct(externalUrlField: "").externalURL == nil)
        #expect(PreviewData.product(PreviewData.ID.textShooter, link: true).externalURL == nil)
    }

    @Test func emptyOrWrongTypeExternalUrlIsIgnored() throws {
        #expect(try decodeProduct(externalUrlField: #", "externalUrl" : """#).externalURL == nil)
        #expect(try decodeProduct(externalUrlField: #", "externalUrl" : 42"#).externalURL == nil)
    }

    @Test func derivedCatalogsHaveExpectedShapes() {
        #expect(PreviewData.snapshot.maxProductsPerGroup == 4)
        #expect(PreviewData.twoPerGroup.maxProductsPerGroup == 2)
        #expect(PreviewData.onePerGroup.maxProductsPerGroup == 1)
        #expect(PreviewData.snapshot.productGroups.flatMap(\.products).filter { $0.externalURL != nil }.count == 7)
        #expect(PreviewData.enriched.productGroups.flatMap(\.products).filter { $0.externalURL != nil }.count == 7)
        #expect(PreviewData.longNoLink.externalURL == nil)
    }
}

@MainActor @Suite
struct FlowingTextLayoutTests {
    private func content(for product: Product) -> FlowingTextContent {
        FlowingTextContent(
            text: ProductView.flowingText(name: product.name, details: product.details, dynamicTypeSize: .large),
            leadingExclusion: CGSize(width: 112, height: 106),
            trailingExclusion: CGSize(width: 32, height: 29)
        )
    }

    @Test func longTextIsTruncatedWhenCollapsed() {
        let metrics = content(for: PreviewData.longWithLink).metrics(width: 328, collapsedHeightLimit: ProductView.iconSize)
        #expect(metrics.isTruncatedWhenCollapsed)
        #expect(metrics.collapsedHeight <= ProductView.iconSize + 1)
        #expect(metrics.fullHeight > metrics.collapsedHeight)
    }

    @Test func shortTextIsNotTruncated() {
        let metrics = content(for: PreviewData.shortNoLink).metrics(width: 328, collapsedHeightLimit: ProductView.iconSize)
        #expect(!metrics.isTruncatedWhenCollapsed)
        #expect(metrics.fullHeight == metrics.collapsedHeight)
    }

    @Test func textFlowsBelowTheIcon() {
        // Text that runs past the icon's height uses the full width below it, so it needs
        // fewer lines than it would if the icon's column were kept clear all the way down.
        let flowing = content(for: PreviewData.longWithLink)
        let fullHeight = flowing.height(width: 328)
        let besideIconOnly = FlowingTextContent(text: flowing.text).height(width: 328 - 112)
        #expect(fullHeight < besideIconOnly)
    }
}
