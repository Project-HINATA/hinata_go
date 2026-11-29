import SwiftUI

struct ClipTextBlock: View {
  let text: String
  let style: String?
  let level: String?

  var body: some View {
    if style == "heading" {
      let color: Color? = level == "error" ? .red : (level == "muted" ? .secondary : nil)
      Text(verbatim: text).font(.title2).modifier(ClipLabelTint(color: color))
        .frame(maxWidth: .infinity).multilineTextAlignment(.center)
    } else if level == "error" {
      Text(verbatim: text).font(style == "caption" ? .caption : (style == "body" ? .body : .subheadline)).foregroundStyle(.red)
    } else if style == "body" {
      Text(verbatim: text).font(.body)
        .foregroundStyle(level == "muted" ? .secondary : .primary)
        .multilineTextAlignment(.leading)
    } else if style == "count" {
      Text(verbatim: text).font(.body.weight(.semibold)).monospacedDigit().frame(minWidth: 28)
    } else if style == "caption" {
      Text(verbatim: text).font(.caption).foregroundStyle(.secondary).multilineTextAlignment(.leading)
    } else {
      Text(verbatim: text).font(.subheadline).foregroundStyle(.secondary)
        .frame(maxWidth: .infinity).multilineTextAlignment(.center)
    }
  }
}

/// Set under the page's footer, which floats over the end of the page.
private struct PrismInFooterKey: EnvironmentKey {
  static let defaultValue = false
}

extension EnvironmentValues {
  var prismInFooter: Bool {
    get { self[PrismInFooterKey.self] }
    set { self[PrismInFooterKey.self] = newValue }
  }
}

struct ClipSectionBlock: View {
  @Environment(\.prismInFooter) private var inFooter
  @Environment(\.prismInCard) private var inCard
  let section: PrismPageSection
  let depth: Int
  let context: ClipPageContext

  var body: some View {
    let isCard = section.style == "card"
    let isItem = section.style == "item"
    let content = VStack(alignment: .leading, spacing: isItem ? 4 : 16) {
      if section.title != nil || section.subtitle != nil {
        VStack(alignment: .leading, spacing: 4) {
          if let title = section.title {
            Text(verbatim: title)
              .font(section.titleSize == "large" ? .title2.weight(.bold) : isItem ? .headline : .title3.weight(.semibold))
              // A large line carries room above its glyphs; without this the top margin looks wider than the side.
              .padding(.top, section.titleSize == "large" ? -5 : 0)
          }
          if let subtitle = section.subtitle { Text(verbatim: subtitle).font(.subheadline).foregroundStyle(.secondary) }
        }
      }
      if !section.blocks.isEmpty {
        ClipPageBlockList(blocks: section.blocks, depth: depth + 1, context: context)
          .environment(\.prismInCard, inCard || isCard)
      }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    if isCard {
      let shape = RoundedRectangle(cornerRadius: 24, style: .continuous)
      // A floating card has to stand off the cards that scroll under it.
      content.padding(20).background {
        shape.fill(prismCardFill)
          .shadow(color: .black.opacity(inFooter ? 0.14 : 0), radius: 15, y: 6)
      }
      .overlay { if inFooter { shape.strokeBorder(Color.primary.opacity(0.07)) } }
    } else {
      content
    }
  }
}

struct ClipRowBlock: View {
  let row: PrismPageRow
  let depth: Int
  let context: ClipPageContext

  var body: some View {
    if let swipe = row.swipe {
      ClipSwipeRow(action: swipe, context: context) { laidOut }
    } else {
      laidOut
    }
  }

  @ViewBuilder private var laidOut: some View {
    let blocks = row.blocks.filter(context.shows)
    switch row.layout {
    case "inline":
      HStack(alignment: .center, spacing: 6) {
        ForEach(blocks) { child($0) }
      }
      .fixedSize(horizontal: true, vertical: false)
    case "trailing":
      HStack(alignment: .center, spacing: 12) {
        ForEach(blocks) { block in
          if block.id == blocks.last?.id {
            child(block).fixedSize(horizontal: true, vertical: false)
          } else {
            child(block).frame(maxWidth: .infinity, alignment: .leading)
          }
        }
      }
    default:
      HStack(alignment: .top, spacing: 12) {
        ForEach(blocks) { child($0).frame(maxWidth: .infinity) }
      }
    }
  }

