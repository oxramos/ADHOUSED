import Foundation

/// A model that travels to iCloud and into files as named values.
protocol SyncedModel: AnyObject {
    static var syncFields: [SyncField<Self>] { get }
}

/// How one property of a model travels, there and back.
struct SyncField<Model: AnyObject> {
    enum Kind {
        case text
        case number
        /// 0 or 1 in iCloud, false or true in files.
        case flag
        case date
    }

    let name: String
    let kind: Kind
    /// The property can be empty, so a missing value means "none" instead of "unknown".
    let isOptional: Bool
    let read: (Model) -> SyncValue?
    private let write: (Model, SyncValue?) -> Void

    /// Changes the property only when the value really differs, so dates keep their full precision here and an
    /// unchanged chore isn't saved again.
    func apply(_ value: SyncValue?, to model: Model) {
        guard value != nil || isOptional, read(model) != value else { return }
        write(model, value)
    }
}

extension SyncField {
    static func text(_ name: String, _ property: ReferenceWritableKeyPath<Model, String>) -> SyncField {
        SyncField(name: name, kind: .text, isOptional: false) {
            .text($0[keyPath: property])
        } write: { model, value in
            if let text = value?.text { model[keyPath: property] = text }
        }
    }

    static func number(_ name: String, _ property: ReferenceWritableKeyPath<Model, Int>) -> SyncField {
        SyncField(name: name, kind: .number, isOptional: false) {
            .number($0[keyPath: property])
        } write: { model, value in
            if let number = value?.number { model[keyPath: property] = number }
        }
    }

    static func optionalNumber(_ name: String, _ property: ReferenceWritableKeyPath<Model, Int?>) -> SyncField {
        SyncField(name: name, kind: .number, isOptional: true) {
            $0[keyPath: property].map(SyncValue.number)
        } write: { model, value in
            model[keyPath: property] = value?.number
        }
    }

    static func flag(_ name: String, _ property: ReferenceWritableKeyPath<Model, Bool>) -> SyncField {
        SyncField(name: name, kind: .flag, isOptional: false) {
            .number($0[keyPath: property] ? 1 : 0)
        } write: { model, value in
            if let number = value?.number { model[keyPath: property] = number != 0 }
        }
    }

    static func date(_ name: String, _ property: ReferenceWritableKeyPath<Model, Date>) -> SyncField {
        SyncField(name: name, kind: .date, isOptional: false) {
            SyncValue($0[keyPath: property])
        } write: { model, value in
            if let date = value?.date { model[keyPath: property] = date }
        }
    }

    static func date(_ name: String, _ property: ReferenceWritableKeyPath<Model, Date?>) -> SyncField {
        SyncField(name: name, kind: .date, isOptional: true) {
            $0[keyPath: property].map(SyncValue.init)
        } write: { model, value in
            model[keyPath: property] = value?.date
        }
    }

    static func id(_ name: String, _ property: ReferenceWritableKeyPath<Model, UUID>) -> SyncField {
        SyncField(name: name, kind: .text, isOptional: false) {
            .text($0[keyPath: property].uuidString)
        } write: { model, value in
            if let id = value?.text.flatMap(UUID.init(uuidString:)) { model[keyPath: property] = id }
        }
    }

    static func person(_ name: String, _ property: ReferenceWritableKeyPath<Model, UUID?>) -> SyncField {
        SyncField(name: name, kind: .text, isOptional: true) {
            ($0[keyPath: property]?.uuidString).map(SyncValue.text)
        } write: { model, value in
            model[keyPath: property] = value?.text.flatMap(UUID.init(uuidString:))
        }
    }
}

extension Array {
    func values<Model>(of model: Model) -> [String: SyncValue] where Element == SyncField<Model> {
        reduce(into: [:]) { values, field in values[field.name] = field.read(model) }
    }

    func apply<Model>(_ values: [String: SyncValue], to model: Model) where Element == SyncField<Model> {
        for field in self { field.apply(values[field.name], to: model) }
    }
}
