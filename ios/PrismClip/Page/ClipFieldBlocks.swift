import PhotosUI
import SwiftUI

struct ClipInputBlock: View {
  @EnvironmentObject private var model: MachineLoginViewModel
  let input: PrismPageInput
  let context: ClipPageContext
  /// What the field shows. It has its own copy because a `TextField` keeps showing what was typed
  /// when its binding refuses part of it, so the limit has to be written back into the field.
  @State private var text = ""

  private var current: String { context.page.stringValue(for: input.id, in: context.values) }

  var body: some View {
    VStack(alignment: .leading, spacing: 8) {
      if let label = input.label {
        Text(verbatim: label).font(.subheadline.weight(.medium)).foregroundStyle(.secondary)
      }
      TextField(input.placeholder ?? "", text: $text)
        .keyboardType(input.inputType == "number" ? .decimalPad : .default)
        .textInputAutocapitalization(.never)
        .autocorrectionDisabled()
        .submitLabel(.done)
        .onSubmit { submitOnReturn() }
        .padding(.horizontal, 16).padding(.vertical, 15)
        .background(prismCardFill, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .disabled(context.busy || input.enabled == false)
        .onChange(of: text) {
          if let limit = input.maxLength, limit > 0, text.count > limit { text = String(text.prefix(limit)) }
          else if text != current { context.setValue(input.id, .string(text)) }
        }
        // The page can set the value too: its first read, or a field coming back.
        .onChange(of: current, initial: true) { if text != current { text = current } }
      if context.inlineNoticeAnchor == input.id, let notice = context.inlineNotice { InlineNotice(notice: notice) }
      if let helper = input.helperText {
        Text(verbatim: helper).font(.caption).foregroundStyle(.secondary)
      }
    }
  }

  private func submitOnReturn() {
    let matching = context.page.allBlocks().compactMap { block -> PrismPageButton? in
      guard case .button(let button) = block,
            button.collect?.contains(input.id) == true else { return nil }
      return button
    }
    guard matching.count == 1, let button = matching.first else { return }
    guard !context.busy && context.page.canSubmit(button, values: context.values) else { return }
    if button.confirm != nil {
      context.confirm(button)
    } else {
      context.press(button, context.page.collectedPayload(for: button, values: context.values))
    }
  }
}

struct ClipSelectBlock: View {
  @EnvironmentObject private var model: MachineLoginViewModel
  let select: PrismPageSelect
  let context: ClipPageContext

  private var selected: String { context.page.stringValue(for: select.id, in: context.values) }
  private func isDisabled(_ option: PrismPageSelect.Option) -> Bool {
    context.busy || select.enabled == false || option.disabled == true
  }

  var body: some View {
    if !select.options.isEmpty {
      VStack(alignment: .leading, spacing: 8) {
        if let label = select.label {
          Text(verbatim: label).font(.subheadline.weight(.medium)).foregroundStyle(.secondary)
        }
        if select.style == "segmented" { segments } else { list }
      }
    }
  }

  private var segments: some View {
    ClipSegmentedControl(
      segments: select.options.map {
        ClipSegment(id: $0.value, label: $0.label, enabled: $0.disabled != true)
      },
      selected: selected,
      enabled: !context.busy && select.enabled != false
    ) { context.setValue(select.id, .string($0)) }
  }

  private var list: some View {
    VStack(spacing: 0) {
      ForEach(Array(select.options.enumerated()), id: \.element.id) { index, option in
        if index > 0 { Divider().padding(.leading, 18) }
        let on = option.value == selected
        choice(option, on: on) {
          HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
              Text(verbatim: option.label).font(.body.weight(.medium)).foregroundStyle(.primary)
              if let detail = option.detail {
                Text(verbatim: detail).font(.caption).foregroundStyle(.secondary)
              }
            }
            Spacer(minLength: 0)
            Image(systemName: on ? "checkmark.circle.fill" : "circle")
              .font(.title3)
              .foregroundStyle(on ? Color.blue : Color.secondary.opacity(0.45))
          }
          .padding(.horizontal, 18).padding(.vertical, 14)
          .frame(maxWidth: .infinity, minHeight: 56, alignment: .leading)
          .background(on ? Color.blue.opacity(0.06) : .clear)
          .contentShape(Rectangle())
        }
      }
    }
    .background(prismCardFill, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
  }