  private func child(_ block: PrismPageBlock) -> some View {
    ClipPageBlockView(block: block, depth: depth + 1, context: context)
  }
}

extension Notification.Name {
  /// Sent by the row being swiped, so that only one stays open.
  fileprivate static let prismRowSwiping = Notification.Name("prismRowSwiping")
}

/// A row with an action behind it, uncovered by swiping the row towards its start.
private struct ClipSwipeRow<Content: View>: View {
  @Environment(\.prismInCard) private var inCard
  let action: PrismPageButton
  let context: ClipPageContext
  @ViewBuilder let content: Content
  @State private var id = UUID()
  /// How far the row has been pulled towards its start.
  @State private var travel: Double = 0
  /// Where the row already was when this swipe began; nil while no finger is on it.
  @State private var from: Double? = nil
  @State private var width: Double = 320
  @State private var running = false

  private static var settling: Animation { .spring(response: 0.34, dampingFraction: 0.82) }
  private var usable: Bool { !running && !context.busy && context.page.canSubmit(action, values: context.values) }

  var body: some View {
    // Out to the card's edges, so the row leaves the card rather than stopping short of it.
    let bleed: CGFloat = inCard ? 20 : 0
    let state = running ? (shown: width, armed: true) : PrismSwipe.offset(travel: travel, width: width)
    content
      .frame(maxWidth: .infinity, alignment: .leading)
      // Room above and below, so the uncovered action is taller than the text.
      .padding(.horizontal, bleed).padding(.vertical, 6)
      // A tap on an open row only closes it.
      .overlay { if travel > 0 { Color.clear.contentShape(Rectangle()).onTapGesture { move(to: 0) } } }
      .offset(x: -state.shown)
      .overlay(alignment: .trailing) { uncovered(shown: state.shown, armed: state.armed) }
      .contentShape(Rectangle())
      .modifier(PrismSwipeGesture(changed: drag, ended: lift))
      .background(GeometryReader { proxy in
        Color.clear.onChange(of: proxy.size.width, initial: true) { width = proxy.size.width }
      })
      .clipped()
      .padding(.horizontal, -bleed).padding(.vertical, -6)
      // A tap in the hand when letting go starts to mean running it.
      .sensoryFeedback(.impact(weight: .medium), trigger: state.armed) { _, armed in armed && !running }
      .onReceive(NotificationCenter.default.publisher(for: .prismRowSwiping)) { note in
        if note.object as? UUID != id, travel != 0 { move(to: 0) }
      }
      .accessibilityAction(named: Text(verbatim: action.label)) { run() }
  }

  /// The action, as wide as the room the row has left for it.
  private func uncovered(shown: Double, armed: Bool) -> some View {
    let room = max(0, shown - 12)
    let shape = RoundedRectangle(cornerRadius: 18, style: .continuous)
    return Button(action: run) {
      VStack(spacing: 2) {
        if running { ProgressView().controlSize(.small).tint(.white) }
        else if let symbol = action.icon.flatMap({ ClipButtonBlock.symbols[$0] }) { Image(systemName: symbol).font(.body) }
        Text(verbatim: action.label).font(.caption2.weight(.semibold)).lineLimit(1)
      }
      .fixedSize()
      .opacity(min(1, max(0, (room - 28) / 28)))
      // Letting go now runs it: the picture moves to where the pull came from.
      .padding(.leading, armed ? 24 : 0)
      .frame(width: room, alignment: armed ? .leading : .center)
      .frame(maxHeight: .infinity)
      .foregroundStyle(.white)
      .background(action.style == "destructive" ? Color.red : Color.blue, in: shape)
      .clipShape(shape)
      .contentShape(shape)
    }
    .buttonStyle(.plain)
    .opacity(room > 0 ? 1 : 0)
    .padding(.trailing, 12)
    .accessibilityHidden(travel <= 0)
    .accessibilityLabel(Text(verbatim: action.label))
  }

