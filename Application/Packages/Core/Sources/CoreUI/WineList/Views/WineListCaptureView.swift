#if os(iOS)
import DesignSystem
import PhotosUI
import SwiftUI

/// "Scan · Menu" (WINELIST-R03), drawn as the label's camera: a bar of two steps at the top (the photo, the
/// reading), "Wine menu" and what it is for, and the camera behind the same rounded frame, the rest darkened. Under
/// it, as the label's lines read, only what went wrong with the last page. A page read with wines goes straight on to
/// the ones to order, with no button between; back from there, another photo adds its wines to the ones read.
struct WineListCaptureView: View {
    var model: WineListUIModel
    var onCapture: (Data) -> Void

    @Environment(\.reservesScanModes) private var reservesScanModes
    @State private var cameraHolder = LabelCameraHolder()
    private var camera: LabelCamera { cameraHolder.camera }
    /// The page being read, decoded once.
    @State private var readingImage: UIImage?
    @State private var isTaking = false
    @State private var picked: PhotosPickerItem?
    @State private var flash = 0.0
    @State private var shots = 0
    /// The frame on screen, to darken everything around it.
    @State private var pageFrameRect: CGRect = .zero
    /// The reading's segment, moving on while a page is read.
    @State private var readingProgress = 0.0

    private var resources: WineListResourcesUIModel { model.resources }
    private var isBusy: Bool { isTaking || model.isReading }

    var body: some View {
        ZStack {
            NotePalette.cameraGround.ignoresSafeArea()
            background.ignoresSafeArea()
            dim.ignoresSafeArea()
            VStack(alignment: .leading, spacing: 0) {
                progressBar
                    .padding(.horizontal, 30)
                    .padding(.top, 28)
                header
                    .padding(.horizontal, 30)
                    .padding(.top, 22)
                pageWindow
                    .padding(.horizontal, 40)
                    .padding(.top, 22)
                status
                    .frame(maxWidth: .infinity)
                    .frame(minHeight: 44)
                    .padding(.horizontal, 30)
                Spacer(minLength: 8)
                // The same foot as the label's, so the shutter and the modes over it stay put (WINELIST-R01).
                if reservesScanModes {
                    Color.clear.frame(height: ScanLayout.modesHeight)
                }
                foot
                    .frame(maxWidth: .infinity)
                    .frame(height: ScanLayout.footHeight)
                    .padding(.bottom, ScanLayout.footBottom)
            }
            Color.white.opacity(flash).ignoresSafeArea().allowsHitTesting(false)
        }
        .foregroundStyle(UVVAColor.creamFill)
        .preferredColorScheme(.dark)
        .sensoryFeedback(.impact(weight: .medium), trigger: shots)
        .sensoryFeedback(.success, trigger: model.wineCount) { old, new in new > old }
        .onAppear { camera.start() }
        .onDisappear { camera.stop() }
        .task(id: model.readingPhoto) {
            readingImage = if let data = model.readingPhoto { await LabelCamera.decoded(data) } else { nil }
        }
        .onChange(of: model.isReading) { _, reading in
            guard reading else { return }
            // No stages to follow here: it moves on, slower as it gets close, and the end fills it.
            readingProgress = 0
            withAnimation(.easeOut(duration: 8)) { readingProgress = 0.9 }
        }
    }

    // MARK: The two steps

    /// The photo and the reading: the photo full once a page is taken, the reading as it goes, full once read.
    private var progressBar: some View {
        let hasPage = model.pagesRead > 0
        return HStack(spacing: 6) {
            segment(model.isReading || hasPage ? 1 : 0, isCurrent: !model.isReading)
            segment(model.isReading ? readingProgress : hasPage ? 1 : 0, isCurrent: model.isReading)
        }
        .frame(height: 3)
        .animation(.easeOut(duration: 0.3), value: hasPage)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(model.isReading ? resources.readingTitleText : resources.pageText(model.pagesRead + 1))
    }

    private func segment(_ fill: Double, isCurrent: Bool) -> some View {
        Capsule()
            .fill(UVVAColor.creamFill.opacity(isCurrent ? 0.3 : 0.14))
            .overlay(alignment: .leading) {
                GeometryReader { proxy in
                    Capsule()
                        .fill(UVVAColor.creamFill)
                        .frame(width: proxy.size.width * fill)
                }
            }
    }

    // MARK: Title

    /// As the label's camera: what this is, in a word or two, and what it is for.
    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(resources.menuTitleText)
                .font(UVVAFont.sans(26, .ultraLight))
                .tracking(-0.4)
                .accessibilityAddTraits(.isHeader)
            Text(resources.menuSubtitleText)
                .font(UVVAFont.sans(13))
                .foregroundStyle(UVVAColor.creamFill.opacity(0.84))
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: Camera

    private var background: some View {
        Color.clear
            .overlay {
                if model.readingPhoto != nil, let image = readingImage {
                    Image(uiImage: image).resizable().scaledToFill()
                } else if camera.isAvailable {
                    LabelCameraPreview(session: camera.session)
                }
            }
            .clipped()
            .allowsHitTesting(false)
    }

