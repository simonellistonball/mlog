//
//  MLTextField.swift
//  mLog
//
//  Created by mLog Development Team.
//  Copyright © 2024 mLog. All rights reserved.
//

import SwiftUI
import Combine

/// Text field component for the mLog design system
public struct MLTextField: View {
    
    // MARK: - Field Style
    
    public enum Style {
        case outlined
        case filled
        case underlined
        
        var backgroundColor: Color {
            switch self {
            case .outlined:
                return Colors.surface
            case .filled:
                return Colors.surfaceSecondary
            case .underlined:
                return .clear
            }
        }
        
        var borderColor: Color {
            switch self {
            case .outlined:
                return Colors.border
            case .filled:
                return .clear
            case .underlined:
                return Colors.border
            }
        }
        
        var focusedBorderColor: Color {
            return Colors.primary
        }
        
        var errorBorderColor: Color {
            return Colors.error
        }
    }
    
    // MARK: - Field State
    
    public enum State: Equatable {
        case normal
        case focused
        case error(String)
        case disabled
        
        var borderColor: Color {
            switch self {
            case .normal:
                return Colors.border
            case .focused:
                return Colors.primary
            case .error:
                return Colors.error
            case .disabled:
                return Colors.disabled
            }
        }
        
        var textColor: Color {
            switch self {
            case .disabled:
                return Colors.textDisabled
            default:
                return Colors.textPrimary
            }
        }
        
        var errorMessage: String? {
            if case .error(let message) = self {
                return message
            }
            return nil
        }
    }
    
    // MARK: - Properties
    
    private let title: String?
    private let placeholder: String
    private let style: Style
    private let text: Binding<String>
    private let isSecure: Bool
    private let keyboardType: UIKeyboardType
    private let textContentType: UITextContentType?
    private let autocapitalization: UITextAutocapitalizationType
    private let leadingIcon: String?
    private let trailingIcon: String?
    private let maxLength: Int?
    private let validator: ((String) -> String?)?
    private let onEditingChanged: ((Bool) -> Void)?
    private let onCommit: (() -> Void)?
    private let onTrailingIconTap: (() -> Void)?
    
    @SwiftUI.State private var state: State = .normal
    @SwiftUI.State private var isSecureVisible = false
    @FocusState private var isFocused: Bool
    
    private var isDisabled: Bool {
        if case .disabled = state {
            return true
        }
        return false
    }
    
    private var isError: Bool {
        if case .error = state {
            return true
        }
        return false
    }
    
    // MARK: - Initialization
    
    public init(
        _ title: String? = nil,
        text: Binding<String>,
        placeholder: String = "",
        style: Style = .outlined,
        isSecure: Bool = false,
        keyboardType: UIKeyboardType = .default,
        textContentType: UITextContentType? = nil,
        autocapitalization: UITextAutocapitalizationType = .sentences,
        leadingIcon: String? = nil,
        trailingIcon: String? = nil,
        maxLength: Int? = nil,
        validator: ((String) -> String?)? = nil,
        onEditingChanged: ((Bool) -> Void)? = nil,
        onCommit: (() -> Void)? = nil,
        onTrailingIconTap: (() -> Void)? = nil
    ) {
        self.title = title
        self.text = text
        self.placeholder = placeholder
        self.style = style
        self.isSecure = isSecure
        self.keyboardType = keyboardType
        self.textContentType = textContentType
        self.autocapitalization = autocapitalization
        self.leadingIcon = leadingIcon
        self.trailingIcon = trailingIcon
        self.maxLength = maxLength
        self.validator = validator
        self.onEditingChanged = onEditingChanged
        self.onCommit = onCommit
        self.onTrailingIconTap = onTrailingIconTap
    }
    
    // MARK: - Body
    
    public var body: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            if let title = title {
                Text(title)
                    .font(Typography.callout(.medium))
                    .foregroundColor(Colors.textPrimary)
            }
            
            fieldContainer
            
