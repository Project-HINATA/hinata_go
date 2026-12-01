import SwiftUI

struct ClipButtonBlock: View {
  @EnvironmentObject private var model: MachineLoginViewModel
  let button: PrismPageButton
  let context: ClipPageContext

  static let symbols = [
    "coin": "centsign.circle",
    "power": "power",
    "door": "door.left.hand.open",
    "plus": "plus",
    "refresh": "arrow.clockwise",
    "game": "gamecontroller",
    "check": "checkmark",
    "lock": "lock",
    "info": "info.circle",
    "warning": "exclamationmark.triangle",
    "close": "xmark",
    "arrow-right": "arrow.right",
    "minus": "minus",
    "trash": "trash.fill",
    "back": "chevron.left",
  ]

  private var anchoredNotice: PrismNotice? {
    context.inlineNoticeAnchor == button.id ? context.inlineNotice : nil
  }

  private var answersOnButton: Bool {
    button.answerOnButton == true && (anchoredNotice?.presentation == nil || anchoredNotice?.presentation == "control")
  }

  var body: some View {
    // Adding a card takes the place of what is done with one.
    if !(model.cardCapture != nil && button.hideDuringCapture == true) {
      let inline = answersOnButton ? nil : anchoredNotice
      VStack(spacing: 12) {
        if button.againLabel != nil, let code = model.pageCode { doorCode(code) }
        if context.noticeAboveButton, let inline { InlineNotice(notice: inline) }
        if button.size == nil { control } else { smallControl }
        if !context.noticeAboveButton, let inline { InlineNotice(notice: inline) }
      }
    }
  }

  private func doorCode(_ code: PrismPageCode) -> some View {
    VStack(spacing: 16) {
      Text(verbatim: code.title).font(.title2).frame(maxWidth: .infinity).multilineTextAlignment(.center)
      Text(verbatim: code.value).font(.system(size: 36, design: .monospaced)).tracking(4).textSelection(.enabled)
      Text(verbatim: code.expiresLabel + " " + prismDisplayClock(code.expiresAt, seconds: true)).font(.caption).foregroundStyle(.secondary)
      Text(verbatim: code.hint).font(.subheadline).foregroundStyle(.secondary)
    }.frame(maxWidth: .infinity).padding(.vertical, 12)
  }

  private func tap() {
    // The one action the client runs itself.
    if button.action == "sheet.close" {
      context.closeSheet?()
    } else if let set = button.set {
      // Moving to another screen moves the page and reshapes its bar; a quantity changes in place.
      if case .string = set.value {
        withAnimation(ClipScreens.motion) { context.setValue(set.field, set.value) }
      } else {
        context.setValue(set.field, set.value)
      }
    } else if let target = context.page.target(for: button, values: context.values) {
      context.openTarget?(target)
    } else if button.confirm != nil {
      context.confirm(button)
    } else {
      let collected = context.page.collectedPayload(for: button, values: context.values)
      context.press(button, collected)
    }
  }

  /// A `compact` pill or a round `icon` button. It dims only when it cannot be used, so the others
  /// hold still while one of them is working.
  private var smallControl: some View {
    let waiting = context.pressingId == button.id || context.waitingButtonId == button.id
    let usable = context.page.canSubmit(button, values: context.values)
    let symbol = button.icon.flatMap { Self.symbols[$0] }
    let iconOnly = button.size == "icon" && symbol != nil
    let primary = button.style == "primary"
    let foreground: Color = primary ? .white : (button.style == "destructive" ? .red : .primary)
    return Button(action: tap) {
      HStack(spacing: 6) {
        if waiting { ProgressView().controlSize(.small).tint(foreground) }
        else if let symbol { Image(systemName: symbol) }
        // Its own width even while it is still growing or shrinking into place.
        if !iconOnly { Text(verbatim: button.label).lineLimit(1).fixedSize(horizontal: true, vertical: false) }
      }
      .font(.subheadline.weight(.semibold))
      .foregroundStyle(foreground)
      .padding(.horizontal, iconOnly ? 0 : 18)
      .frame(minWidth: iconOnly ? 36 : nil, minHeight: iconOnly ? 36 : 44)
      .clipGlass(Capsule(), tint: primary ? .blue : nil)
      // A 36-point circle with a 44-point touch target.
      .contentShape(Rectangle().inset(by: iconOnly ? -4 : 0))
    }
    .buttonStyle(ClipSmallButtonStyle(dimmed: !usable))
    .disabled(context.busy || waiting || !usable)
    .accessibilityLabel(Text(verbatim: button.label))
  }

  private var control: some View {
    let note = answersOnButton && button.enabled ? anchoredNotice : nil
    let waiting = context.pressingId == button.id || context.waitingButtonId == button.id
    let off = context.busy || waiting || note != nil || !context.page.canSubmit(button, values: context.values)
    let isPrimary = button.style == "primary"
    let isDestructive = button.style == "destructive"
    let isCapsule = button.style == "capsule"
    let label = HStack(spacing: isCapsule ? 8 : 10) {
      if waiting { ProgressView() }
      else if let note { Image(systemName: noticeSymbol(note.level)) }
      else if let symbol = button.icon.flatMap({ Self.symbols[$0] }) { Image(systemName: symbol) }
      Text(verbatim: note?.body ?? (model.pageCode != nil ? button.againLabel : nil) ?? button.label)
      if button.menu != nil {
        Image(systemName: "chevron.up.chevron.down").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
      }
    }
    // Left to the button style when it has to show being disabled, which a set colour would hide.
    .modifier(ClipLabelTint(color: note.map { noticeColor($0.level) } ?? (isPrimary || off ? nil : (isDestructive ? Color.red : Color.primary))))
    return Group {
      if isCapsule {
        pressable(label.font(.subheadline.weight(.semibold)).lineLimit(1).padding(.horizontal, 6).padding(.vertical, 4))
          .modifier(ClipCapsuleStyle())
          .disabled(off)
          .frame(maxWidth: .infinity)
      } else {
        pressable(label.frame(maxWidth: .infinity).padding(.vertical, 12))
          .clipActionStyle(primary: isPrimary, destructive: isDestructive)
          .disabled(off)
      }
    }
  }

  /// A button with a `menu` opens the system menu; any other is pressed. Either takes either look.
  @ViewBuilder private func pressable(_ label: some View) -> some View {
    if let menu = button.menu {
      Menu {
        Section(menu.title) {
          ForEach(menu.options) { option in
            // A toggle is how a system menu draws the current choice with a checkmark.
            Toggle(isOn: Binding(get: { option.value == menu.selected }, set: { _ in pick(option, in: menu) })) {
              Text(verbatim: option.label)
              if let detail = option.detail { Text(verbatim: detail) }
            }
            .disabled(option.disabled == true)
          }
        }
      } label: { label }
      // A menu opened near the bottom of the screen grows upwards; the order stays the server's.
      .menuOrder(.fixed)
    } else {
      Button(action: tap) { label }
    }
  }

  private func pick(_ option: PrismPageButton.Menu.Option, in menu: PrismPageButton.Menu) {
    guard option.value != menu.selected else { return }
    let picked = button.picking(option)
    if picked.confirm != nil {
      context.confirm(picked)
    } else {
      context.press(picked, context.page.collectedPayload(for: picked, values: context.values))
    }
  }
}

private struct ClipSmallButtonStyle: ButtonStyle {
  let dimmed: Bool

  func makeBody(configuration: Configuration) -> some View {
    configuration.label.opacity(dimmed ? 0.35 : configuration.isPressed ? 0.7 : 1)
  }
}
