import Foundation

/// What the player fills in on a page (both body `blocks` and `footer`) and what a button sends back.
/// The same rules as the web's (`allPageBlocks(page)`).
extension PrismPage {
  var fieldIds: Set<String> {
    var ids = Set<String>()
    for block in allBlocks() {
      switch block {
      case .input(let input): ids.insert(input.id)
      case .select(let select): ids.insert(select.id)
      case .toggle(let toggle): ids.insert(toggle.id)
      case .upload(let upload): ids.insert(upload.id)
      case .stepper(let stepper): ids.insert(stepper.id)
      case .segments(let segments): ids.insert(segments.id)
      case .consent(let id, _): ids.insert(id)
      default: break
      }
    }
    return ids
  }

  func reconciledValues(from existing: [String: PrismPageValue]) -> [String: PrismPageValue] {
    var next: [String: PrismPageValue] = [:]
    for block in allBlocks() {
      switch block {
      case .input(let input):
        guard next[input.id] == nil else { continue }
        if case .string(let s) = existing[input.id] { next[input.id] = .string(s) }
        else { next[input.id] = .string(input.defaultValue ?? "") }
      case .select(let select):
        guard next[select.id] == nil else { continue }
        if case .string(let s) = existing[select.id] { next[select.id] = .string(s) }
        else { next[select.id] = .string(select.defaultValue ?? "") }
      case .toggle(let toggle):
        guard next[toggle.id] == nil else { continue }
        if case .bool(let b) = existing[toggle.id] { next[toggle.id] = .bool(b) }
        else { next[toggle.id] = .bool(toggle.defaultValue ?? false) }
      case .upload(let upload):
        guard next[upload.id] == nil else { continue }
        if case .strings(let pictures) = existing[upload.id] { next[upload.id] = .strings(pictures) }
        else { next[upload.id] = .strings([]) }
      case .stepper(let stepper):
        guard next[stepper.id] == nil else { continue }
        let held: Int
        if case .number(let n) = existing[stepper.id] { held = Int(n) } else { held = stepper.value }
        next[stepper.id] = .number(Double(Swift.max(0, Swift.min(stepper.max, held))))
      case .segments(let segments):
        guard next[segments.id] == nil else { continue }
        if case .string(let s) = existing[segments.id], segments.items.contains(where: { $0.id == s }) { next[segments.id] = .string(s) }
        else { next[segments.id] = .string(segments.selected) }
      case .consent(let id, _):
        guard next[id] == nil else { continue }
        if case .bool(let b) = existing[id] { next[id] = .bool(b) }
        else { next[id] = .bool(false) }
      default:
        break
      }
    }
    return next
  }

  func stringValue(for id: String, in values: [String: PrismPageValue]) -> String {
    if case .string(let s) = values[id] { return s }
    return ""
  }

  func stringsValue(for id: String, in values: [String: PrismPageValue]) -> [String] {
    if case .strings(let s) = values[id] { return s }
    return []
  }

  /// How many a stepper holds.
  func quantity(of id: String, in values: [String: PrismPageValue]) -> Int {
    if case .number(let n) = values[id] { return Int(n) }
    return 0
  }

  func isShown(_ when: PrismPageWhen?, values: [String: PrismPageValue]) -> Bool {
    guard let when else { return true }
    if let any = when.any { return any.contains { quantity(of: $0, in: values) > 0 } }
    return (when.none ?? []).allSatisfy { quantity(of: $0, in: values) <= 0 }
  }

  /// The tab on screen: the one picked, or the first when the pick is not among them.
  func pickedTab(_ segments: PrismPageSegments, values: [String: PrismPageValue]) -> PrismPageSegments.Item? {
    let picked: String
    if case .string(let s) = values[segments.id] { picked = s } else { picked = segments.selected }
    return segments.items.first { $0.id == picked } ?? segments.items.first
  }

  /// The footer on screen: the page's own, then those of the picked tabs, without what its condition
  /// hides. The same rule as the web's `shownFooter`.
  func shownFooter(values: [String: PrismPageValue]) -> [PrismPageBlock] {
    var out = footer ?? []
    func visit(_ items: [PrismPageBlock], depth: Int) {
      guard depth < PrismPage.maxDepth else { return }
      for block in items {
        switch block {
        case .section(let section) where isShown(section.when, values: values): visit(section.blocks, depth: depth + 1)
        case .row(let row): visit(row.blocks, depth: depth + 1)
        case .segments(let segments):
          guard let tab = pickedTab(segments, values: values) else { continue }
          out += tab.footer ?? []
          visit(tab.blocks, depth: depth + 1)
        default: break
        }
      }
    }
    visit(blocks, depth: 0)
    return out.filter { if case .section(let section) = $0 { return isShown(section.when, values: values) }; return true }
  }

  /// What a tally says now. Each stepper counts once, however many tabs list it.
  func total(of tally: PrismPageTally, values: [String: PrismPageValue]) -> (title: String, subtitle: String?) {
    var steppers: [String: PrismPageStepper] = [:]
    for block in allBlocks() { if case .stepper(let stepper) = block { steppers[stepper.id] = stepper } }
    var sums: [String: Int] = [:]
    var count = 0
    for stepper in steppers.values {
      let held = quantity(of: stepper.id, in: values)
      count += held
      for amount in stepper.amounts ?? [] { sums[amount.unit, default: 0] += amount.value * held }
    }
    let parts = tally.units.compactMap { unit -> String? in
      guard let sum = sums[unit.id], sum != 0 else { return nil }
      return unit.template.replacingOccurrences(of: "{amount}", with: PrismPage.amountText(sum, scale: unit.scale, decimals: unit.decimals))
    }
    return (parts.isEmpty ? tally.emptyTitle : parts.joined(separator: tally.separator),
            tally.subtitle?.replacingOccurrences(of: "{count}", with: String(count)))
  }