  private func move(to target: Double) {
    withAnimation(Self.settling) { travel = target }
  }

  private func drag(_ translation: Double) {
    guard !running else { return }
    let start = from ?? max(travel, 0)
    if from == nil {
      from = start
      NotificationCenter.default.post(name: .prismRowSwiping, object: id)
    }
    // Short enough to follow the finger, long enough to smooth the catching up.
    withAnimation(.interactiveSpring(response: 0.18, dampingFraction: 0.9)) { travel = start - translation }
  }

  /// `translation` is nil when the system took the touch away.
  private func lift(_ translation: Double?, _ velocity: Double) {
    guard let start = from else { return }
    from = nil
    guard let translation else { move(to: 0); return }
    switch PrismSwipe.settle(travel: start - translation, velocity: -velocity, width: width) {
    case .run: run()
    case .open: move(to: PrismSwipe.open)
    case .closed: move(to: 0)
    }
  }

  private func run() {
    // Something else under way: leave the button showing, to be pressed again.
    guard usable else { move(to: PrismSwipe.open); return }
    let collected = context.page.collectedPayload(for: action, values: context.values)
    withAnimation(Self.settling) { running = true }
    Task {
      await context.pressAndWait(action, collected)
      // The row is gone if the action took it away; otherwise it comes back.
      withAnimation(Self.settling) { running = false; travel = 0 }
    }
  }
}

/// A sideways pull on a row, leaving up and down to the scroll view. `changed` gives how far it has
/// gone, `ended` that and its speed, or nil for a touch the system took away.
private struct PrismSwipeGesture: ViewModifier {
  let changed: (Double) -> Void
  let ended: (Double?, Double) -> Void
  /// Before iOS 18: whether the drag under way is sideways, once it has moved enough to tell.
  @State private var sideways: Bool? = nil
  @GestureState private var dragging = false

  func body(content: Content) -> some View {
    if #available(iOS 18.0, *) {
      content.gesture(PrismSidewaysPan(changed: changed, ended: ended))
    } else {
      content
        .simultaneousGesture(
          DragGesture(minimumDistance: 16)
            .updating($dragging) { _, state, _ in state = true }
            .onChanged { value in
              if sideways == nil { sideways = abs(value.translation.width) > abs(value.translation.height) }
              if sideways == true { changed(value.translation.width) }
            }
            .onEnded { value in
              if sideways == true { ended(value.translation.width, value.velocity.width) }
              sideways = nil
            }
        )
        // A drag the scroll view takes over never ends.
        .onChange(of: dragging) {
          guard !dragging else { return }
          Task { @MainActor in
            if sideways == true { ended(nil, 0) }
            sideways = nil
          }
        }
    }
  }
}

/// A pan that only ever begins sideways, so scrolling starting on a row stays the scroll view's.
@available(iOS 18.0, *)
private struct PrismSidewaysPan: UIGestureRecognizerRepresentable {
  let changed: (Double) -> Void
  let ended: (Double?, Double) -> Void

  final class Coordinator: NSObject, UIGestureRecognizerDelegate {
    func gestureRecognizerShouldBegin(_ recognizer: UIGestureRecognizer) -> Bool {
      guard let pan = recognizer as? UIPanGestureRecognizer else { return true }
      let velocity = pan.velocity(in: pan.view)
      return abs(velocity.x) > abs(velocity.y)
    }
  }

  func makeCoordinator(converter: CoordinateSpaceConverter) -> Coordinator { Coordinator() }

  func makeUIGestureRecognizer(context: Context) -> UIPanGestureRecognizer {
    let pan = UIPanGestureRecognizer()
    pan.delegate = context.coordinator
    return pan
  }

  func handleUIGestureRecognizerAction(_ pan: UIPanGestureRecognizer, context: Context) {
    let translation = pan.translation(in: pan.view).x
    switch pan.state {
    case .began, .changed: changed(translation)
    case .ended: ended(translation, pan.velocity(in: pan.view).x)
    case .cancelled, .failed: ended(nil, 0)
    default: break
    }
  }
}

struct ClipKeyValueBlock: View {
  let kv: PrismPageKeyValue

