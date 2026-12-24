import SwiftUI

/// Edits all columns of a member and saves with `PUT /member/`. The member is sent in full (the server
/// replaces the document), only the edited keys change. Family and courses are shown but not editable yet.
struct MemberEditView: View {
    let member: Member

    @Environment(Session.self) private var session
    @Environment(MemberDirectory.self) private var directory
    @Environment(\.dismiss) private var dismiss

    @State private var data: [String: JSONValue]
    @State private var isSaving = false
    @State private var error: String?
    @State private var confirmDiscard = false

    init(member: Member) {
        self.member = member
        _data = State(initialValue: member.data)
    }

    private var hasChanges: Bool {
        directory.fields.contains { normalized(data[$0.name]) != normalized(member.data[$0.name]) }
    }

    var body: some View {
        NavigationStack {
            Form {
                if let error {
                    Section {
                        Label(error, systemImage: "exclamationmark.triangle.fill")
                            .foregroundStyle(.red)
                    }
                }
                Section {
                    ForEach(directory.fields) { field in
                        FieldEditor(field: field, value: binding(for: field))
                    }
                } footer: {
                    if directory.fields.contains(where: { $0.type == .family || $0.type == .courses }) {
                        Text("Familie und Kurse können in der App noch nicht bearbeitet werden.")
                    }
                }
            }
            .navigationTitle(directory.fullName(of: member))
            .navigationBarTitleDisplayMode(.inline)
            .disabled(isSaving)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Abbrechen") {
                        if hasChanges { confirmDiscard = true } else { dismiss() }
                    }
                    .confirmationDialog("Änderungen verwerfen?", isPresented: $confirmDiscard,
                                        titleVisibility: .visible) {
                        Button("Verwerfen", role: .destructive) { dismiss() }
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    if isSaving {
                        ProgressView()
                    } else {
                        Button("Speichern") { Task { await save() } }
                            .disabled(!hasChanges)
                    }
                }
            }
            .interactiveDismissDisabled(hasChanges)
        }
    }

    private func binding(for field: Field) -> Binding<JSONValue?> {
        Binding {
            guard let value = data[field.name], !value.isNull else { return nil }
            return value
        } set: { newValue in
            data[field.name] = newValue ?? .null
        }
    }

    /// A missing key and null mean the same.
    private func normalized(_ value: JSONValue?) -> JSONValue {
        value ?? .null
    }

    private func save() async {
        var updated = member
        updated.data = data
        isSaving = true
        error = nil
        defer { isSaving = false }
        do {
            let saved = try await session.api.updateMember(updated)
            directory.upsert(saved)
            dismiss()
        } catch {
            self.error = "Speichern fehlgeschlagen: \(error.localizedDescription)"
        }
    }
}

/// The input for one column, chosen by its type. Writes values in the shape the server expects:
/// numbers as Int, booleans as Bool, dates as `YYYY-MM-DD`, selects as option keys, empty as null.
struct FieldEditor: View {
    let field: Field
    @Binding var value: JSONValue?

    var body: some View {
        switch field.type {
        case .string, .unknown:
            if value == nil || value?.stringValue != nil {
                LabeledTextField(label: field.label, text: textBinding)
            } else {
                readOnly
            }
        case .email:
            LabeledTextField(label: field.label, text: textBinding)
                .keyboardType(.emailAddress)
                .textInputAutocapitalization(.never)
                .textContentType(.emailAddress)
        case .phoneNumber:
            LabeledTextField(label: field.label, text: textBinding)
                .keyboardType(.phonePad)
                .textContentType(.telephoneNumber)
        case .number:
            LabeledTextField(label: field.label, text: numberBinding)
                .keyboardType(.numbersAndPunctuation)
        case .boolean:
            Toggle(field.label, isOn: Binding {
                value?.boolValue ?? false
            } set: {
                value = .bool($0)
            })
        case .date:
            DateFieldEditor(label: field.label, value: $value)
        case .select:
            Picker(field.label, selection: Binding {
                value?.stringValue ?? ""
            } set: {
                value = $0.isEmpty ? nil : .string($0)
            }) {
                Text("–").tag("")
                ForEach(field.options, id: \.key) { option in
                    Text(option.label).tag(option.key)
                }
                // keep a stored key that is no longer an option selectable
                if let key = value?.stringValue, field.data?.options?[key] == nil {
                    Text(key).tag(key)
                }
            }
        case .multiSelect:
            NavigationLink {
                MultiSelectEditor(field: field, value: $value)
            } label: {
                LabeledContent(field.label, value: FieldValue.display(value, field: field))
            }
        case .family, .courses:
            readOnly
        }
    }

    private var readOnly: some View {
        LabeledContent(field.label, value: FieldValue.display(value, field: field))
            .foregroundStyle(.secondary)
    }

    private var textBinding: Binding<String> {
        Binding {
            value?.plainText ?? ""
        } set: {
            value = $0.isEmpty ? nil : .string($0)
        }
    }

    /// Only digits and a leading minus can be typed, so the value is always a valid Int (or empty).
    private var numberBinding: Binding<String> {
        Binding {
            value?.intValue.map(String.init) ?? ""
        } set: { text in
            var filtered = String(text.filter(\.isNumber))
            if text.hasPrefix("-") { filtered = "-" + filtered }
            if filtered.isEmpty {
                value = nil
            } else if let number = Int(filtered) {
                value = .int(number)
            }
        }
    }
}

private struct LabeledTextField: View {
    let label: String
    @Binding var text: String

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(.caption)
                .foregroundStyle(.secondary)
            TextField(label, text: $text, axis: .vertical)
                .labelsHidden()
                .accessibilityLabel(label)
        }
    }
}

private struct DateFieldEditor: View {
    let label: String
    @Binding var value: JSONValue?

    var body: some View {
        if let date = FieldValue.date(value) {
            HStack {
                DatePicker(label, selection: Binding {
                    date
                } set: {
                    value = FieldValue.dateValue($0)
                }, displayedComponents: .date)
                .environment(\.locale, Locale(identifier: "de_DE"))
                Button {
                    value = nil
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.borderless)
                .accessibilityLabel("\(label) leeren")
            }
        } else {
            HStack {
                Text(label)
                Spacer()
                Button("Datum setzen") { value = FieldValue.dateValue(.now) }
                    .buttonStyle(.borderless)
            }
        }
    }
}

private struct MultiSelectEditor: View {
    let field: Field
    @Binding var value: JSONValue?

    private var selected: [String] {
        (value?.arrayValue ?? []).compactMap(\.stringValue)
    }

    var body: some View {
        List(field.options, id: \.key) { option in
            Button {
                toggle(option.key)
            } label: {
                HStack {
                    Text(option.label).foregroundStyle(.primary)
                    Spacer()
                    if selected.contains(option.key) {
                        Image(systemName: "checkmark").foregroundStyle(.tint)
                    }
                }
            }
        }
        .navigationTitle(field.label)
        .navigationBarTitleDisplayMode(.inline)
    }

    private func toggle(_ key: String) {
        var keys = selected
        if let index = keys.firstIndex(of: key) {
            keys.remove(at: index)
        } else {
            keys.append(key)
        }
        value = .array(keys.map { .string($0) })
    }
}