            if let errorMessage = state.errorMessage {
                Text(errorMessage)
                    .font(Typography.caption1(.regular))
                    .foregroundColor(Colors.error)
                    .transition(.opacity)
            }
        }
        .onChange(of: text.wrappedValue) { newValue in
            // Validation inline
            guard case .disabled = state else {
                // Check max length
                if let maxLength = maxLength, newValue.count > maxLength {
                    text.wrappedValue = String(newValue.prefix(maxLength))
                    return
                }
                
                // Run custom validation
                if let validator = validator,
                   let errorMessage = validator(newValue) {
                    state = .error(errorMessage)
                } else {
                    state = isFocused ? .focused : .normal
                }
                return
            }
        }
        .onChange(of: isFocused) { focused in
            // State update inline
            guard case .disabled = state else {
                if focused {
                    state = .focused
                } else {
                    // Run validation on focus loss
                    if let validator = validator,
                       let errorMessage = validator(text.wrappedValue) {
                        state = .error(errorMessage)
                    } else {
                        state = .normal
                    }
                }
                return
            }
            onEditingChanged?(focused)
        }
    }
    
    // MARK: - Field Container
    
    @ViewBuilder
    private var fieldContainer: some View {
        HStack(spacing: Spacing.sm) {
            if let leadingIcon = leadingIcon {
                Image(systemName: leadingIcon)
                    .foregroundColor(Colors.textTertiary)
                    .font(Typography.body(.regular))
            }
            
            fieldInput
            
            trailingContent
        }
        .padding(Spacing.inputPadding)
        .background(backgroundView)
        .clipShape(RoundedRectangle(cornerRadius: Spacing.radiusMD))
        .overlay(borderOverlay)
        .animation(.easeInOut(duration: Spacing.animationFast), value: state)
    }
    
    @ViewBuilder
    private var fieldInput: some View {
        if isSecure && !isSecureVisible {
            SecureField(placeholder, text: text)
                .font(Typography.body(.regular))
                .foregroundColor(state.textColor)
                .keyboardType(keyboardType)
                .textContentType(textContentType)
                .autocapitalization(autocapitalization)
                .focused($isFocused)
                .disabled(isDisabled)
                .onSubmit {
                    onCommit?()
                }
        } else {
            TextField(placeholder, text: text)
                .font(Typography.body(.regular))
                .foregroundColor(state.textColor)
                .keyboardType(keyboardType)
                .textContentType(textContentType)
                .autocapitalization(autocapitalization)
                .focused($isFocused)
                .disabled(isDisabled)
                .onSubmit {
                    onCommit?()
                }
        }
    }
    
    @ViewBuilder
    private var trailingContent: some View {
        HStack(spacing: Spacing.xs) {
            if isSecure {
                Button(action: {
                    isSecureVisible.toggle()
                }) {
                    Image(systemName: isSecureVisible ? "eye.slash" : "eye")
                        .foregroundColor(Colors.textTertiary)
                        .font(Typography.body(.regular))
                }
                .accessibilityLabel(isSecureVisible ? "Hide password" : "Show password")
            }
            
            if let trailingIcon = trailingIcon {
                Button(action: {
                    onTrailingIconTap?()
                }) {
                    Image(systemName: trailingIcon)
                        .foregroundColor(Colors.textTertiary)
                        .font(Typography.body(.regular))
                }
            }
            
            if let maxLength = maxLength {
                Text("\(text.wrappedValue.count)/\(maxLength)")
                    .font(Typography.caption2(.regular))
                    .foregroundColor(Colors.textTertiary)
                    .opacity(isFocused ? 1 : 0)
                    .animation(.easeInOut(duration: Spacing.animationFast), value: isFocused)
            }
        }
    }
    
    private var backgroundView: some View {
        RoundedRectangle(cornerRadius: Spacing.radiusMD)
            .fill(style.backgroundColor)
    }
    
    @ViewBuilder
    private var borderOverlay: some View {
        switch style {
        case .outlined, .filled:
            RoundedRectangle(cornerRadius: Spacing.radiusMD)
                .strokeBorder(state.borderColor, lineWidth: isFocused || isError ? 2 : 1)
        case .underlined:
            VStack {
                Spacer()
                Rectangle()
                    .frame(height: isFocused || isError ? 2 : 1)
                    .foregroundColor(state.borderColor)
            }
        }
    }
    
    // MARK: - State Management
    
    private func updateState(focused: Bool) {
        if case .disabled = state {
            return
        }
        
        if focused {
            state = .focused
        } else {
            validateInput(text.wrappedValue)
        }
    }
    
    private func validateInput(_ value: String) {
        if case .disabled = state {
            return
        }
        
        // Check max length
        if let maxLength = maxLength, value.count > maxLength {
            text.wrappedValue = String(value.prefix(maxLength))
            return
        }
        
        // Run custom validation
        if let validator = validator,
           let errorMessage = validator(value) {
            state = .error(errorMessage)
        } else {
            state = isFocused ? .focused : .normal
        }
    }
    
    // MARK: - Public Methods
    
    public func setError(_ message: String) {
        state = .error(message)
    }
    
    public func clearError() {
        state = isFocused ? .focused : .normal
    }
    
    public func setDisabled(_ disabled: Bool) {
        state = disabled ? .disabled : .normal
    }
}

// MARK: - Convenience Initializers

public extension MLTextField {
    
