//
//  FlowingTextView.swift
//  AppStoreCatalog
//

import SwiftUI

#if canImport(UIKit)
import UIKit
typealias PlatformFont = UIFont
typealias PlatformColor = UIColor
private typealias PlatformBezierPath = UIBezierPath
#elseif canImport(AppKit)
import AppKit
typealias PlatformFont = NSFont
typealias PlatformColor = NSColor
private typealias PlatformBezierPath = NSBezierPath
#endif

// SwiftUI's Text can't wrap around other views, so text that flows around the icons in a
// product cell is laid out with TextKit, using exclusion paths. The same layout code is used
// both to measure the text (for SwiftUI sizing, and to decide whether a cell can expand) and
// to draw it, so the two always agree.

/// Rich text plus the areas at its top corners that it must flow around.
struct FlowingTextContent {
    let text: NSAttributedString
    /// The size of the area kept clear at the top-leading corner (e.g. for an icon), including any gutter.
    var leadingExclusion: CGSize = .zero
    /// The size of the area kept clear at the top-trailing corner (e.g. for a button), including any gutter.
    var trailingExclusion: CGSize = .zero

    /// The excluded areas for a given layout width.
    func exclusionRects(width: CGFloat) -> [CGRect] {
        var rects: [CGRect] = []
        if leadingExclusion.width > 0, leadingExclusion.height > 0 {
            rects.append(CGRect(origin: .zero, size: leadingExclusion))
        }
        if trailingExclusion.width > 0, trailingExclusion.height > 0 {
            rects.append(CGRect(x: width - trailingExclusion.width, y: 0,
                                width: trailingExclusion.width, height: trailingExclusion.height))
        }
        return rects
    }

    /// A TextKit 1 stack for laying out and drawing the text. The layout manager only holds a
    /// weak reference to its text storage, so the storage is kept here too.
    @MainActor struct TextSystem {
        let storage: NSTextStorage
        let layoutManager: NSLayoutManager
        let container: NSTextContainer

        var glyphRange: NSRange { layoutManager.glyphRange(for: container) }

        /// The height the laid-out text occupies.
        var usedHeight: CGFloat {
            layoutManager.ensureLayout(for: container)
            return ceil(layoutManager.usedRect(for: container).maxY)
        }
    }

    /// Lays out the text at `width`. `maximumLines` of 0 means unlimited; otherwise the last
    /// line shown ends with an ellipsis if text was cut off.
    @MainActor func makeTextSystem(width: CGFloat, maximumLines: Int = 0) -> TextSystem {
        let storage = NSTextStorage(attributedString: text)
        let layoutManager = NSLayoutManager()
        storage.addLayoutManager(layoutManager)
        let container = NSTextContainer(size: CGSize(width: width, height: .greatestFiniteMagnitude))
        container.lineFragmentPadding = 0
        container.exclusionPaths = exclusionRects(width: width).map { PlatformBezierPath(rect: $0) }
        container.maximumNumberOfLines = maximumLines
        container.lineBreakMode = .byTruncatingTail
        layoutManager.addTextContainer(container)
        return TextSystem(storage: storage, layoutManager: layoutManager, container: container)
    }

    /// The height of the text at `width`, showing at most `maximumLines` lines (0 for all of them).
    @MainActor func height(width: CGFloat, maximumLines: Int = 0) -> CGFloat {
        makeTextSystem(width: width, maximumLines: maximumLines).usedHeight
    }

    /// Measures the text both in full and collapsed to the lines that fit within
    /// `collapsedHeightLimit` (always at least one line).
    @MainActor func metrics(width: CGFloat, collapsedHeightLimit: CGFloat) -> FlowingTextMetrics {
        let system = makeTextSystem(width: width)
        let fullHeight = system.usedHeight

        // Exclusions only touch the leading and trailing edges, so each line has exactly one
        // fragment, and counting fragments counts lines (which maximumNumberOfLines limits).
        var lineCount = 0
        system.layoutManager.enumerateLineFragments(forGlyphRange: system.glyphRange) { rect, _, _, _, stop in
            if lineCount == 0 || rect.maxY <= collapsedHeightLimit + 0.5 {
                lineCount += 1
            } else {
                stop.pointee = true
            }
        }
        let collapsedLineCount = max(lineCount, 1)
        let collapsedHeight = height(width: width, maximumLines: collapsedLineCount)
        return FlowingTextMetrics(fullHeight: fullHeight,
                                  collapsedHeight: collapsedHeight,
                                  collapsedLineCount: collapsedLineCount)
    }
}

struct FlowingTextMetrics: Equatable {
    /// The height of all of the text.
    var fullHeight: CGFloat
    /// The height when limited to `collapsedLineCount` lines.
    var collapsedHeight: CGFloat
    /// The number of lines shown when collapsed.
    var collapsedLineCount: Int

    /// Whether collapsing hides some of the text, so there's something to expand.
    var isTruncatedWhenCollapsed: Bool { collapsedHeight < fullHeight - 0.5 }
}

