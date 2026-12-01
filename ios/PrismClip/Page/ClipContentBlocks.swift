import SwiftUI
import CoreImage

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
  @Environment(\.prismInSheet) private var inSheet
  let section: PrismPageSection
  let depth: Int
  let context: ClipPageContext

  var body: some View {
    let isCard = section.style == "card"
    let isItem = section.style == "item"
    let isTile = section.style == "tile"
    // A tile's only gap is the one before its controls, which the spacer below keeps.
    let content = VStack(alignment: .leading, spacing: isItem ? 4 : isTile ? 0 : 16) {
      if section.title != nil || section.subtitle != nil {
        VStack(alignment: .leading, spacing: 4) {
          if let title = section.title {
            Text(verbatim: title)
              .font(section.titleSize == "large" ? .title2.weight(.bold) : isItem ? .headline : isTile ? .subheadline.weight(.semibold) : .title3.weight(.semibold))
              // A large line carries room above its glyphs; without this the top margin looks wider than the side.
              .padding(.top, section.titleSize == "large" ? -5 : 0)
          }
          if let subtitle = section.subtitle { Text(verbatim: subtitle).font(.subheadline).foregroundStyle(.secondary) }
        }
      }
      // A tile's controls sit at its bottom end, whatever its neighbour's height.
      if isTile { Spacer(minLength: 12) }
      if !section.blocks.isEmpty {
        let blocks = ClipPageBlockList(blocks: section.blocks, depth: depth + 1, context: context)
          .environment(\.prismInCard, inCard || isCard || isTile)
        if isTile {
          VStack(alignment: .trailing, spacing: 8) { blocks }.frame(maxWidth: .infinity, alignment: .trailing)
        } else {
          blocks
        }
      }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    if isCard {
      let shape = RoundedRectangle(cornerRadius: 24, style: .continuous)
      // A floating card has to stand off the cards that scroll under it.
      if inFooter {
        // A floating card is a control surface: glass, which also blurs what scrolls under it.
        content.padding(20).clipGlass(shape, interactive: false)
      } else {
        content.padding(20).background(prismCardFill, in: shape)
      }
    } else if isTile {
      let shape = RoundedRectangle(cornerRadius: 18, style: .continuous)
      content.padding(12).frame(maxHeight: .infinity, alignment: .top)
        .background {
          // A card of its own on the page, and a shallow one inside a sheet or another card.
          if inSheet || inCard { shape.fill(Color.primary.opacity(0.03)) } else { shape.fill(prismCardFill) }
        }
        .overlay { shape.strokeBorder(Color.primary.opacity(0.07)) }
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
    case "grid":
      HStack(alignment: .top, spacing: 12) {
        ForEach(blocks) { child($0).frame(maxWidth: .infinity, maxHeight: .infinity) }
        // A lone block keeps to its column.
        if blocks.count == 1 { Color.clear.frame(maxWidth: .infinity, maxHeight: 0) }
      }
      .fixedSize(horizontal: false, vertical: true)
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

/// Cuts a swiped row off at its sides only: above and below, its controls' glass casts a shadow.
private struct PrismRowEdges: Shape {
  func path(in rect: CGRect) -> Path { Path(rect.insetBy(dx: 0, dy: -24)) }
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
      .clipShape(PrismRowEdges())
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
      .clipGlass(shape, tint: action.style == "destructive" ? .red : .blue)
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
    // Setting a quantity is done here, at once.
    if let set = action.set {
      move(to: 0)
      withAnimation(Self.settling) { context.setValue(set.field, set.value) }
      return
    }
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

private struct ClipShowTopKey: EnvironmentKey {
  static let defaultValue: ((String) -> Void)? = nil
}

extension EnvironmentValues {
  /// Scrolls the page until the block of this id starts at the top.
  fileprivate var prismShowTop: ((String) -> Void)? {
    get { self[ClipShowTopKey.self] }
    set { self[ClipShowTopKey.self] = newValue }
  }
}

/// On a page's scroll view, so that a screen further down can bring itself back to its start.
struct ClipScreenScroll: ViewModifier {
  func body(content: Content) -> some View {
    ScrollViewReader { reader in
      content
        .coordinateSpace(name: ClipScreens.viewport)
        .environment(\.prismShowTop) { id in
          withAnimation(ClipScreens.motion) { reader.scrollTo(id, anchor: .top) }
        }
    }
  }
}

/// The screens of one page, moved between by buttons. Each keeps a side to slide to and from: the
/// first the start, the others the end.
struct ClipScreens: View {
  let segments: PrismPageSegments
  let depth: Int
  let context: ClipPageContext
  @Environment(\.prismShowTop) private var showTop
  /// Whether where the screens start has been scrolled past.
  @State private var scrolledPast = false

  static let viewport = "prism-page-viewport"
  static var motion: Animation { .spring(response: 0.42, dampingFraction: 0.86) }

  /// The screen leaving is gone before the one arriving is much there, so the two never read as one.
  private static func side(_ x: CGFloat) -> AnyTransition {
    let slide = AnyTransition.offset(x: x)
    return .asymmetric(
      insertion: slide.combined(with: .opacity.animation(.easeOut(duration: 0.22).delay(0.05))),
      removal: slide.combined(with: .opacity.animation(.easeOut(duration: 0.1))))
  }

  var body: some View {
    // Both are here while one takes the other's place.
    ZStack(alignment: .top) {
      if let shown = context.page.pickedTab(segments, values: context.values) {
        VStack(alignment: .leading, spacing: 28) {
          ClipPageBlockList(blocks: shown.blocks, depth: depth + 1, context: context)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .id(shown.id)
        .transition(Self.side(shown.id == segments.items.first?.id ? -48 : 48))
      }
    }
    .id(segments.id)
    .background(GeometryReader { proxy in
      Color.clear.onChange(of: proxy.frame(in: .named(Self.viewport)).minY < 0, initial: true) { _, past in scrolledPast = past }
    })
    // A screen is read from its start, wherever the last one had been scrolled to.
    .onChange(of: context.page.pickedTab(segments, values: context.values)?.id) {
      if scrolledPast { showTop?(segments.id) }
    }
  }
}

/// Tabs over what is shown. Picking one reads it in place of the current level.
struct ClipSegmentsBlock: View {
  let segments: PrismPageSegments
  let depth: Int
  let context: ClipPageContext

  var body: some View {
    if segments.style == "screens" { ClipScreens(segments: segments, depth: depth, context: context) }
    else { tabs }
  }

  private var tabs: some View {
    let shown = context.page.pickedTab(segments, values: context.values)
    return VStack(alignment: .leading, spacing: 24) {
      ClipSegmentedControl(
        segments: segments.items.map { ClipSegment(id: $0.id, label: $0.label) },
        selected: shown?.id ?? segments.selected
      ) { context.setValue(segments.id, .string($0)) }
      // Already here: picking a tab reads nothing.
      if let shown { ClipPageBlockList(blocks: shown.blocks, depth: depth + 1, context: context) }
    }
  }
}

/// A round add button which grows into "− count +". Changing it asks nobody.
struct ClipStepperBlock: View {
  let stepper: PrismPageStepper
  let context: ClipPageContext

  var body: some View {
    let held = context.page.quantity(of: stepper.id, in: context.values)
    HStack(spacing: 6) {
      if held > 0 {
        button("minus", label: stepper.removeLabel, primary: false, usable: true) { set(held - 1) }
        Text(verbatim: String(held))
          .font(.body.weight(.semibold).monospacedDigit())
          .frame(minWidth: 28)
          .contentTransition(.numericText())
      }
      button("plus", label: stepper.addLabel, primary: true, usable: held < stepper.max) { set(held + 1) }
    }
    .fixedSize(horizontal: true, vertical: false)
    .animation(.snappy, value: held)
    .sensoryFeedback(.selection, trigger: held)
  }

  private func set(_ quantity: Int) { context.setValue(stepper.id, .number(Double(quantity))) }

  private func button(_ symbol: String, label: String, primary: Bool, usable: Bool, action: @escaping () -> Void) -> some View {
    Button(action: action) {
      Image(systemName: symbol)
        .font(.subheadline.weight(.semibold))
        .foregroundStyle(primary ? Color.white : Color.primary)
        .frame(width: 36, height: 36)
        .clipGlass(Circle(), tint: primary ? .blue : nil)
        // A 36-point circle with a 44-point touch target.
        .contentShape(Rectangle().inset(by: -4))
    }
    .buttonStyle(.plain)
    .opacity(usable ? 1 : 0.35)
    .disabled(context.busy || !usable)
    .accessibilityLabel(Text(verbatim: label))
  }
}

/// What the page's quantities add up to, drawn like the text of one entry.
struct ClipTallyBlock: View {
  let tally: PrismPageTally
  let context: ClipPageContext

  var body: some View {
    let total = context.page.total(of: tally, values: context.values)
    VStack(alignment: .leading, spacing: 4) {
      Text(verbatim: total.title).font(.headline).contentTransition(.numericText())
      if let subtitle = total.subtitle { Text(verbatim: subtitle).font(.subheadline).foregroundStyle(.secondary) }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .animation(.snappy, value: total.title)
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

/// One code at a time. Which one is shown stays here: picking reads nothing and leaves the form alone.
struct ClipQrBlock: View {
  let qr: PrismPageQr
  @State private var picked: String?

  private static let renderer = CIContext()
  private static let codeSide: CGFloat = 176

  private var shown: PrismPageQr.Item? { qr.items.first { $0.id == picked } ?? qr.items.first }

  private static func bitmap(_ value: String) -> UIImage? {
    guard let filter = CIFilter(name: "CIQRCodeGenerator") else { return nil }
    filter.setValue(Data(value.utf8), forKey: "inputMessage")
    filter.setValue("M", forKey: "inputCorrectionLevel")
    guard let output = filter.outputImage?.transformed(by: CGAffineTransform(scaleX: 8, y: 8)),
          let image = renderer.createCGImage(output, from: output.extent) else { return nil }
    return UIImage(cgImage: image)
  }

  var body: some View {
    if let shown {
      VStack(spacing: 14) {
        if qr.items.count == 1 {
          Text(verbatim: shown.label).font(.subheadline.weight(.semibold))
        }
        // A code is square: the choices stack in the room beside it, no taller than it, and scroll past that.
        HStack(spacing: 12) {
          if qr.items.count > 1 {
            ClipQrChoices(items: qr.items, selected: shown.id, height: Self.codeSide + 20) { picked = $0 }
              .frame(maxWidth: 144)
              // As tall as the code card beside it: the code and its padding.
              .frame(height: Self.codeSide + 20)
          }
          if let image = Self.bitmap(shown.value) {
            // A code is read dark on light, in either appearance.
            Image(uiImage: image).interpolation(.none).resizable().scaledToFit()
              .frame(width: Self.codeSide, height: Self.codeSide)
              .padding(10)
              .background(Color.white, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
              .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(Color.primary.opacity(0.08)))
              .accessibilityLabel(Text(verbatim: shown.label))
          }
        }
        .fixedSize(horizontal: false, vertical: true)
        if let caption = qr.caption {
          Text(verbatim: caption).font(.caption).foregroundStyle(.secondary).multilineTextAlignment(.center)
        }
      }
      .frame(maxWidth: .infinity)
    }
  }
}

/// The choices between receiving codes: pills stacked in a column, the picked one filled with its own
/// colour. They scroll when more of them than the column's height holds.
private struct ClipQrChoices: View {
  let items: [PrismPageQr.Item]
  let selected: String
  /// The column's height: a few pills centre in it, more of them scroll.
  let height: CGFloat
  let choose: (String) -> Void

  private static let fallback = Color(red: 0.39, green: 0.39, blue: 0.4)
  private static let fade: CGFloat = 26

  /// Where the pills are inside the column, to tell which edge has more behind it.
  @State private var content = CGRect.zero
  private var moreAbove: Bool { content.minY < -1 }
  private var moreBelow: Bool { content.maxY > height + 1 }

  private static func tint(_ hex: String?) -> Color {
    guard let hex, hex.count == 7, hex.hasPrefix("#"), let value = UInt32(hex.dropFirst(), radix: 16) else { return fallback }
    return Color(red: Double(value >> 16 & 255) / 255, green: Double(value >> 8 & 255) / 255, blue: Double(value & 255) / 255)
  }

  var body: some View {
    // Pills that fit are left unclipped: a scroll view and its fade would cut their glass off square.
    ViewThatFits(in: .vertical) {
      VStack(spacing: 6) { ForEach(items) { pill($0) } }
      scrolling
    }
    .frame(maxHeight: .infinity)
    .animation(.snappy, value: selected)
    .sensoryFeedback(.selection, trigger: selected)
  }

  private var scrolling: some View {
    ScrollViewReader { reader in
      ScrollView(.vertical, showsIndicators: false) {
        VStack(spacing: 6) {
          ForEach(items) { item in pill(item).id(item.id) }
        }
        .frame(maxWidth: .infinity, minHeight: height - 4)
        // Room for the outline, which the scroll view would cut.
        .padding(2)
        .onGeometryChange(for: CGRect.self) { $0.frame(in: .named("qr-choices")) } action: { content = $0 }
      }
      .coordinateSpace(name: "qr-choices")
      // An edge with more behind it fades out, so the cut-off pill reads as scrolling rather than clipped.
      .mask(
        LinearGradient(stops: [
          .init(color: moreAbove ? .clear : .black, location: 0),
          .init(color: .black, location: moreAbove ? Self.fade / height : 0),
          .init(color: .black, location: moreBelow ? 1 - Self.fade / height : 1),
          .init(color: moreBelow ? .clear : .black, location: 1),
        ], startPoint: .top, endPoint: .bottom)
        .animation(.easeOut(duration: 0.2), value: moreAbove)
        .animation(.easeOut(duration: 0.2), value: moreBelow))
      .scrollBounceBehavior(.basedOnSize)
      .onChange(of: selected) { withAnimation(.snappy) { reader.scrollTo(selected) } }
    }
  }

  private func pill(_ item: PrismPageQr.Item) -> some View {
    let on = item.id == selected
    let tint = Self.tint(item.color)
    return Button {
      if !on { choose(item.id) }
    } label: {
      HStack(spacing: 6) {
        Circle().fill(on ? Color.white : tint).frame(width: 7, height: 7)
        Text(verbatim: item.label).font(.subheadline.weight(on ? .semibold : .regular)).lineLimit(1).minimumScaleFactor(0.8)
      }
      .frame(maxWidth: .infinity, minHeight: 40)
      .foregroundStyle(on ? Color.white : Color.primary)
      .clipGlass(Capsule(), tint: on ? tint : nil)
      .contentShape(Capsule())
    }
    .buttonStyle(.plain)
    .accessibilityAddTraits(on ? .isSelected : [])
  }
}