    /// The page's frame, as the label's: rounded, in cream, a page's shape; while it is read, the grape line sweeps
    /// it.
    private var pageWindow: some View {
        RoundedRectangle(cornerRadius: 18)
            .strokeBorder(UVVAColor.creamFill.opacity(0.9), lineWidth: 1)
            .overlay {
                if model.isReading {
                    CaptureScanSweep(color: UVVAColor.grape).transition(.opacity)
                }
            }
            .overlay {
                if !model.isReading, model.wineCount == 0, !camera.isAvailable, !WineListSample.isAvailable {
                    Text(resources.cameraUnavailableText).font(UVVAFont.sans(12)).opacity(0.7)
                }
            }
            .animation(.easeOut(duration: 0.3), value: model.isReading)
            .aspectRatio(310.0 / 430.0, contentMode: .fit)
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { pageFrameRect = $0 }
            .frame(maxWidth: .infinity)
    }

    /// Everything outside the frame darkened, as on the label's camera.
    private var dim: some View {
        GeometryReader { proxy in
            let origin = proxy.frame(in: .global).origin
            let frame = pageFrameRect.offsetBy(dx: -origin.x, dy: -origin.y)
            Path { path in
                path.addRect(CGRect(origin: .zero, size: proxy.size).insetBy(dx: -100, dy: -100))
                if frame != .zero { path.addRoundedRect(in: frame, cornerSize: CGSize(width: 18, height: 18)) }
            }
            .fill(NotePalette.cameraGround.opacity(0.66), style: FillStyle(eoFill: true))
        }
        .allowsHitTesting(false)
    }

    // MARK: Under the frame

    /// What went wrong with the last page; nothing while a page is read. A page with wines goes straight on to the
    /// ones to order.
    @ViewBuilder private var status: some View {
        if !model.isReading, let message = model.pageMessage {
            Text(message)
                .font(UVVAFont.sans(12))
                .lineSpacing(3)
                .multilineTextAlignment(.center)
                .opacity(0.8)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 12)
                .transition(.opacity)
        }
    }

    // MARK: Shutter and library

    private var foot: some View {
        ZStack {
            if camera.isAvailable || WineListSample.isAvailable {
                Button(action: shoot) {
                    CaptureShutter(mode: .photo, progress: 0, isSettled: false, isBusy: isBusy)
                }
                .buttonStyle(.plain)
                .disabled(isBusy)
                .accessibilityLabel(resources.shutterText)
            }
            HStack {
                library
                Spacer()
                pages
            }
            .padding(.horizontal, 40)
        }
    }

    /// The pages read so far, as stacked sheets.
    private var pages: some View {
        ZStack {
            ForEach(0..<min(model.pagesRead, 3), id: \.self) { index in
                RoundedRectangle(cornerRadius: 3)
                    .fill(NotePalette.paper)
                    .frame(width: 30, height: 40)
                    .rotationEffect(.degrees(Double(index) * 5 - 4))
                    .offset(x: CGFloat(index) * 2, y: CGFloat(-index) * 2)
                    .shadow(color: .black.opacity(0.3), radius: 3, y: 2)
            }
            if model.pagesRead > 0 {
                Text("\(model.pagesRead)")
                    .font(UVVAFont.sans(12, .medium))
                    .foregroundStyle(NotePalette.ink)
                    .offset(x: 4, y: -4)
            }
        }
        .frame(width: 48, height: 54)
        .animation(.spring(duration: 0.4, bounce: 0.3), value: model.pagesRead)
        .accessibilityHidden(model.pagesRead == 0)
    }

    private var library: some View {
        PhotosPicker(selection: $picked, matching: .images) {
            Image(systemName: resources.libraryIcon)
                .font(.system(size: 17, weight: .light))
                .frame(width: 48, height: 48)
                .overlay { Circle().strokeBorder(UVVAColor.creamFill.opacity(0.55), lineWidth: 0.5) }
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .disabled(isBusy)
        .accessibilityLabel(resources.libraryText)
        .onChange(of: picked) { _, item in
            guard let item else { return }
            picked = nil
            isTaking = true
            Task {
                let data = try? await item.loadTransferable(type: Data.self)
                await finish(data)
            }
        }
    }

    private func shoot() {
        isTaking = true
        shots += 1
        withAnimation(.easeOut(duration: 0.06)) { flash = 0.8 } completion: {
            withAnimation(.easeOut(duration: 0.35)) { flash = 0 }
        }
        Task {
            await finish(camera.isAvailable ? await camera.takePhoto() : WineListSample.photo(page: model.pagesRead))
        }
    }

    /// The photo upright and at full size, the way Vision reads small print best, off the main thread.
    private func finish(_ data: Data?) async {
        let photo: LabelPhoto? = if let data { await Task.detached { LabelCamera.prepare(data) }.value } else { nil }
        isTaking = false
        if let photo { onCapture(photo.reading) }
    }
}

#endif