  private func choice<Label: View>(_ option: PrismPageSelect.Option, on: Bool, @ViewBuilder label: () -> Label) -> some View {
    Button { context.setValue(select.id, .string(option.value)) } label: { label() }
      .buttonStyle(.plain)
      .disabled(isDisabled(option))
      .opacity(isDisabled(option) ? 0.45 : 1)
      .accessibilityAddTraits(on ? .isSelected : [])
  }
}

struct ClipToggleBlock: View {
  @EnvironmentObject private var model: MachineLoginViewModel
  let toggle: PrismPageToggle
  let context: ClipPageContext

  var body: some View {
    let binding = Binding<Bool>(
      get: { context.page.boolValue(for: toggle.id, in: context.values) },
      set: { context.setValue(toggle.id, .bool($0)) }
    )
    Toggle(isOn: binding) {
      VStack(alignment: .leading, spacing: 2) {
        Text(verbatim: toggle.label).font(.body)
        if let description = toggle.description {
          Text(verbatim: description).font(.caption).foregroundStyle(.secondary)
        }
      }
    }
    .disabled(context.busy || toggle.enabled == false)
  }
}

struct ClipConsentBlock: View {
  @EnvironmentObject private var model: MachineLoginViewModel
  let id: String
  let text: String
  let context: ClipPageContext

  var body: some View {
    let ticked = context.page.boolValue(for: id, in: context.values)
    VStack(alignment: .leading, spacing: 8) {
    Button { context.setValue(id, .bool(!ticked)) } label: {
      HStack(alignment: .top, spacing: 12) {
        Image(systemName: ticked ? "checkmark.square.fill" : "square").foregroundStyle(ticked ? Color.blue : .secondary)
        Text(verbatim: text).font(.subheadline).foregroundStyle(.primary).multilineTextAlignment(.leading)
      }.frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
    }.buttonStyle(.plain).accessibilityValue(ticked ? "✓" : "—").disabled(context.busy)
    if context.inlineNoticeAnchor == id, let notice = context.inlineNotice { InlineNotice(notice: notice) }
    }
  }
}

/// The preset picture field, backed by the system photo picker, which needs no photo library access.
/// Pictures sit as upright thumbnails in one row, with a slot to add more while there is room.
struct ClipUploadBlock: View {
  let upload: PrismPageUpload
  let context: ClipPageContext
  @State private var selection: [PhotosPickerItem] = []
  @State private var reading = false
  @State private var uploadingPreview: UIImage?
  @State private var uploadProgress = 0.0
  @State private var problem: String?
  /// Decoded once per picture: the page is drawn again far more often than pictures change.
  @State private var previews: [String: UIImage] = [:]
  @State private var enlarged: Enlarged?

  private struct Enlarged: Identifiable {
    let id = UUID()
    let image: UIImage
  }

  private var pictures: [String] { context.page.stringsValue(for: upload.id, in: context.values) }
  private var pictureCount: Int { pictures.count + (uploadingPreview == nil ? 0 : 1) }
  private var room: Int { max(0, upload.maxFiles - pictureCount) }
  private var off: Bool { context.busy || reading || upload.enabled == false }
  private var columns: [GridItem] { Array(repeating: GridItem(.flexible(), spacing: 8), count: 4) }
  private var shape: RoundedRectangle { RoundedRectangle(cornerRadius: 12, style: .continuous) }

  var body: some View {
    VStack(alignment: .leading, spacing: 10) {
      header
      LazyVGrid(columns: columns, spacing: 8) {
        ForEach(pictures, id: \.self) { tile($0) }
        if let image = uploadingPreview { pendingTile(image) }
        if room > 0 { addTile }
      }
      if let problem {
        Label(problem, systemImage: "xmark.circle").font(.subheadline).foregroundStyle(.red)
      }
      if context.inlineNoticeAnchor == upload.id, let notice = context.inlineNotice { InlineNotice(notice: notice) }
    }
    .onChange(of: selection) {
      guard !selection.isEmpty else { return }
      let items = selection
      selection = []
      Task { await take(items) }
    }
    // The page can drop the value too: a field leaving and coming back starts empty.
    .onChange(of: pictures, initial: true) {
      var next: [String: UIImage] = [:]
      for url in pictures { next[url] = previews[url] ?? ClipPicture.image(fromDataURL: url) }
      previews = next
    }
    .task(id: pictures) {
      guard let path = upload.uploadUrl else { return }
      for key in pictures where previews[key] == nil {
        do {
          let answer: ProofPreview = try await context.api.request("\(path)/\(key)")
          previews[key] = ClipPicture.image(fromDataURL: answer.proof)
        } catch { problem = error.localizedDescription }
      }
    }
    .fullScreenCover(item: $enlarged) { lightbox($0.image) }
  }

