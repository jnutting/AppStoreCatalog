//
//  ProductGridLayout.swift
//  AppStoreCatalog
//

import SwiftUI

/// Sizing rules for the product grid, kept separate from the layout so they can be unit tested.
enum GridMetrics {
    /// Cells are never narrower than this, unless there's only room for one narrower column.
    static let minCellWidth: CGFloat = 300
    /// Cells are never wider than this, so a grid with few columns is pulled in instead of stretched.
    static let maxCellWidth: CGFloat = 420
    /// Horizontal and vertical spacing between cells.
    static let spacing: CGFloat = 8
    /// The most columns the grid will show, however wide it is.
    static let maxColumns = 3

    /// The number of columns to show: as many as fit, but no more than the largest group's
    /// product count (since extra columns would always be empty) and never more than ``maxColumns``.
    static func columnCount(availableWidth: CGFloat, maxItemsPerGroup: Int) -> Int {
        let fitting = Int(((availableWidth + spacing) / (minCellWidth + spacing)).rounded(.down))
        return max(1, min(fitting, maxItemsPerGroup, maxColumns))
    }

    /// The width of each cell when showing `columns` columns in `availableWidth`.
    static func cellWidth(columns: Int, availableWidth: CGFloat) -> CGFloat {
        let gaps = CGFloat(columns - 1) * spacing
        return max(0, min(maxCellWidth, (availableWidth - gaps) / CGFloat(columns)))
    }

    /// The total width of `columns` columns of the given cell width, including the gaps between them.
    static func gridWidth(columns: Int, cellWidth: CGFloat) -> CGFloat {
        CGFloat(columns) * cellWidth + CGFloat(columns - 1) * spacing
    }

    /// The width the grid actually uses in `availableWidth`. This is never more than is
    /// available, and is less when the column count or the maximum cell width limits it.
    static func gridWidth(availableWidth: CGFloat, maxItemsPerGroup: Int) -> CGFloat {
        let columns = columnCount(availableWidth: availableWidth, maxItemsPerGroup: maxItemsPerGroup)
        return gridWidth(columns: columns, cellWidth: cellWidth(columns: columns, availableWidth: availableWidth))
    }

    /// The grid's preferred width when there are no constraints: the most useful number of
    /// columns, each at the maximum cell width.
    static func idealGridWidth(maxItemsPerGroup: Int) -> CGFloat {
        let columns = max(1, min(maxItemsPerGroup, maxColumns))
        return gridWidth(columns: columns, cellWidth: maxCellWidth)
    }
}

/// Lays out product cells in equal-width columns, using ``GridMetrics`` to pick the column
/// count and cell width.
///
/// Each row is as tall as its tallest cell, and every cell in the row is offered that full
/// height, so cells whose content uses `.frame(maxHeight: .infinity)` fill the row. When a cell
/// changes height inside an animation, its row (and everything below it) animates to match.
///
/// The layout reports the width it actually uses rather than the full width offered, so a
/// grid with few columns doesn't stretch. Pass the same `maxItemsPerGroup` to every group's
/// grid so they all get the same columns and line up with each other.
struct ProductGridLayout: Layout {
    var maxItemsPerGroup: Int

    private struct Arrangement {
        var columns: Int
        var cellWidth: CGFloat
        var rowHeights: [CGFloat]

        var size: CGSize {
            let spacing = GridMetrics.spacing * CGFloat(max(0, rowHeights.count - 1))
            return CGSize(width: GridMetrics.gridWidth(columns: columns, cellWidth: cellWidth),
                          height: rowHeights.reduce(0, +) + spacing)
        }
    }

    private func arrangement(forWidth proposedWidth: CGFloat?, subviews: Subviews) -> Arrangement {
        let availableWidth: CGFloat
        if let proposedWidth, proposedWidth.isFinite {
            availableWidth = proposedWidth
        } else {
            availableWidth = GridMetrics.idealGridWidth(maxItemsPerGroup: maxItemsPerGroup)
        }
        let columns = GridMetrics.columnCount(availableWidth: availableWidth, maxItemsPerGroup: maxItemsPerGroup)
        let cellWidth = GridMetrics.cellWidth(columns: columns, availableWidth: availableWidth)
        let cellProposal = ProposedViewSize(width: cellWidth, height: nil)

        var rowHeights: [CGFloat] = []
        for rowStart in stride(from: subviews.startIndex, to: subviews.endIndex, by: columns) {
            let row = subviews[rowStart..<min(rowStart + columns, subviews.endIndex)]
            rowHeights.append(row.map { $0.sizeThatFits(cellProposal).height }.max() ?? 0)
        }
        return Arrangement(columns: columns, cellWidth: cellWidth, rowHeights: rowHeights)
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        arrangement(forWidth: proposal.width, subviews: subviews).size
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        // Arranging for the reported (fitted) width yields the same columns and cell width
        // as arranging for the width originally offered.
        let arrangement = arrangement(forWidth: bounds.width, subviews: subviews)
        var y = bounds.minY
        for (rowIndex, rowHeight) in arrangement.rowHeights.enumerated() {
            for column in 0..<arrangement.columns {
                let index = subviews.startIndex + rowIndex * arrangement.columns + column
                guard index < subviews.endIndex else { break }
                let x = bounds.minX + CGFloat(column) * (arrangement.cellWidth + GridMetrics.spacing)
                subviews[index].place(at: CGPoint(x: x, y: y),
                                      anchor: .topLeading,
                                      proposal: ProposedViewSize(width: arrangement.cellWidth, height: rowHeight))
            }
            y += rowHeight + GridMetrics.spacing
        }
    }
}
