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
    } else if style == "caption" {
      Text(verbatim: text).font(.caption).foregroundStyle(.secondary).multilineTextAlignment(.leading)
    } else {
      Text(verbatim: text).font(.subheadline).foregroundStyle(.secondary)
        .frame(maxWidth: .infinity).multilineTextAlignment(.center)
    }
  }
}

struct ClipSectionBlock: View {
  @Environment(\.prismInCard) private var inCard
  let section: PrismPageSection
  let depth: Int
  let context: ClipPageContext

  var body: some View {
    let isCard = section.style == "card"
    let content = VStack(alignment: .leading, spacing: 16) {
      if section.title != nil || section.subtitle != nil {
        VStack(alignment: .leading, spacing: 4) {
          if let title = section.title { Text(verbatim: title).font(.title3.weight(.semibold)) }
          if let subtitle = section.subtitle { Text(verbatim: subtitle).font(.subheadline).foregroundStyle(.secondary) }
        }
      }
      ClipPageBlockList(blocks: section.blocks, depth: depth + 1, context: context)
        .environment(\.prismInCard, inCard || isCard)
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    if isCard {
      content.padding(20).background(prismCardFill, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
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
    HStack(alignment: .top, spacing: 12) {
      ForEach(row.blocks.filter(context.shows)) { child in
        ClipPageBlockView(block: child, depth: depth + 1, context: context)
          .frame(maxWidth: .infinity)
      }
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
    .animation(.snappy, value: selected)
    .sensoryFeedback(.selection, trigger: selected)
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
      .background(on ? tint : Color.clear, in: Capsule())
      .overlay(Capsule().strokeBorder(Color.primary.opacity(on ? 0 : 0.15)))
      .contentShape(Capsule())
    }
    .buttonStyle(.plain)
    .accessibilityAddTraits(on ? .isSelected : [])
  }
}