    /// Email text field with appropriate configuration
    static func email(
        _ title: String = "Email",
        text: Binding<String>,
        placeholder: String = "Enter your email",
        style: Style = .outlined,
        validator: ((String) -> String?)? = nil,
        onEditingChanged: ((Bool) -> Void)? = nil,
        onCommit: (() -> Void)? = nil
    ) -> MLTextField {
        MLTextField(
            title,
            text: text,
            placeholder: placeholder,
            style: style,
            keyboardType: .emailAddress,
            textContentType: .emailAddress,
            autocapitalization: .none,
            leadingIcon: "envelope",
            validator: validator ?? defaultEmailValidator,
            onEditingChanged: onEditingChanged,
            onCommit: onCommit
        )
    }
    
    /// Password text field with visibility toggle
    static func password(
        _ title: String = "Password",
        text: Binding<String>,
        placeholder: String = "Enter your password",
        style: Style = .outlined,
        validator: ((String) -> String?)? = nil,
        onEditingChanged: ((Bool) -> Void)? = nil,
        onCommit: (() -> Void)? = nil
    ) -> MLTextField {
        MLTextField(
            title,
            text: text,
            placeholder: placeholder,
            style: style,
            isSecure: true,
            textContentType: .password,
            autocapitalization: .none,
            leadingIcon: "lock",
            validator: validator,
            onEditingChanged: onEditingChanged,
            onCommit: onCommit
        )
    }
    
    /// Search text field with search icon and clear button
    static func search(
        text: Binding<String>,
        placeholder: String = "Search...",
        style: Style = .filled,
        onEditingChanged: ((Bool) -> Void)? = nil,
        onCommit: (() -> Void)? = nil,
        onClear: (() -> Void)? = nil
    ) -> MLTextField {
        MLTextField(
            text: text,
            placeholder: placeholder,
            style: style,
            autocapitalization: .none,
            leadingIcon: "magnifyingglass",
            trailingIcon: text.wrappedValue.isEmpty ? nil : "xmark.circle.fill",
            onEditingChanged: onEditingChanged,
            onCommit: onCommit,
            onTrailingIconTap: {
                text.wrappedValue = ""
                onClear?()
            }
        )
    }
    
    /// Number text field for numeric input
    static func number(
        _ title: String,
        text: Binding<String>,
        placeholder: String = "0",
        style: Style = .outlined,
        maxLength: Int? = nil,
        validator: ((String) -> String?)? = nil,
        onEditingChanged: ((Bool) -> Void)? = nil,
        onCommit: (() -> Void)? = nil
    ) -> MLTextField {
        MLTextField(
            title,
            text: text,
            placeholder: placeholder,
            style: style,
            keyboardType: .decimalPad,
            autocapitalization: .none,
            maxLength: maxLength,
            validator: validator ?? defaultNumberValidator,
            onEditingChanged: onEditingChanged,
            onCommit: onCommit
        )
    }
}

// MARK: - Validation Helpers

private extension MLTextField {
    
    static func defaultEmailValidator(_ text: String) -> String? {
        guard !text.isEmpty else { return "Email is required" }
        
        let emailRegex = "[A-Z0-9a-z._%+-]+@[A-Za-z0-9.-]+\\.[A-Za-z]{2,64}"
        let emailPredicate = NSPredicate(format: "SELF MATCHES %@", emailRegex)
        
        if !emailPredicate.evaluate(with: text) {
            return "Please enter a valid email address"
        }
        
        return nil
    }
    
    static func defaultNumberValidator(_ text: String) -> String? {
        guard !text.isEmpty else { return nil }
        
        if Double(text) == nil {
            return "Please enter a valid number"
        }
        
        return nil
    }
}

// MARK: - Preview Support

#if DEBUG
struct MLTextField_Previews: PreviewProvider {
    static var previews: some View {
        VStack(spacing: Spacing.lg) {
            MLTextField.email(
                text: .constant("user@example.com"),
                placeholder: "Enter your email"
            )
            
            MLTextField.password(
                text: .constant("password123"),
                placeholder: "Enter your password"
            )
            
            MLTextField.search(
                text: .constant("Search query"),
                placeholder: "Search metrics..."
            )
            
            MLTextField.number(
                "Weight",
                text: .constant("75.5"),
                placeholder: "Enter weight"
            )
            
            MLTextField(
                "Notes",
                text: .constant("This is a note"),
                placeholder: "Enter your notes...",
                style: .filled,
                maxLength: 500,
                validator: { text in
                    text.count < 10 ? "Notes must be at least 10 characters" : nil
                }
            )
            
            MLTextField(
                "Disabled Field",
                text: .constant("Disabled"),
                placeholder: "This is disabled"
            )
            .onAppear {
                // Note: In real usage, you'd set this through state management
            }
        }
        .padding()
        .previewLayout(.sizeThatFits)
        .previewDisplayName("Text Field Components")
    }
}
#endif