  var body: some View {
    VStack(spacing: 0) {
      ForEach(Array(kv.items.enumerated()), id: \.offset) { index, item in
        if index > 0 { Divider() }
        let iconName = symbol(for: item.icon)
        let badgeText = item.badge.flatMap { $0.isEmpty ? nil : $0 }
        if iconName != nil || badgeText != nil {
          let badgeColor = color(item.badgeTone ?? item.tone)
          HStack(alignment: .center, spacing: 14) {
            if let iconName {
              Image(systemName: iconName)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(badgeColor)
                .frame(width: 38, height: 38)
                .background(badgeColor.opacity(0.12), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                .accessibilityHidden(true)
            }
            VStack(alignment: .leading, spacing: 6) {
              Text(verbatim: item.label)
                .font(.body.weight(.medium))
                .foregroundStyle(.primary)
              if let badgeText {
                Text(verbatim: badgeText)
                  .font(.caption.weight(.semibold))
                  .foregroundStyle(badgeColor)
                  .padding(.horizontal, 9)
                  .padding(.vertical, 3)
                  .background(badgeColor.opacity(0.12), in: Capsule())
              }
            }
            Spacer(minLength: 12)
            Text(verbatim: item.value)
              .font(.headline.weight(item.tone == "muted" ? .regular : .semibold))
              .monospacedDigit()
              .foregroundStyle(color(item.tone))
              .multilineTextAlignment(.trailing)
          }
          .padding(.vertical, 18)
        } else {
          HStack(alignment: .firstTextBaseline, spacing: 12) {
            Text(verbatim: item.label).font(.subheadline).foregroundStyle(.secondary)
            Spacer(minLength: 12)
            Text(verbatim: item.value)
              .font(.subheadline.weight(item.tone == "muted" ? .regular : .semibold))
              .monospacedDigit()
              .foregroundStyle(color(item.tone))
              .multilineTextAlignment(.trailing)
          }
          .padding(.vertical, 18)
        }
      }
    }
  }

  private func symbol(for icon: String?) -> String? {
    switch icon {
    case "wallet": return "wallet.pass.fill"
    case "gift": return "gift.fill"
    case "coins": return "banknote.fill"
    case "coupon": return "ticket.fill"
    case "pass": return "checkmark.seal.fill"
    case "ticket": return "tag.fill"
    case "asset": return "sparkles"
    default: return nil
    }
  }

  private func color(_ tone: String?) -> Color {
    switch tone {
    case "muted": return .secondary
    case "accent": return .blue
    case "success": return .green
    case "warning": return .orange
    case "error": return .red
    case "purple": return .purple
    default: return .primary
    }
  }
}

struct ClipBannerBlock: View {
  let banner: PrismPageBanner

  var body: some View {
    let level = banner.level ?? "info"
    let tint = color(level)
    HStack(alignment: .top, spacing: 12) {
      Image(systemName: noticeSymbol(level)).font(.title3).foregroundStyle(tint)
      VStack(alignment: .leading, spacing: 4) {
        if let title = banner.title { Text(verbatim: title).font(.subheadline.weight(.semibold)) }
        Text(verbatim: banner.body).font(.subheadline).foregroundStyle(.primary.opacity(0.85))
      }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .padding(16)
    .background(tint.opacity(0.1), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(tint.opacity(0.2)))
  }

  private func color(_ level: String) -> Color {
    switch level {
    case "success": return .green
    case "warning": return .orange
    case "error": return .red
    default: return .blue
    }
  }
}

struct ClipImageBlock: View {
  @EnvironmentObject private var model: MachineLoginViewModel
  let image: PrismPageImage

