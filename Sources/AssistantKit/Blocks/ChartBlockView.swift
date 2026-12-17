#if canImport(UIKit)
import AssistantKitCore
import Charts
import SwiftUI
import UIKit

/// A bar, line or donut chart, drawn with Swift Charts in the theme's series colors.
final class ChartBlockView: UIView {
    private let host: UIHostingController<ChartContent>

    init(block: ChartBlock, context: BlockContext) {
        let hidden = context.hidesPrivateValues && block.isPrivate == true
        host = UIHostingController(rootView: ChartContent(block: block, theme: context.theme, hidden: hidden))
        super.init(frame: .zero)
        host.view.backgroundColor = .clear
        host.sizingOptions = .intrinsicContentSize
        addSubview(host.view)
        host.view.pinEdges(to: self)
        isAccessibilityElement = true
        accessibilityLabel = Self.accessibilityText(block, theme: context.theme, hidden: hidden)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    private static func accessibilityText(_ block: ChartBlock, theme: AssistantTheme, hidden: Bool) -> String {
        let parts = block.series.map { series in
            let values = zip(block.labels, series.values).map { label, value in
                hidden ? label : "\(label) \(theme.formatter.string(block.value(value)))"
            }
            return (block.series.count > 1 ? series.name + ": " : "") + values.joined(separator: ", ")
        }
        return ([block.title].compactMap { $0 } + parts).joined(separator: ". ")
    }
}

private struct ChartPoint: Identifiable {
    let id: Int
    let label: String
    let series: String
    let value: Double
}

private struct ChartContent: View {
    let block: ChartBlock
    let theme: AssistantTheme
    let hidden: Bool

    private var points: [ChartPoint] {
        var id = 0
        return block.series.flatMap { series in
            block.labels.enumerated().map { index, label in
                defer { id += 1 }
                return ChartPoint(id: id, label: label, series: series.name, value: index < series.values.count ? series.values[index] : 0)
            }
        }
    }

    private var colors: [Color] { theme.colors.chartSeries.map { Color(uiColor: $0) } }
    private var accent: Color { Color(uiColor: theme.colors.accent) }
    private var multiple: Bool { block.series.count > 1 }
    private var captionFont: Font { Font(theme.fonts.caption as CTFont) }

    var body: some View {
        switch block.kind {
        case .donut: donut
        case .line: line.frame(height: theme.sizes.chartHeight)
        case .bar: bar.frame(height: theme.sizes.chartHeight)
        }
    }

    private var bar: some View {
        Chart(points) { point in
            BarMark(x: .value("Label", point.label), y: .value("Value", point.value))
                .foregroundStyle(by: .value("Series", point.series))
                .position(by: .value("Series", point.series))
                .cornerRadius(4)
        }
        .chartForegroundStyleScale(range: multiple ? colors : [accent])
        .chartLegend(multiple ? .visible : .hidden)
        .chartYAxis { valueAxis }
        .chartXAxis { AxisMarks { _ in AxisValueLabel().font(captionFont) } }
    }

    private var line: some View {
        Chart(points) { point in
            LineMark(x: .value("Label", point.label), y: .value("Value", point.value))
                .foregroundStyle(by: .value("Series", point.series))
                .interpolationMethod(.monotone)
                .lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round))
            PointMark(x: .value("Label", point.label), y: .value("Value", point.value))
                .foregroundStyle(by: .value("Series", point.series))
                .symbolSize(24)
            if !multiple {
                AreaMark(x: .value("Label", point.label), y: .value("Value", point.value))
                    .foregroundStyle(LinearGradient(colors: [accent.opacity(0.25), accent.opacity(0.02)], startPoint: .top, endPoint: .bottom))
                    .interpolationMethod(.monotone)
            }
        }
        .chartForegroundStyleScale(range: multiple ? colors : [accent])
        .chartLegend(multiple ? .visible : .hidden)
        .chartYAxis { valueAxis }
        .chartXAxis { AxisMarks { _ in AxisValueLabel().font(captionFont) } }
    }

    @AxisContentBuilder private var valueAxis: some AxisContent {
        AxisMarks(position: .leading) { value in
            AxisGridLine().foregroundStyle(Color(uiColor: theme.colors.separator))
            if !hidden, let number = value.as(Double.self) {
                AxisValueLabel { Text(theme.formatter.axis(block.value(number))).font(captionFont) }
            }
        }
    }

    /// A donut with a legend of labels, values and shares.
    private var donut: some View {
        let slices = points.filter { $0.series == block.series.first?.name }
        let total = slices.reduce(0) { $0 + max($1.value, 0) }
        return HStack(alignment: .center, spacing: theme.spacing.l) {
            Chart(slices) { slice in
                SectorMark(angle: .value("Value", max(slice.value, 0)), innerRadius: .ratio(0.62), angularInset: 1.5)
                    .cornerRadius(3)
                    .foregroundStyle(by: .value("Label", slice.label))
            }
            .chartForegroundStyleScale(range: colors)
            .chartLegend(.hidden)
            .frame(width: theme.sizes.chartHeight * 0.7, height: theme.sizes.chartHeight * 0.7)
            VStack(alignment: .leading, spacing: theme.spacing.xs) {
                ForEach(Array(slices.prefix(8).enumerated()), id: \.offset) { index, slice in
                    HStack(spacing: theme.spacing.s) {
                        Circle().fill(colors[index % colors.count]).frame(width: 8, height: 8)
                        Text(slice.label).font(captionFont).foregroundStyle(Color(uiColor: theme.colors.textPrimary)).lineLimit(1)
                        Spacer(minLength: theme.spacing.xs)
                        Text(hidden ? share(slice.value, total) : theme.formatter.string(block.value(slice.value)))
                            .font(Font(theme.fonts.caption.withMonospacedDigits as CTFont))
                            .foregroundStyle(Color(uiColor: theme.colors.textSecondary))
                    }
                }
            }
        }
    }

    private func share(_ value: Double, _ total: Double) -> String {
        total > 0 ? (value / total).formatted(.percent.precision(.fractionLength(0))) : ""
    }
}

extension UIFont {
    var withMonospacedDigits: UIFont {
        let descriptor = fontDescriptor.addingAttributes([
            .featureSettings: [[UIFontDescriptor.FeatureKey.type: kNumberSpacingType,
                                UIFontDescriptor.FeatureKey.selector: kMonospacedNumbersSelector]],
        ])
        return UIFont(descriptor: descriptor, size: 0)
    }
}
#endif