  private var header: some View {
    VStack(alignment: .leading, spacing: 4) {
      HStack(alignment: .firstTextBaseline) {
        Text(verbatim: upload.label).font(.subheadline.weight(.semibold))
        Spacer(minLength: 8)
        if upload.maxFiles > 1 {
          Text(verbatim: "\(pictureCount)/\(upload.maxFiles)").font(.caption.monospacedDigit()).foregroundStyle(.secondary)
        }
      }
      if let hint = upload.hint { Text(verbatim: hint).font(.caption).foregroundStyle(.secondary) }
    }
  }

  /// An upright slot, the shape of a phone screenshot.
  private func upright<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
    Color.clear.aspectRatio(9.0 / 16.0, contentMode: .fit).overlay { content() }
  }

  private func tile(_ url: String) -> some View {
    upright {
      Button {
        if let image = previews[url] { enlarged = Enlarged(image: image) }
      } label: {
        ZStack {
          Rectangle().fill(prismCardFill)
          if let image = previews[url] { Image(uiImage: image).resizable().scaledToFit() }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .clipShape(shape)
        .contentShape(shape)
      }
      .buttonStyle(.plain)
      .accessibilityLabel(Text(verbatim: upload.previewLabel))
    }
    .overlay(alignment: .topTrailing) {
      Button {
        problem = nil
        context.setValue(upload.id, .strings(pictures.filter { $0 != url }))
      } label: {
        Image(systemName: "xmark").font(.caption2.weight(.bold)).foregroundStyle(.primary)
          .frame(width: 26, height: 26)
          .clipGlass(Circle())
          .padding(4)
          .contentShape(Rectangle())
      }
      .buttonStyle(.plain)
      .disabled(off)
      .accessibilityLabel(Text(verbatim: upload.removeLabel))
    }
  }

  private func pendingTile(_ image: UIImage) -> some View {
    upright {
      ZStack {
        Rectangle().fill(prismCardFill)
        Image(uiImage: image).resizable().scaledToFit().grayscale(1).opacity(0.45)
        Rectangle().fill(Color.primary.opacity(0.08))
        VStack(spacing: 6) {
          ZStack {
            Circle().stroke(Color.primary.opacity(0.8), lineWidth: 1)
            Path { sector in
              let center = CGPoint(x: 13, y: 13)
              sector.move(to: center)
              sector.addArc(center: center, radius: 9, startAngle: .degrees(-90),
                            endAngle: .degrees(-90 + uploadProgress * 360), clockwise: false)
              sector.closeSubpath()
            }
            .fill(Color.primary.opacity(0.8))
          }
          .frame(width: 26, height: 26)
          .accessibilityElement(children: .ignore)
          .accessibilityLabel(Text(verbatim: upload.previewLabel))
          .accessibilityValue(Text("\(Int(uploadProgress * 100))%"))
          if uploadProgress >= 1 { Text(verbatim: upload.processingLabel ?? "…").font(.system(size: 10)) }
        }
      }
      .frame(maxWidth: .infinity, maxHeight: .infinity)
      .clipShape(shape)
      .accessibilityLabel(Text(verbatim: upload.previewLabel))
    }
  }

  private var addTile: some View {
    PhotosPicker(selection: $selection, maxSelectionCount: room, selectionBehavior: .ordered, matching: .images) {
      upright {
        ZStack {
          if reading && uploadingPreview == nil { ProgressView() } else { Image(systemName: "plus").font(.title2).foregroundStyle(.secondary) }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .clipGlass(shape)
        .contentShape(shape)
      }
    }
    .buttonStyle(.plain)
    .disabled(off)
    .accessibilityLabel(Text(verbatim: upload.addLabel))
  }

  private func lightbox(_ image: UIImage) -> some View {
    ZStack(alignment: .topTrailing) {
      Color.black.ignoresSafeArea()
      Image(uiImage: image).resizable().scaledToFit()
        .frame(maxWidth: .infinity, maxHeight: .infinity)
      Button { enlarged = nil } label: {
        Image(systemName: "xmark").font(.headline).foregroundStyle(.white)
          .frame(width: 44, height: 44)
          .background(.white.opacity(0.18), in: Circle())
      }
      .padding(16)
      .accessibilityLabel(Text(verbatim: upload.closeLabel))
    }
  }

  private struct ProofKey: Decodable { let key: String }
  private struct ProofPreview: Decodable { let proof: String }

  private func take(_ items: [PhotosPickerItem]) async {
    reading = true
    context.setUploading(true)
    problem = items.count > room ? upload.errors.tooMany : nil
    defer { reading = false; context.setUploading(false) }
    var next = pictures
    let limit = upload.maxBytes
    for item in items.prefix(room) {
      guard let data = try? await item.loadTransferable(type: Data.self) else {
        problem = upload.errors.unreadable
        continue
      }
      switch await Task.detached(priority: .userInitiated, operation: { ClipPicture.dataURL(data, maxBytes: limit) }).value {
      // The same picture twice is the same receipt twice.
      case .success(let url):
        do {
          defer { uploadingPreview = nil }
          if let path = upload.uploadUrl {
            uploadProgress = 0
            uploadingPreview = ClipPicture.image(fromDataURL: url)
            let answer: ProofKey = try await context.api.request(path, body: ["proof": url], onUploadProgress: { fraction in
              Task { @MainActor in uploadProgress = fraction }
            })
            previews[answer.key] = ClipPicture.image(fromDataURL: url)
            next.append(answer.key)
          } else if !next.contains(url) { next.append(url) }
          context.setValue(upload.id, .strings(next))
        } catch { problem = error.localizedDescription }
      case .failure(let failure): problem = failure == .tooLarge ? upload.errors.tooLarge : upload.errors.unreadable
      }
    }
    context.setValue(upload.id, .strings(next))
  }
}

/// Turns a picked photo into an `upload` value: an image data URL no larger than the field takes.
enum ClipPicture {
  enum Failure: Error { case tooLarge, unreadable }

  static func dataURL(_ data: Data, maxBytes: Int) -> Result<String, Failure> {
    if data.count <= maxBytes, let type = mimeType(data) { return .success(encode(data, type: type)) }
    // A HEIC photo, or a screenshot of several megabytes, is re-encoded rather than refused.
    guard let image = UIImage(data: data) else { return .failure(.unreadable) }
    let pixels = CGSize(width: image.size.width * image.scale, height: image.size.height * image.scale)
    // The first step keeps a phone screenshot at its own size: small print such as an order number stays sharp.
    for (edge, quality) in [(3200.0, 0.9), (2400.0, 0.85), (1800.0, 0.82), (1400.0, 0.78), (1000.0, 0.72)] {
      let ratio = min(1, edge / max(pixels.width, pixels.height))
      let size = CGSize(width: max(1, (pixels.width * ratio).rounded()), height: max(1, (pixels.height * ratio).rounded()))
      let format = UIGraphicsImageRendererFormat()
      format.scale = 1
      // JPEG has no transparency, which would otherwise come out black.
      format.opaque = true
      let jpeg = UIGraphicsImageRenderer(size: size, format: format).jpegData(withCompressionQuality: quality) { context in
        UIColor.white.setFill()
        context.fill(CGRect(origin: .zero, size: size))
        image.draw(in: CGRect(origin: .zero, size: size))
      }
      if jpeg.count <= maxBytes { return .success(encode(jpeg, type: "image/jpeg")) }
    }
    return .failure(.tooLarge)
  }

  static func image(fromDataURL url: String) -> UIImage? {
    guard let comma = url.firstIndex(of: ","),
          let data = Data(base64Encoded: String(url[url.index(after: comma)...])) else { return nil }
    return UIImage(data: data)
  }

  private static func encode(_ data: Data, type: String) -> String { "data:\(type);base64,\(data.base64EncodedString())" }

  /// The formats the platform takes as they are, told apart by their first bytes.
  private static func mimeType(_ data: Data) -> String? {
    let head = [UInt8](data.prefix(12))
    if head.starts(with: [0x89, 0x50, 0x4E, 0x47]) { return "image/png" }
    if head.starts(with: [0xFF, 0xD8, 0xFF]) { return "image/jpeg" }
    if head.count == 12, Array(head[0..<4]) == Array("RIFF".utf8), Array(head[8..<12]) == Array("WEBP".utf8) { return "image/webp" }
    return nil
  }
}