  var body: some View {
    if let url = PrismPage.resolveImageURL(image.url, origin: model.api.baseURL) {
      if let ratio = image.aspectRatio, ratio > 0 {
        AsyncImage(url: url) { phase in
          switch phase {
          case .success(let loaded): loaded.resizable().scaledToFill()
          case .empty: Color.primary.opacity(0.04)
          default: EmptyView()
          }
        }
        .frame(maxWidth: .infinity)
        .aspectRatio(CGFloat(ratio), contentMode: .fit)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .accessibilityLabel(Text(verbatim: image.alt ?? ""))
      } else {
        AsyncImage(url: url) { phase in
          switch phase {
          case .success(let loaded): loaded.resizable().scaledToFit()
          case .empty: Color.primary.opacity(0.04).frame(height: 160)
          default: EmptyView()
          }
        }
        .frame(maxWidth: .infinity)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .accessibilityLabel(Text(verbatim: image.alt ?? ""))
      }
    }
  }
}

/// A `status` text: the page's one state, drawn as the App Clip's own expired and failed pages are.
struct ClipStatusBlock: View {
  let status: PrismPageStatus

  /// The server names what the state is; the picture for it is this platform's own.
  private var symbol: String {
    switch status.icon {
    case "blocked": "nosign"
    case "waiting": "hourglass"
    case "scan": "wave.3.right.circle"
    case "empty": "tray"
    case "unavailable": "exclamationmark.triangle"
    case "receipt": "doc.text"
    case "wallet": "wallet.pass"
    case "identity": "person.text.rectangle"
    case "options": "slider.horizontal.3"
    case "success": "checkmark.circle"
    default: "info.circle"
    }
  }

  var body: some View {
    ClipStatusMessage(
      titleText: Text(verbatim: status.text),
      message: status.detail,
      symbol: symbol,
      tint: status.level == "error" ? .red : (status.icon == "success" ? .green : nil),
      quiet: status.level == "muted"
    )
    .frame(maxWidth: .infinity)
  }
}

/// Tabs over what is shown. Picking one reads it in place of the current level.
struct ClipSegmentsBlock: View {
  let segments: PrismPageSegments
  let context: ClipPageContext

  /// A tab being read is already the picked one; the page under it changes when it arrives.
  private var shown: String {
    context.pendingTab.flatMap { target in segments.items.first { $0.open == target }?.id } ?? segments.selected
  }

  var body: some View {
    ClipSegmentedControl(
      segments: segments.items.map { ClipSegment(id: $0.id, label: $0.label) },
      selected: shown,
      enabled: !context.busy
    ) { id in
      if id != shown, let item = segments.items.first(where: { $0.id == id }) { context.replaceTarget?(item.open) }
    }
  }
}

struct ClipCopyBlock: View {
  let copy: PrismPageCopy
  @State private var copied = false

  var body: some View {
    VStack(alignment: .leading, spacing: 10) {
      HStack(spacing: 12) {
        if let title = copy.title {
          Text(verbatim: title).font(.caption.weight(.semibold)).foregroundStyle(.secondary)
        }
        Spacer(minLength: 0)
        Button {
          UIPasteboard.general.string = copy.text
          copied = true
        } label: {
          Label(copied ? copy.copiedLabel : copy.copyLabel, systemImage: copied ? "checkmark" : "doc.on.doc")
            .font(.caption.weight(.semibold))
        }
        .buttonStyle(.bordered)
        .buttonBorderShape(.capsule)
      }
      Text(verbatim: copy.text).font(.subheadline).textSelection(.enabled)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
    .padding(16)
    .background(prismCardFill, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    .task(id: copied) {
      guard copied else { return }
      do { try await Task.sleep(nanoseconds: 1_800_000_000) } catch { return }
      copied = false
    }
  }
}

struct ClipLinksBlock: View {
  let links: PrismPageLinks

  var body: some View {
    VStack(alignment: .leading, spacing: 8) {
      if let title = links.title {
        Text(verbatim: title).font(.caption.weight(.semibold)).foregroundStyle(.secondary).padding(.horizontal, 4)
      }
      ForEach(links.items) { item in
        if let address = item.web {
          Link(destination: address) {
            HStack(spacing: 12) {
              Text(verbatim: item.label).font(.subheadline.weight(.medium)).foregroundStyle(.primary)
                .multilineTextAlignment(.leading)
              Spacer(minLength: 0)
              Image(systemName: "arrow.up.right").font(.caption).foregroundStyle(.secondary)
            }
            .padding(.horizontal, 16).padding(.vertical, 14)
            .background(prismCardFill, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
          }
        }
      }
    }
    .padding(.top, 8)
  }
}
