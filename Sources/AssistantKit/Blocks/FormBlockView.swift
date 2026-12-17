#if canImport(UIKit)
import AssistantKitCore
import UIKit

/// A few fields and a Send button. Values stay in the chat screen while the user types; Send gives them to
/// the app as `ChatAction.submitForm`. Send is on when every required field has a value.
final class FormBlockView: UIView, UITextFieldDelegate {
    private let block: FormBlock
    private let context: BlockContext
    private var sendButton: AssistantButton?

    private var values: [String: JSONValue] {
        get { context.input.forms[context.itemId] ?? [:] }
        set { context.input.forms[context.itemId] = newValue }
    }

    init(block: FormBlock, context: BlockContext) {
        self.block = block
        self.context = context
        super.init(frame: .zero)
        let theme = context.theme
        if context.input.forms[context.itemId] == nil {
            context.input.forms[context.itemId] = Dictionary(block.fields.compactMap { field in field.value.map { (field.id, $0) } },
                                                             uniquingKeysWith: { first, _ in first })
        }
        let stack = UIStackView(axis: .vertical, spacing: theme.spacing.m)
        for field in block.fields {
            stack.addArrangedSubview(makeField(field))
        }
        if context.state.isEnabled {
            let send = AssistantButton(title: block.submitTitle ?? theme.strings.submit, style: .primary, theme: theme) { [weak self] in
                self?.submit()
            }
            send.setLoading(context.state.isBusy)
            stack.addArrangedSubview(send)
            stack.setCustomSpacing(theme.spacing.l, after: stack.arrangedSubviews[stack.arrangedSubviews.count - 2])
            sendButton = send
        }
        addSubview(stack)
        stack.pinEdges(to: self)
        updateSend()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    private func makeField(_ field: FormBlock.Field) -> UIView {
        let theme = context.theme
        let enabled = context.state.isEnabled
        let title = field.label + (field.isRequired == true ? " *" : "")
        let label = UILabel(font: theme.fonts.captionBold, color: theme.colors.textSecondary, lines: 0, text: title)
        let value = values[field.id]

        switch field.kind {
        case .toggle:
            let toggle = UISwitch()
            toggle.isOn = value?.boolValue ?? false
            toggle.onTintColor = theme.colors.accent
            toggle.isEnabled = enabled
            toggle.addAction(UIAction { [weak self, weak toggle] _ in self?.set(field.id, .bool(toggle?.isOn ?? false)) }, for: .valueChanged)
            toggle.accessibilityLabel = field.label
            let text = UILabel(font: theme.fonts.body, color: theme.colors.textPrimary, lines: 0, text: field.label)
            return UIStackView(axis: .horizontal, spacing: theme.spacing.s, alignment: .center, arrangedSubviews: [text, toggle])

        case .text, .number:
            let textField = PaddedTextField(theme: theme)
            textField.placeholder = field.placeholder
            textField.text = value?.stringValue
            textField.keyboardType = field.kind == .number ? .decimalPad : .default
            textField.isEnabled = enabled
            textField.accessibilityLabel = field.label
            textField.delegate = self
            textField.addAction(UIAction { [weak self, weak textField] _ in
                let text = textField?.text?.trimmingCharacters(in: .whitespaces) ?? ""
                if field.kind == .number {
                    let number = Double(text.replacingOccurrences(of: ",", with: "."))
                    self?.set(field.id, number.map(JSONValue.number) ?? .null)
                } else {
                    self?.set(field.id, text.isEmpty ? .null : .string(text))
                }
            }, for: .editingChanged)
            if let unit = field.unit {
                let unitLabel = UILabel(font: theme.fonts.callout, color: theme.colors.textSecondary, text: unit)
                unitLabel.sizeToFit()
                textField.rightView = unitLabel
                textField.rightViewMode = .always
            }
            return UIStackView(axis: .vertical, spacing: theme.spacing.xs, arrangedSubviews: [label, textField])

        case .choice:
            let options = field.options ?? []
            let selected = value?.stringValue
            let control: UIView
            if options.count <= 3 {
                let segmented = UISegmentedControl(items: options)
                segmented.selectedSegmentIndex = selected.flatMap { options.firstIndex(of: $0) } ?? UISegmentedControl.noSegment
                segmented.selectedSegmentTintColor = theme.colors.accent
                segmented.setTitleTextAttributes([.foregroundColor: theme.colors.onAccent, .font: theme.fonts.calloutBold], for: .selected)
                segmented.setTitleTextAttributes([.font: theme.fonts.callout], for: .normal)
                segmented.isEnabled = enabled
                segmented.addAction(UIAction { [weak self, weak segmented] _ in
                    guard let index = segmented?.selectedSegmentIndex, options.indices.contains(index) else { return }
                    self?.set(field.id, .string(options[index]))
                }, for: .valueChanged)
                control = segmented
            } else {
                var configuration = UIButton.Configuration.gray()
                configuration.baseForegroundColor = theme.colors.textPrimary
                configuration.background.backgroundColor = theme.colors.surfaceSecondary
                configuration.image = theme.icons.image("chevron.up.chevron.down", font: theme.fonts.caption)
                configuration.imagePlacement = .trailing
                configuration.imagePadding = theme.spacing.s
                let button = UIButton(configuration: configuration)
                button.contentHorizontalAlignment = .fill
                button.showsMenuAsPrimaryAction = true
                button.changesSelectionAsPrimaryAction = true
                button.menu = UIMenu(children: options.map { option in
                    UIAction(title: option, state: option == selected ? .on : .off) { [weak self] _ in self?.set(field.id, .string(option)) }
                })
                button.isEnabled = enabled
                control = button
            }
            control.accessibilityLabel = field.label
            return UIStackView(axis: .vertical, spacing: theme.spacing.xs, arrangedSubviews: [label, control])

        case .stepper:
            let stepper = UIStepper()
            stepper.minimumValue = field.min ?? 0
            stepper.maximumValue = field.max ?? 1000
            stepper.stepValue = field.step ?? 1
            stepper.value = value?.doubleValue ?? field.min ?? 0
            stepper.isEnabled = enabled
            let number = UILabel(font: theme.fonts.kpiValue, color: theme.colors.textPrimary)
            let show = { [theme] (amount: Double) in
                number.text = theme.formatter.string(.number(amount)) + (field.unit.map { " \($0)" } ?? "")
            }
            show(stepper.value)
            if values[field.id] == nil { set(field.id, .number(stepper.value)) }
            stepper.addAction(UIAction { [weak self, weak stepper] _ in
                guard let amount = stepper?.value else { return }
                show(amount)
                self?.set(field.id, .number(amount))
            }, for: .valueChanged)
            stepper.accessibilityLabel = field.label
            let row = UIStackView(axis: .horizontal, spacing: theme.spacing.s, alignment: .center, arrangedSubviews: [number, stepper])
            return UIStackView(axis: .vertical, spacing: theme.spacing.xs, arrangedSubviews: [label, row])

        case .date:
            let picker = UIDatePicker()
            picker.datePickerMode = .date
            picker.preferredDatePickerStyle = .compact
            picker.tintColor = theme.colors.accent
            picker.isEnabled = enabled
            let format = Date.ISO8601FormatStyle().year().month().day().dateSeparator(.dash)
            if let text = value?.stringValue, let date = try? Date(text, strategy: format) { picker.date = date }
            if values[field.id] == nil { set(field.id, .string(picker.date.formatted(format))) }
            picker.addAction(UIAction { [weak self, weak picker] _ in
                guard let date = picker?.date else { return }
                self?.set(field.id, .string(date.formatted(format)))
            }, for: .valueChanged)
            picker.accessibilityLabel = field.label
            let row = UIStackView(axis: .horizontal, spacing: theme.spacing.s, alignment: .center,
                                  arrangedSubviews: [UILabel(font: theme.fonts.body, color: theme.colors.textPrimary, lines: 0, text: field.label), picker])
            return row
        }
    }

    private func set(_ id: String, _ value: JSONValue) {
        values[id] = value
        updateSend()
    }

    private func updateSend() {
        let missing = block.fields.contains { field in
            guard field.isRequired == true else { return false }
            let value = values[field.id]
            return value == nil || value == .null || value == .string("")
        }
        sendButton?.isEnabled = !missing
    }

    private func submit() {
        endEditing(true)
        context.send(.submitForm(itemId: context.itemId, values: values.filter { $0.value != .null }))
    }

    func textFieldShouldReturn(_ textField: UITextField) -> Bool {
        textField.resignFirstResponder()
        return true
    }
}

/// A rounded text field with inner padding.
final class PaddedTextField: UITextField {
    private let inset: UIEdgeInsets