extension PlatformFont {
    /// The system font for a text style at a given Dynamic Type size. The size comes from the
    /// SwiftUI environment rather than the system setting, so that it also follows the
    /// `dynamicTypeSize(_:)` modifier (e.g. in previews). macOS has no Dynamic Type, so the
    /// size is ignored there.
    static func preferredFont(for style: PlatformFont.TextStyle, dynamicTypeSize: DynamicTypeSize) -> PlatformFont {
#if canImport(UIKit)
        let traits = UITraitCollection(preferredContentSizeCategory: UIContentSizeCategory(dynamicTypeSize))
        return .preferredFont(forTextStyle: style, compatibleWith: traits)
#else
        return .preferredFont(forTextStyle: style, options: [:])
#endif
    }
}

extension PlatformColor {
    /// The standard color for primary text, adapting to light and dark appearance.
    static var flowingTextColor: PlatformColor {
#if canImport(UIKit)
        .label
#else
        .labelColor
#endif
    }
}

/// Shows a ``FlowingTextContent``, sizing itself to the text's height at the width offered.
struct FlowingTextView {
    let content: FlowingTextContent
    /// The most lines to show, or 0 for all of them.
    var maximumLines: Int = 0

    /// Used if SwiftUI asks for an ideal size without offering a width.
    private static let fallbackWidth: CGFloat = 320

    @MainActor private func size(for proposal: ProposedViewSize) -> CGSize {
        var width = Self.fallbackWidth
        if let proposedWidth = proposal.width, proposedWidth.isFinite {
            width = proposedWidth
        }
        guard width >= 1 else { return .zero }
        return CGSize(width: width, height: content.height(width: width, maximumLines: maximumLines))
    }
}

#if canImport(UIKit)
extension FlowingTextView: UIViewRepresentable {
    func makeUIView(context: Context) -> FlowingTextPlatformView {
        FlowingTextPlatformView()
    }

    func updateUIView(_ view: FlowingTextPlatformView, context: Context) {
        view.content = content
        view.maximumLines = maximumLines
    }

    func sizeThatFits(_ proposal: ProposedViewSize, uiView: FlowingTextPlatformView, context: Context) -> CGSize? {
        size(for: proposal)
    }
}

/// Draws flowing text with TextKit. It doesn't handle touches, so taps reach the SwiftUI cell.
final class FlowingTextPlatformView: UIView {
    var content = FlowingTextContent(text: NSAttributedString()) { didSet { setNeedsDisplay() } }
    var maximumLines = 0 { didSet { setNeedsDisplay() } }
    private var lastDrawnSize = CGSize.zero

    override init(frame: CGRect) {
        super.init(frame: frame)
        isOpaque = false
        backgroundColor = .clear
        isUserInteractionEnabled = false
        // Don't stretch the old drawing while the height animates; clip to the animating
        // bounds instead, so expanding reveals the text rather than squashing it.
        contentMode = .topLeft
        clipsToBounds = true
        // The text color is dynamic, so redraw when the appearance changes.
        registerForTraitChanges([UITraitUserInterfaceStyle.self, UITraitAccessibilityContrast.self]) {
            (view: FlowingTextPlatformView, _: UITraitCollection) in
            view.setNeedsDisplay()
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        if bounds.size != lastDrawnSize {
            setNeedsDisplay()
        }
    }

    override func draw(_ rect: CGRect) {
        lastDrawnSize = bounds.size
        let system = content.makeTextSystem(width: bounds.width, maximumLines: maximumLines)
        system.layoutManager.drawBackground(forGlyphRange: system.glyphRange, at: .zero)
        system.layoutManager.drawGlyphs(forGlyphRange: system.glyphRange, at: .zero)
    }
}

#elseif canImport(AppKit)
extension FlowingTextView: NSViewRepresentable {
    func makeNSView(context: Context) -> FlowingTextPlatformView {
        FlowingTextPlatformView()
    }

    func updateNSView(_ view: FlowingTextPlatformView, context: Context) {
        view.content = content
        view.maximumLines = maximumLines
    }

    func sizeThatFits(_ proposal: ProposedViewSize, nsView: FlowingTextPlatformView, context: Context) -> CGSize? {
        size(for: proposal)
    }
}

/// Draws flowing text with TextKit. It doesn't handle clicks, so they reach the SwiftUI cell.
final class FlowingTextPlatformView: NSView {
    var content = FlowingTextContent(text: NSAttributedString()) { didSet { needsDisplay = true } }
    var maximumLines = 0 { didSet { needsDisplay = true } }

    override var isFlipped: Bool { true }

    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    override func setFrameSize(_ newSize: NSSize) {
        super.setFrameSize(newSize)
        needsDisplay = true
    }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        needsDisplay = true
    }

    override func draw(_ dirtyRect: NSRect) {
        let system = content.makeTextSystem(width: bounds.width, maximumLines: maximumLines)
        system.layoutManager.drawBackground(forGlyphRange: system.glyphRange, at: .zero)
        system.layoutManager.drawGlyphs(forGlyphRange: system.glyphRange, at: .zero)
    }
}
#endif