  /// Exactly `decimals` places when given, and no trailing zeros otherwise.
  static func amountText(_ minor: Int, scale: Int, decimals: Int?) -> String {
    let value = Double(minor) / Double(Swift.max(1, scale))
    if let decimals { return String(format: "%.\(decimals)f", value) }
    var text = String(format: "%.6f", value)
    while text.hasSuffix("0") { text.removeLast() }
    if text.hasSuffix(".") { text.removeLast() }
    return text
  }

  /// A confirmation's body, `{total}` filled with what its tally adds up to now.
  func confirmBody(_ confirm: PrismPageButton.Confirm, values: [String: PrismPageValue]) -> String {
    for block in allBlocks() {
      if case .tally(let tally) = block, tally.id == confirm.tally {
        return confirm.body.replacingOccurrences(of: "{total}", with: total(of: tally, values: values).title)
      }
    }
    return confirm.body
  }

  /// Where a button with `open` goes, with the quantities it collects.
  func target(for button: PrismPageButton, values: [String: PrismPageValue]) -> PrismPageTarget? {
    guard var target = button.open else { return nil }
    if button.collect?.isEmpty == false {
      target.values = collectedPayload(for: button, values: values).compactMapValues { $0 as? Int }
    }
    return target
  }

  func boolValue(for id: String, in values: [String: PrismPageValue]) -> Bool {
    if case .bool(let b) = values[id] { return b }
    return false
  }

  func canSubmit(_ button: PrismPageButton, values: [String: PrismPageValue]) -> Bool {
    guard button.enabled else { return false }
    if let requires = button.requires {
      guard case .bool(true) = values[requires] else { return false }
    }
    guard let collect = button.collect, !collect.isEmpty else { return true }
    let byId = Dictionary(allBlocks().map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
    for id in collect {
      guard let block = byId[id] else { continue }
      switch block {
      case .consent(let cid, _):
        guard case .bool(true) = values[cid] else { return false }
      case .toggle(let toggle):
        if toggle.required == true {
          guard case .bool(true) = values[toggle.id] else { return false }
        }
      case .input(let input):
        if input.required == true {
          guard case .string(let text) = values[input.id],
                !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return false }
        }
      case .upload(let upload):
        if upload.required == true {
          guard !stringsValue(for: upload.id, in: values).isEmpty else { return false }
        }
      case .select(let select):
        if select.required == true {
          guard case .string(let selected) = values[select.id],
                let option = select.options.first(where: { $0.value == selected }),
                option.disabled != true else { return false }
        }
      default:
        break
      }
    }
    return true
  }

  func collectedPayload(for button: PrismPageButton, values: [String: PrismPageValue]) -> [String: Any] {
    var out: [String: Any] = [:]
    if let menu = button.menu, let picked = button.picked { out[menu.field] = picked }
    guard let collect = button.collect, !collect.isEmpty else { return out }
    let byId = Dictionary(allBlocks().map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
    for id in collect {
      guard let block = byId[id] else { continue }
      switch block {
      case .input(let input):
        let key = input.name.flatMap { $0.isEmpty ? nil : $0 } ?? input.id
        if case .string(let s) = values[input.id] { out[key] = s }
        else { out[key] = input.defaultValue ?? "" }
      case .select(let select):
        let key = select.name.flatMap { $0.isEmpty ? nil : $0 } ?? select.id
        if case .string(let s) = values[select.id] { out[key] = s }
        else { out[key] = select.defaultValue ?? "" }
      case .toggle(let toggle):
        let key = toggle.name.flatMap { $0.isEmpty ? nil : $0 } ?? toggle.id
        if case .bool(let b) = values[toggle.id] { out[key] = b }
        else { out[key] = toggle.defaultValue ?? false }
      case .upload(let upload):
        let key = upload.name.flatMap { $0.isEmpty ? nil : $0 } ?? upload.id
        out[key] = stringsValue(for: upload.id, in: values)
      case .stepper(let stepper):
        let key = stepper.name.flatMap { $0.isEmpty ? nil : $0 } ?? stepper.id
        out[key] = quantity(of: stepper.id, in: values)
      case .segments(let segments):
        out[segments.id] = pickedTab(segments, values: values)?.id ?? segments.selected
      case .consent(let cid, _):
        if case .bool(let b) = values[cid] { out[cid] = b }
        else { out[cid] = false }
      default:
        break
      }
    }
    return out
  }

  static func resolveImageURL(_ raw: String, origin: URL) -> URL? {
    let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !trimmed.isEmpty, !trimmed.hasPrefix("//"),
          let resolved = URL(string: trimmed, relativeTo: origin)?.absoluteURL,
          let scheme = resolved.scheme?.lowercased() else { return nil }
    if scheme == "https" { return resolved }
    if scheme == "http" {
      let sameScheme = origin.scheme?.lowercased() == "http"
      let sameHost = resolved.host?.lowercased() == origin.host?.lowercased()
      let samePort = (resolved.port ?? 80) == (origin.port ?? 80)
      if sameScheme && sameHost && samePort { return resolved }
    }
    return nil
  }
}