    init(theme: AssistantTheme) {
        inset = UIEdgeInsets(top: theme.spacing.s, left: theme.spacing.m, bottom: theme.spacing.s, right: theme.spacing.m)
        super.init(frame: .zero)
        font = theme.fonts.body
        adjustsFontForContentSizeCategory = true
        textColor = theme.colors.textPrimary
        backgroundColor = theme.colors.surfaceSecondary
        roundCorners(theme.radius.medium)
        heightAnchor.constraint(greaterThanOrEqualToConstant: theme.sizes.buttonHeight).isActive = true
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    /// The system rect already leaves room for the unit on the right.
    private func padded(_ rect: CGRect) -> CGRect {
        rect.inset(by: UIEdgeInsets(top: 0, left: inset.left, bottom: 0, right: rightView == nil ? inset.right : inset.right * 2))
    }

    override func textRect(forBounds bounds: CGRect) -> CGRect { padded(super.textRect(forBounds: bounds)) }
    override func editingRect(forBounds bounds: CGRect) -> CGRect { padded(super.editingRect(forBounds: bounds)) }
    override func placeholderRect(forBounds bounds: CGRect) -> CGRect { padded(super.placeholderRect(forBounds: bounds)) }
    override func rightViewRect(forBounds bounds: CGRect) -> CGRect {
        super.rightViewRect(forBounds: bounds).offsetBy(dx: -inset.right, dy: 0)
    }
}
#endif
