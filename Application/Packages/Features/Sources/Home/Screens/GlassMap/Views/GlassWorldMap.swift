import DesignSystem
import SwiftUI
import UIKit

/// "Where your glass has been" (HOME-R06), drawn like the maps of By region: the plain shape of the coasts filled in
/// white, without the poles, and the places of tasted wines as wine painted on the land: a wash of burgundy fading out from each place, faint for one bottle, deeper and wider
/// as the bottles from there add up, washes that meet deepening too. A tap on a place opens the sheet of its wines.
///
/// The map opens as far out as it goes, the whole world in its frame, and Reset brings it back there. A pinch zooms in
/// where the fingers are; zoomed in, a drag moves the map any way and it glides on when the finger lets go. Each
/// double tap zooms in a step, and at the deepest goes back home. Close in, the names of the places show beside them. Zoomed in, a drag up or down past the map's edge scrolls the page.
///
/// While a finger moves, the coastline already drawn is only scaled and moved, a cheap transform; it is drawn again,
/// sharp, when the gesture ends, or sooner when the drawing has been stretched too far.
struct GlassWorldMap: View {
    var model: GlassMapUIModel
    /// A place of tasted wines was tapped: the sheet with its wines.
    var onSelectPlace: (GlassMapPin) -> Void = { _ in }
    /// On the Home card, a still preview: one tap opens it full screen, where it moves (nil keeps it moving in place).
    var onExpand: (() -> Void)?
    /// The legend and its control under the map; the Home card leaves them to the full screen.
    var showsLegend = true
    /// How the land and the wine are painted: burgundy over the photo full screen, white on the Home card.
    var palette = GlassMapPalette.fullScreen
    /// Full screen: the map takes the whole frame it is given and fills it, the legend over its foot.
    var fillsScreen = false
    /// The preview's still image of the land is drawn for what shows now (true) or still on its way (false); the Home
    /// card keeps its grape curtain until then.
    var onStillReady: (Bool) -> Void = { _ in }

    /// What shows.
    @State private var zoom = MapZoom()
    /// What the coastline was last drawn at.
    @State private var drawnZoom = MapZoom()
    /// The frame the map was placed home in, and where home is in it.
    @State private var placedFrame: CGSize?
    @State private var home = MapZoom()
    /// The zoom a pinch started from, and where its fingers were.
    @State private var pinchStart: (zoom: MapZoom, location: CGPoint)?
    /// How far the drag had gone at its last step: the map moves by each step, so a pinch in the middle of a drag
    /// does not make it jump.
    @State private var lastDrag: CGSize?
    /// The preview's land and wine, drawn into images kept apart from this view, so a Home made again finds them.
    private let stillLands = StillLandCache.shared
    /// The still image could not be drawn for this: the live drawing stays, and counts as ready.
    @State private var unrenderedKey: StillLandKey?
    @Environment(\.displayScale) private var displayScale
    /// The palette's colours are resolved for it before the still image is drawn away from the main thread.
    @Environment(\.colorScheme) private var colorScheme

    private let atlas = WorldAtlas.shared
    /// The land, coasts and names: the palette's ink.
    private var ink: Color { palette.ink }

    /// Width over height of the map's frame: the world's own, so at its farthest the whole world fills the frame.
    static let frameAspect = CGFloat(WorldProjection.aspectRatio(box: WorldAtlas.shared.box))
    /// Past this the names show beside the pins.
    static let labelScale: CGFloat = 2.5
    static let doubleTapStep: CGFloat = 2

    var body: some View {
        Group {
            if fillsScreen {
                mapFrame
                    .ignoresSafeArea()
                    .overlay(alignment: .bottom) {
                        legend
                            .padding(.horizontal, 26)
                            .padding(.vertical, 4)
                            .environment(\.colorScheme, .dark)
                            .padding(.horizontal, 16)
                            .padding(.bottom, 8)
                    }
            } else {
                VStack(alignment: .leading, spacing: 14) {
                    mapFrame.aspectRatio(Self.frameAspect, contentMode: .fit)
                    if showsLegend { legend }
                }
            }
        }
    }

    private var mapFrame: some View {
        Color.clear
            .overlay {
                GeometryReader { geometry in
                    map(in: geometry.size)
                }
            }
            .clipped()
            .accessibilityElement()
            .accessibilityLabel(Text(accessibilityText))
            .accessibilityHint(onExpand == nil
                ? Text("Pinch to zoom, tap a place to see its wines", bundle: .module)
                : Text("Opens the map full screen", bundle: .module))
            .accessibilityAddTraits(onExpand == nil ? [] : .isButton)
            .accessibilityAction { onExpand?() }
    }

    /// The world at full size: as tall as the frame.
    private func content(for frame: CGSize) -> CGSize {
        CGSize(width: frame.height * WorldProjection.aspectRatio(box: atlas.box), height: frame.height)
    }

    private func map(in frame: CGSize) -> some View {
        let content = content(for: frame)
        let projection = WorldProjection(box: atlas.box, size: content)
        let home = MapZoom.home(frame: frame, content: content, fills: fillsScreen)
        if let onExpand {
            // The preview: the world as it is, still, and a tap opens it full screen.
            return AnyView(Color.clear
                .frame(width: frame.width, height: frame.height)
                .background(alignment: .topLeading) { stillCoastline(frame: frame, content: content) }
                .overlay(alignment: .topLeading) {
                    names(projection: projection)
                        .frame(width: frame.width, height: frame.height)
                    .allowsHitTesting(false)
                }
                .contentShape(Rectangle())
                .onTapGesture(perform: onExpand)
                .onAppear { place(home, in: frame) }
                .onChange(of: Self.settled(frame)) { _, _ in
                    place(MapZoom.home(frame: frame, content: self.content(for: frame)), in: frame)
                })
        }
        return AnyView(Color.clear
            .frame(width: frame.width, height: frame.height)
            .background(alignment: .topLeading) { coastline(frame: frame, content: content) }
            .overlay(alignment: .topLeading) {
                names(projection: projection)
                    .frame(width: frame.width, height: frame.height)
                .allowsHitTesting(false)
            }
            .contentShape(Rectangle())
            .gesture(MapPan(takesVerticalDrags: content.height * zoom.scale > frame.height + 0.5,
                            canMoveDown: zoom.offset.height < -0.5,
                            canMoveUp: zoom.offset.height > frame.height - content.height * zoom.scale + 0.5,
                            changed: { dragChanged($0, frame: frame, content: content) },
                            ended: { dragEnded($0, velocity: $1, frame: frame, content: content) }))
            .gesture(MapPinch(changed: { pinchChanged(scale: $0, location: $1, frame: frame, content: content) },
                              ended: pinchEnded))
            .onTapGesture(count: 2, coordinateSpace: .local) { location in
                // Each double tap goes a step closer where it lands; at the deepest, back home.
                move(to: zoom.scale >= MapZoom.maxScale - 0.01 ? home
                     : zoom.zoomed(to: zoom.scale * Self.doubleTapStep, at: location, frame: frame, content: content))
            }
            .onTapGesture(count: 1, coordinateSpace: .local) { location in
                if let place = place(at: location, projection: projection) { onSelectPlace(place) }
            }
            .accessibilityZoomAction { action in
                let middle = CGPoint(x: frame.width / 2, y: frame.height / 2)
                let scale = action.direction == .zoomIn ? zoom.scale * 2 : zoom.scale / 2
                move(to: zoom.zoomed(to: scale, at: middle, frame: frame, content: content))
            }
            .onAppear { place(home, in: frame) }
            .onChange(of: Self.settled(frame)) { _, _ in
                place(MapZoom.home(frame: frame, content: self.content(for: frame), fills: fillsScreen), in: frame)
            })
    }

    /// The place of tasted wines nearest a tap, if the tap fell on its paint: within its core, and never less than a
    /// fingertip.
    private func place(at location: CGPoint, projection: WorldProjection) -> GlassMapPin? {
        let reach = pow(zoom.scale, 0.6)
        return model.pins
            .map { pin -> (pin: GlassMapPin, distance: CGFloat, limit: CGFloat) in
                let at = zoom.apply(projection.point(lon: pin.lon, lat: pin.lat))
                let limit = max(22, Self.paintRadius(Self.heat(pin.count)) * reach * 0.6)
                return (pin, hypot(at.x - location.x, at.y - location.y), limit)
            }
            .filter { $0.distance <= $0.limit }
            .min { $0.distance < $1.distance }?
            .pin
    }

    /// A size to half a point: layout hands the frame back a hair different now and then (310 and 310.00000000000006),
    /// which must not count as a new size and send the map home in the middle of a drag.
    static func settled(_ size: CGSize) -> CGSize {
        CGSize(width: (size.width * 2).rounded() / 2, height: (size.height * 2).rounded() / 2)
    }

    /// The whole world in the frame, as far out as it goes, when the map gets a new size.
    private func place(_ home: MapZoom, in frame: CGSize) {
        guard placedFrame != Self.settled(frame) else { return }
        placedFrame = Self.settled(frame)
        self.home = home
        zoom = home
        drawnZoom = home
    }

    // MARK: Moving

    /// An animated move (double tap, home, the glide after a drag), with the coastline drawn sharp where it ends.
    private func move(to target: MapZoom, animation: Animation = .smooth(duration: 0.45)) {
        // Zooming out, the coastline is drawn for the end first: scaled up, it still covers the start.
        if target.scale < zoom.scale { drawnZoom = target }
        withAnimation(animation) {
            zoom = target
        } completion: {
            drawnZoom = zoom
        }
    }

    private func dragChanged(_ translation: CGSize, frame: CGSize, content: CGSize) {
        let step = CGSize(width: translation.width - (lastDrag?.width ?? 0),
                          height: translation.height - (lastDrag?.height ?? 0))
        lastDrag = translation
        // While two fingers pinch, the pinch moves the map.
        guard pinchStart == nil else { return }
        zoom = zoom.moved(by: step, frame: frame, content: content)
        redrawIfStretched(frame: frame)
    }

    /// The map glides on in the direction it was thrown, slowing to a stop as a scroll view does, at most a frame
    /// further.
    private func dragEnded(_ translation: CGSize, velocity: CGSize, frame: CGSize, content: CGSize) {
        lastDrag = nil
        guard pinchStart == nil else { return }
        drawnZoom = zoom
        // Only on along the way the finger went: a speed read the other way at the lift is left out.
        func glide(_ speed: CGFloat, along moved: CGFloat, limit: CGFloat) -> CGFloat {
            guard speed * moved > 0 else { return 0 }
            return max(-limit, min(limit, speed * 0.3))
        }
        let glide = CGSize(width: glide(velocity.width, along: translation.width, limit: frame.width),
                           height: glide(velocity.height, along: translation.height, limit: frame.height))
        let end = zoom.moved(by: glide, frame: frame, content: content)
        if end != zoom { move(to: end, animation: .timingCurve(0.15, 0.85, 0.3, 1, duration: 0.9)) }
    }

    /// Zooms in where the fingers started, and follows them as they move together.
    private func pinchChanged(scale: CGFloat, location: CGPoint, frame: CGSize, content: CGSize) {
        let start = pinchStart ?? (zoom, location)
        if pinchStart == nil { pinchStart = start }
        zoom = start.zoom
            .zoomed(to: start.zoom.scale * scale, at: start.location, frame: frame, content: content)
            .moved(by: CGSize(width: location.x - start.location.x, height: location.y - start.location.y),
                   frame: frame, content: content)
        redrawIfStretched(frame: frame)
    }

    private func pinchEnded() {
        pinchStart = nil
        drawnZoom = zoom
    }

    /// The drawing scaled past what still looks sharp, or moved past the land drawn around the frame, is drawn again.
    private func redrawIfStretched(frame: CGSize) {
        let ratio = zoom.scale / drawnZoom.scale
        let shift = coastlineShift(ratio: ratio)
        let covers = -ratio * frame.width + shift.width <= 0 && 2 * ratio * frame.width + shift.width >= frame.width
            && -ratio * frame.height + shift.height <= 0 && 2 * ratio * frame.height + shift.height >= frame.height
        if !covers || ratio < 0.75 || ratio > 1.5 { drawnZoom = zoom }
    }

    /// Where the coastline drawn at `drawnZoom` moves to show `zoom`, once scaled by `ratio`.
    private func coastlineShift(ratio: CGFloat) -> CGSize {
        CGSize(width: zoom.offset.width - ratio * drawnZoom.offset.width,
               height: zoom.offset.height - ratio * drawnZoom.offset.height)
    }

    // MARK: Land

    /// The coastline drawn at `drawnZoom` with a frame of land around it on every side, scaled and moved to `zoom`.
    private func coastline(frame: CGSize, content: CGSize) -> some View {
        let ratio = zoom.scale / drawnZoom.scale
        let shift = coastlineShift(ratio: ratio)
        return ZStack {
            WorldCoastline(frame: frame, contentWidth: content.width, zoom: drawnZoom, palette: palette)
                .equatable()
            WorldHeat(frame: frame, contentWidth: content.width, zoom: drawnZoom, places: model.pins,
                      palette: palette)
                .equatable()
        }
            .frame(width: frame.width * 3, height: frame.height * 3)
            .scaleEffect(ratio, anchor: UnitPoint(x: 1.0 / 3, y: 1.0 / 3))
            .offset(x: -frame.width + shift.width, y: -frame.height + shift.height)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    /// The preview's land and wine as a still image the size of the map, painted as the canvases of the moving map
    /// paint them (`StillLandPainter`).
    ///
    /// Live, each canvas drew into a layer of its own, three times the map's width and height for the moves of the
    /// full screen. Every time the card crossed the top edge of the Home's scroll, SwiftUI drew both again on the main
    /// thread and gave them a new texture, and the scroll stuttered. An image is drawn once and only moves.
    ///
    /// The image is painted away from the main thread: the card waits under its grape curtain, whose frames come from
    /// the main thread, so painting the world there froze the curtain. Until the image is in, the last one stays (the
    /// card is under its curtain meanwhile); only if it cannot be painted do the canvases draw the land live.
    ///
    /// The images are kept in `StillLandCache`, not in the view: the map is painted again only when its places change
    /// (a wine rated goes on the map), not each time the card is made.
    private func stillCoastline(frame: CGSize, content: CGSize) -> some View {
        let key = StillLandKey(frame: Self.settled(frame), zoom: drawnZoom, places: model.pins,
                               palette: palette, scale: displayScale)
        let image = stillLands.image(for: key)
        let isReady = image != nil || unrenderedKey == key
        return Group {
            if unrenderedKey == key {
                landDrawing(frame: frame, content: content, key: key)
            } else if let shown = image ?? stillLands.latest(palette: palette) {
                Image(uiImage: shown)
            }
        }
        .frame(width: frame.width, height: frame.height, alignment: .topLeading)
        .task(id: key) {
            guard stillLands.image(for: key) == nil else { return }
            // The card's first layout measures it a point narrower than the next: a moment's wait, and a frame that
            // changes at once is painted once.
            try? await Task.sleep(for: .milliseconds(100))
            guard !Task.isCancelled else { return }
            var environment = EnvironmentValues()
            environment.colorScheme = colorScheme
            let painter = StillLandPainter(key: key, contentWidth: content.width,
                                           offset: Self.stillOffset(frame: frame, scale: key.scale),
                                           ink: key.palette.ink.resolve(in: environment),
                                           heat: key.palette.heat.resolve(in: environment))
            let image = await Task.detached(priority: .userInitiated) { painter.image() }.value
            guard !Task.isCancelled else { return }
            if let image { stillLands.store(image, for: key) } else { unrenderedKey = key }
        }
        // Told again for every new image, not only when the readiness flips: a map whose image was already painted
        // stays ready, and the card waits for the word on the map it now shows.
        .onChange(of: isReady ? key : nil, initial: true) { _, readyKey in onStillReady(readyKey != nil) }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    /// The Home card's still image of this map is already painted: a card made again (a Home made anew) can start
    /// without its curtain. Its frame and scale are checked when it lays out (`onStillReady`).
    static func hasStillImage(of model: GlassMapUIModel, palette: GlassMapPalette) -> Bool {
        StillLandCache.shared.hasImage(places: model.pins, palette: palette)
    }

    /// The land and wine of the preview at the map's size, with no land drawn around it.
    private func landDrawing(frame: CGSize, content: CGSize, key: StillLandKey) -> some View {
        let offset = Self.stillOffset(frame: frame, scale: key.scale)
        return ZStack {
            WorldCoastline(frame: frame, contentWidth: content.width, zoom: key.zoom, palette: key.palette,
                           stillOffset: offset)
            WorldHeat(frame: frame, contentWidth: content.width, zoom: key.zoom, places: key.places,
                      palette: key.palette, stillOffset: offset)
        }
        .frame(width: frame.width, height: frame.height)
    }

    /// Where the land sat in the live preview, to the device pixel. Its canvas was placed a whole map up and to the
    /// left, a point that seldom falls on a pixel (the map is 136.43 pt high), and the canvas was snapped to the
    /// nearest one, moving the land by the rest: 0.29 px down on a 402 pt screen. The still image keeps it there.
    static func stillOffset(frame: CGSize, scale: CGFloat) -> CGSize {
        func rest(_ length: CGFloat) -> CGFloat { length - (length * scale).rounded() / scale }
        return CGSize(width: rest(frame.width), height: rest(frame.height))
    }

    // MARK: Names

    /// The places are painted on the land (`WorldHeat`); here only their names, beside them.
    private func names(projection: WorldProjection) -> some View {
        ZStack(alignment: .topLeading) {
            ForEach(model.pins) { pin in
                Color.clear
                    .frame(width: 1, height: 1)
                    .overlay(alignment: .leading) {
                        label(pin.count > 1 ? "\(pin.name) · \(pin.count)" : pin.name)
                            .offset(x: 6)
                    }
                    .position(zoom.apply(projection.point(lon: pin.lon, lat: pin.lat)))
            }
        }
        .accessibilityHidden(true)
    }

    // MARK: Heat

    /// From this many bottles a place is at its hottest.
    nonisolated static let hottest = 8

    /// 0 for one bottle, 1 from `hottest`, rising fast at first: the second bottle from a place shows.
    nonisolated static func heat(_ count: Int) -> Double {
        guard count > 1 else { return 0 }
        return min(log2(Double(count)) / log2(Double(hottest)), 1)
    }

    /// How strong the wine is at the place itself: faint for one bottle, deep from `hottest`.
    nonisolated static func heatOpacity(_ heat: Double, floor: Double = 0.68) -> Double { floor + (1 - floor) * heat }

    /// How far a place's paint reaches on the land, at home: wider as it heats up, from about a country to about
    /// a region of countries.
    nonisolated static func paintRadius(_ heat: Double) -> CGFloat { 22 + 24 * heat }

    /// The pin's name to its right, fading in as the map closes in.
    private func label(_ name: String) -> some View {
        Text(name)
            .font(UVVAFont.sans(10)).tracking(0.4)
            .foregroundStyle(ink.opacity(0.9))
            .lineLimit(1)
            .fixedSize()
            .opacity(min(max((zoom.scale - Self.labelScale + 0.5) / 0.5, 0), 1))
    }

    // MARK: Legend

    private var legend: some View {
        HStack(spacing: 22) {
            legendItem(String(localized: "Bottles", bundle: .module)) {
                heatScale
            }
            Spacer(minLength: 8)
            homeControl
        }
        // The legend keeps its height whether the hint or the button shows.
        .frame(minHeight: 44)
    }

    /// At home, how to move the map; away from it, the way back, beside the legend and over no land.
    @ViewBuilder
    private var homeControl: some View {
        if let onExpand {
            // The preview's way in: the map full screen.
            Button(action: onExpand) {
                HStack(spacing: 6) {
                    Image(systemName: "arrow.up.left.and.arrow.down.right").font(.system(size: 9, weight: .medium))
                    Text(String(localized: "Open", bundle: .module).uppercased()).font(UVVAFont.sans(8)).tracking(1.6)
                }
                .lineLimit(1)
                .fixedSize()
                .frame(minWidth: 44, minHeight: 44, alignment: .trailing)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .opacity(0.82)
            .accessibilityHidden(true)
        } else if zoom != home {
            Button { move(to: home) } label: {
                HStack(spacing: 6) {
                    Image(systemName: "arrow.uturn.backward").font(.system(size: 9, weight: .medium))
                    Text(String(localized: "Reset", bundle: .module).uppercased()).font(UVVAFont.sans(8)).tracking(1.6)
                }
                .lineLimit(1)
                .fixedSize()
                .frame(minWidth: 44, minHeight: 44, alignment: .trailing)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .opacity(0.82)
            .accessibilityLabel(Text("Reset the map", bundle: .module))
        } else {
            Text(String(localized: "Pinch · tap", bundle: .module).uppercased())
                .font(UVVAFont.sans(8)).tracking(1.6)
                .lineLimit(1)
                .fixedSize()
                .opacity(0.5)
                .accessibilityHidden(true)
        }
    }

    /// "1 ━━ 8+": the wine from one bottle to the deepest, after "Bottles".
    private var heatScale: some View {
        HStack(spacing: 6) {
            Text(verbatim: "1")
            Capsule()
                .fill(LinearGradient(colors: [palette.heat.opacity(Self.heatOpacity(0, floor: palette.heatFloor)),
                                              palette.heat.opacity(Self.heatOpacity(1, floor: palette.heatFloor))],
                                     startPoint: .leading, endPoint: .trailing))
                .frame(width: 38, height: 4)
            Text(verbatim: "\(Self.hottest)+")
        }
        .font(UVVAFont.sans(9)).monospacedDigit()
    }

    private func legendItem(_ label: String, @ViewBuilder symbol: () -> some View) -> some View {
        HStack(spacing: 10) {
            Text(label.uppercased()).font(UVVAFont.sans(9)).tracking(2.2)
                .lineLimit(1)
                .fixedSize()
            symbol()
        }
        .opacity(0.82)
        .accessibilityHidden(true)
    }

    private var accessibilityText: String {
        let bottles = model.pins.reduce(0) { $0 + $1.count }
        return String(localized: "World map: \(bottles) tasted wines", bundle: .module)
    }
}

/// A one-finger drag on the map, from UIKit so it settles at once with the page's scroll: it takes sideways drags
/// and leaves the rest to the page, unless the map is zoomed in enough to move up and down too. The scroll waits for
/// it to decline.
private struct MapPan: UIGestureRecognizerRepresentable {
    var takesVerticalDrags: Bool
    /// Room left to drag the map down (its top is above the frame) and up (its bottom is below it): at an edge, a
    /// drag further that way goes to the page, so the page never gets stuck under a zoomed map.
    var canMoveDown: Bool
    var canMoveUp: Bool
    var changed: (CGSize) -> Void
    /// The whole translation and the speed, in points a second, when the finger lets go.
    var ended: (CGSize, CGSize) -> Void

    func makeCoordinator(converter: CoordinateSpaceConverter) -> Coordinator { Coordinator() }

    func makeUIGestureRecognizer(context: Context) -> UIPanGestureRecognizer {
        let pan = UIPanGestureRecognizer()
        pan.maximumNumberOfTouches = 1
        pan.delegate = context.coordinator
        return pan
    }

    func updateUIGestureRecognizer(_ recognizer: UIPanGestureRecognizer, context: Context) {
        context.coordinator.takesVerticalDrags = takesVerticalDrags
        context.coordinator.canMoveDown = canMoveDown
        context.coordinator.canMoveUp = canMoveUp
    }

    func handleUIGestureRecognizerAction(_ recognizer: UIPanGestureRecognizer, context: Context) {
        let translation = recognizer.translation(in: recognizer.view)
        let moved = CGSize(width: translation.x, height: translation.y)
        switch recognizer.state {
        case .began, .changed:
            changed(moved)
        case .ended:
            let velocity = recognizer.velocity(in: recognizer.view)
            ended(moved, CGSize(width: velocity.x, height: velocity.y))
        case .cancelled, .failed:
            ended(moved, .zero)
        default:
            break
        }
    }

    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        var takesVerticalDrags = false
        var canMoveDown = false
        var canMoveUp = false

        /// Sideways or not is read from how far the finger has gone: at the start of a slow drag its speed is
        /// next to nothing either way. A drag mostly up or down is the map's only while the map can still go that way.
        func gestureRecognizerShouldBegin(_ recognizer: UIGestureRecognizer) -> Bool {
            guard let pan = recognizer as? UIPanGestureRecognizer else { return true }
            let moved = pan.translation(in: pan.view)
            let direction = moved == .zero ? pan.velocity(in: pan.view) : moved
            if abs(direction.x) > abs(direction.y) { return true }
            guard takesVerticalDrags else { return false }
            return direction.y > 0 ? canMoveDown : canMoveUp
        }

        /// The map's pinch runs with it.
        func gestureRecognizer(_ recognizer: UIGestureRecognizer,
                               shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool {
            other is UIPinchGestureRecognizer
        }

        /// The page's scroll starts only once this drag has declined.
        func gestureRecognizer(_ recognizer: UIGestureRecognizer,
                               shouldBeRequiredToFailBy other: UIGestureRecognizer) -> Bool {
            other is UIPanGestureRecognizer && other.view is UIScrollView
        }
    }
}

/// A two-finger pinch on the map, from UIKit like its drag, so the two run together.
private struct MapPinch: UIGestureRecognizerRepresentable {
    /// The scale since the fingers came down, and where they are now.
    var changed: (CGFloat, CGPoint) -> Void
    var ended: () -> Void

    func makeCoordinator(converter: CoordinateSpaceConverter) -> Coordinator { Coordinator() }

    func makeUIGestureRecognizer(context: Context) -> UIPinchGestureRecognizer {
        let pinch = UIPinchGestureRecognizer()
        pinch.delegate = context.coordinator
        return pinch
    }

    func handleUIGestureRecognizerAction(_ recognizer: UIPinchGestureRecognizer, context: Context) {
        switch recognizer.state {
        case .began, .changed:
            // With a finger lifted the middle of the fingers jumps; the pinch waits for both.
            guard recognizer.numberOfTouches == 2 else { return }
            // Where the fingers are on the map itself: the recognizer's own view is not the map's frame, and read
            // there the zoom went to some other part of the world.
            changed(recognizer.scale, context.converter.localLocation)
        case .ended, .cancelled, .failed:
            ended()
        default:
            break
        }
    }

    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        func gestureRecognizer(_ recognizer: UIGestureRecognizer,
                               shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool {
            other is UIPanGestureRecognizer && !(other.view is UIScrollView)
        }
    }
}

/// The land at one zoom, with a frame of land drawn around the map on every side, so the drawing still fills the map
/// when a pinch scales it down a little or a drag moves it. Drawn only when its size or zoom changes.
private struct WorldCoastline: View, Equatable {
    var frame: CGSize
    /// The world's width at full size.
    var contentWidth: CGFloat
    var zoom: MapZoom
    var palette: GlassMapPalette
    /// The Home card's still image: the map's size alone, no frame of land around it, moved by this
    /// (`GlassWorldMap.stillOffset`). Nil draws live, with the frame of land for the moves of the full screen.
    var stillOffset: CGSize?

    var body: some View {
        Canvas(rendersAsynchronously: true) { context, _ in
            let place = WorldLand.placement(frame: frame, contentWidth: contentWidth, zoom: zoom, still: stillOffset)
            let path = WorldLand.unitPath.applying(place)
            let ink = palette.ink
            context.fill(path, with: .color(ink.opacity(palette.land)), style: FillStyle(eoFill: true))
            context.stroke(path, with: .color(ink.opacity(palette.coast)), lineWidth: palette.coastWidth)
        }
    }
}

/// The land on a map 1 point wide, projected once, and where it goes in the drawing of a coastline or of the heat.
/// Free of the main thread: the Home card's still image is painted away from it, and the first to ask projects it.
private enum WorldLand {
    static let unitProjection: WorldProjection = {
        let atlas = WorldAtlas.shared
        let aspect = WorldProjection.aspectRatio(box: atlas.box)
        return WorldProjection(box: atlas.box, size: CGSize(width: 1, height: 1 / aspect))
    }()

    static let unitPath = Path(unitProjection.path(WorldAtlas.shared.land))

    /// The world at `contentWidth`, shown at `zoom`, inside a drawing with a frame of land around the map, or, for a
    /// still image, the map's size alone moved by `still`.
    static func placement(frame: CGSize, contentWidth: CGFloat, zoom: MapZoom, still: CGSize? = nil) -> CGAffineTransform {
        let origin = still ?? frame
        return CGAffineTransform(scaleX: contentWidth, y: contentWidth)
            .concatenating(zoom.transform)
            .concatenating(CGAffineTransform(translationX: origin.width, y: origin.height))
    }
}

/// The places of tasted wines painted on the land in the palette's tone: from each, a wash strong at the place
/// and fading out across the land around it, never over the sea; deeper and wider the more bottles came from there.
/// Washes that meet deepen each other, so a region dense with places darkens as a whole. Drawn, like the coastline, only when its size or zoom changes.
private struct WorldHeat: View, Equatable {
    var frame: CGSize
    var contentWidth: CGFloat
    var zoom: MapZoom
    var places: [GlassMapPin]
    var palette: GlassMapPalette
    /// As `WorldCoastline.stillOffset`.
    var stillOffset: CGSize?

    var body: some View {
        Canvas(rendersAsynchronously: true) { context, _ in
            let place = WorldLand.placement(frame: frame, contentWidth: contentWidth, zoom: zoom, still: stillOffset)
            context.clip(to: WorldLand.unitPath.applying(place), style: FillStyle(eoFill: true))
            // Closer in, the paint covers more of the map, though less of the land.
            let reach = pow(zoom.scale, 0.6)
            let tone = palette.heat
            for wine in places {
                let center = WorldLand.unitProjection.point(lon: wine.lon, lat: wine.lat).applying(place)
                let heat = GlassWorldMap.heat(wine.count)
                let strength = GlassWorldMap.heatOpacity(heat, floor: palette.heatFloor)
                let radius = GlassWorldMap.paintRadius(heat) * reach * palette.heatReach
                let wash = Gradient(stops: zip(palette.heatFade, [0, 0.25, 0.52, 0.8]).map { fade, location in
                    .init(color: tone.opacity(strength * fade), location: location)
                } + [.init(color: tone.opacity(0), location: 1)])
                // On the Home card the paint never leaves the place's continent: wine from Portugal stays in Europe.
                var context = context
                if palette.keepsToContinent {
                    let area = WorldContinents.area(lon: wine.lon, lat: wine.lat)
                    context.clip(to: Path(WorldLand.unitProjection.path(area.rings)).applying(place),
                                 style: FillStyle(eoFill: area.evenOdd))
                }
                context.fill(Path(ellipseIn: CGRect(x: center.x - radius, y: center.y - radius,
                                                    width: radius * 2, height: radius * 2)),
                             with: .radialGradient(wash, center: center, startRadius: 0, endRadius: radius))
            }
        }
    }
}

/// What the Home card's still image of the land was drawn for: drawn again only when one of these changes.
private struct StillLandKey: Equatable, Sendable {
    var frame: CGSize
    var zoom: MapZoom
    var places: [GlassMapPin]
    var palette: GlassMapPalette
    var scale: CGFloat

    /// The same map in a frame a point apart at most: too little to see, so its image serves.
    func isClose(to other: StillLandKey) -> Bool {
        zoom == other.zoom && places == other.places && palette == other.palette && scale == other.scale
            && abs(frame.width - other.frame.width) <= 1 && abs(frame.height - other.frame.height) <= 1
    }
}

/// The Home card's still images of the land and wine, kept apart from the view so a Home made again shows the map at
/// once instead of painting it again under the curtain.
///
/// Two are kept, newest first: the one showing and the one before, which stays under the curtain while the map with a
/// new place is painted. Each is the card's size at the screen's scale, about 1.5 MB.
@MainActor @Observable
private final class StillLandCache {
    static let shared = StillLandCache()
    static let limit = 2

    private var entries: [(key: StillLandKey, image: UIImage)] = []

    /// The image painted for this, or for the same map in a frame a point apart.
    func image(for key: StillLandKey) -> UIImage? {
        entries.first { $0.key == key }?.image ?? entries.first { $0.key.isClose(to: key) }?.image
    }

    /// An image is painted for these places, at whatever size: the map checks its frame and scale as it lays out.
    func hasImage(places: [GlassMapPin], palette: GlassMapPalette) -> Bool {
        entries.contains { $0.key.places == places && $0.key.palette == palette }
    }

    /// The last image painted in this palette, shown under the curtain while the next is painted.
    func latest(palette: GlassMapPalette) -> UIImage? {
        entries.first { $0.key.palette == palette }?.image
    }

    func store(_ image: UIImage, for key: StillLandKey) {
        entries.removeAll { $0.key == key }
        entries.insert((key, image), at: 0)
        if entries.count > Self.limit { entries.removeLast(entries.count - Self.limit) }
    }
}

/// The Home card's still image of the land and wine, painted with Core Graphics so it can be painted away from the
/// main thread: the same land, coast and washes as `WorldCoastline` and `WorldHeat` with a `stillOffset`.
private struct StillLandPainter: Sendable {
    var key: StillLandKey
    var contentWidth: CGFloat
    /// As `GlassWorldMap.stillOffset`.
    var offset: CGSize
    /// The palette's ink and heat, resolved on the main thread.
    var ink: Color.Resolved
    var heat: Color.Resolved

    func image() -> UIImage? {
        let frame = key.frame
        guard frame.width > 0, frame.height > 0, key.scale > 0 else { return nil }
        let format = UIGraphicsImageRendererFormat()
        format.scale = key.scale
        format.opaque = false
        return UIGraphicsImageRenderer(size: frame, format: format).image { renderer in
            paint(in: renderer.cgContext)
        }
    }

    private func paint(in context: CGContext) {
        let palette = key.palette
        let place = WorldLand.placement(frame: key.frame, contentWidth: contentWidth, zoom: key.zoom, still: offset)
        let land = WorldLand.unitPath.applying(place).cgPath

        context.addPath(land)
        context.setFillColor(color(ink, opacity: palette.land))
        context.fillPath(using: .evenOdd)
        context.addPath(land)
        context.setStrokeColor(color(ink, opacity: palette.coast))
        context.setLineWidth(palette.coastWidth)
        context.strokePath()

        context.saveGState()
        context.addPath(land)
        context.clip(using: .evenOdd)
        let reach = pow(key.zoom.scale, 0.6)
        let space = CGColorSpace(name: CGColorSpace.extendedSRGB) ?? CGColorSpaceCreateDeviceRGB()
        for wine in key.places {
            let center = WorldLand.unitProjection.point(lon: wine.lon, lat: wine.lat).applying(place)
            let heat = GlassWorldMap.heat(wine.count)
            let strength = GlassWorldMap.heatOpacity(heat, floor: palette.heatFloor)
            let radius = GlassWorldMap.paintRadius(heat) * reach * palette.heatReach
            let fades = zip(palette.heatFade, [0, 0.25, 0.52, 0.8] as [CGFloat])
            let colors = fades.map { color(self.heat, opacity: strength * $0.0) } + [color(self.heat, opacity: 0)]
            let locations = fades.map(\.1) + [1]
            guard let wash = CGGradient(colorsSpace: space, colors: colors as CFArray, locations: locations) else {
                continue
            }
            context.saveGState()
            // On the Home card the paint never leaves the place's continent: wine from Portugal stays in Europe.
            if palette.keepsToContinent {
                let area = WorldContinents.area(lon: wine.lon, lat: wine.lat)
                context.addPath(Path(WorldLand.unitProjection.path(area.rings)).applying(place).cgPath)
                context.clip(using: area.evenOdd ? .evenOdd : .winding)
            }
            context.drawRadialGradient(wash, startCenter: center, startRadius: 0, endCenter: center,
                                       endRadius: radius, options: [])
            context.restoreGState()
        }
        context.restoreGState()
    }

    /// The colour at `opacity` of its own, as SwiftUI's `opacity(_:)` gives it.
    private func color(_ resolved: Color.Resolved, opacity: Double) -> CGColor {
        var resolved = resolved
        resolved.opacity *= Float(opacity)
        return resolved.cgColor
    }
}

/// How the map paints the land and the places of tasted wines.
struct GlassMapPalette: Equatable {
    /// The tone of the places of tasted wines, and how strong one bottle paints its place.
    var heat: Color
    var heatFloor: Double
    /// How far the paint reaches, against the full screen's, and how strong it stays on its way out (at a quarter,
    /// half and four fifths of the way).
    var heatReach: CGFloat = 1
    var heatFade: [Double] = [1, 0.8, 0.45, 0.15]
    /// The paint of a place stays on its continent (`WorldContinents`).
    var keepsToContinent = false
    /// The colour of the land, the coasts and the names.
    var ink: Color = UVVAColor.creamFill
    /// How opaque the land is filled, and its coastline drawn, in the ink.
    var land: Double
    var coast: Double
    var coastWidth: CGFloat

    /// Over the photo of the hills: the wine of the lessons on faint land.
    static let fullScreen = GlassMapPalette(heat: UVVAColor.burgundy, heatFloor: 0.68, land: 0.1, coast: 0.5,
                                            coastWidth: 0.6)
    /// On the glass of the Home card (HOME-R06): white, full from the first bottle, on land and coasts strong enough
    /// to read at a glance, drawn in the same white as the rest of the Home's cards rather than in cream.
    static let homeCard = GlassMapPalette(heat: .white, heatFloor: 1, heatReach: 1.2, heatFade: [1, 0.95, 0.75, 0.35],
                                          keepsToContinent: true, ink: .white, land: 0.14, coast: 0.9, coastWidth: 0.8)
}

/// How far in the world map is and which part of it shows: points of the world at full size (`content`) are scaled by
/// `scale`, then moved by `offset`, into the map's `frame`. Along a side where the world is longer than the frame no
/// edge of it comes inside; along one where it is shorter, it stays in the middle.
struct MapZoom: Equatable {
    /// Past this the plain coastline grows too coarse.
    static let maxScale: CGFloat = 7

    var scale: CGFloat = 1
    var offset: CGSize = .zero
    /// Full screen: the map never shrinks below filling the frame, so no empty band shows above or below the world.
    var fills = false

    /// As far out as the map goes, the whole world in the frame (or, filling it, as tall as it), its middle in the
    /// middle of the frame.
    static func home(frame: CGSize, content: CGSize, fills: Bool = false) -> MapZoom {
        let scale = minScale(frame: frame, content: content, fills: fills)
        return MapZoom(scale: scale, offset: CGSize(width: (frame.width - content.width * scale) / 2,
                                                    height: (frame.height - content.height * scale) / 2),
                       fills: fills)
            .clamped(frame: frame, content: content)
    }

    /// Small enough to show the whole world in the frame; filling it, large enough to leave no empty band.
    static func minScale(frame: CGSize, content: CGSize, fills: Bool = false) -> CGFloat {
        fills ? max(frame.width / content.width, frame.height / content.height)
            : min(1, frame.width / content.width, frame.height / content.height)
    }

    var transform: CGAffineTransform {
        CGAffineTransform(a: scale, b: 0, c: 0, d: scale, tx: offset.width, ty: offset.height)
    }

    func apply(_ point: CGPoint) -> CGPoint {
        CGPoint(x: point.x * scale + offset.width, y: point.y * scale + offset.height)
    }

    /// At `scale`, with the point under `anchor` kept where it is.
    func zoomed(to scale: CGFloat, at anchor: CGPoint, frame: CGSize, content: CGSize) -> MapZoom {
        let scale = min(max(scale, Self.minScale(frame: frame, content: content, fills: fills)), Self.maxScale)
        let ratio = scale / self.scale
        return MapZoom(scale: scale,
                       offset: CGSize(width: anchor.x - (anchor.x - offset.width) * ratio,
                                      height: anchor.y - (anchor.y - offset.height) * ratio),
                       fills: fills)
            .clamped(frame: frame, content: content)
    }

    func moved(by translation: CGSize, frame: CGSize, content: CGSize) -> MapZoom {
        MapZoom(scale: scale, offset: CGSize(width: offset.width + translation.width,
                                             height: offset.height + translation.height), fills: fills)
            .clamped(frame: frame, content: content)
    }

    func clamped(frame: CGSize, content: CGSize) -> MapZoom {
        func axis(_ offset: CGFloat, frame: CGFloat, content: CGFloat) -> CGFloat {
            let length = content * scale
            return length >= frame ? min(0, max(frame - length, offset)) : (frame - length) / 2
        }
        return MapZoom(scale: scale,
                       offset: CGSize(width: axis(offset.width, frame: frame.width, content: content.width),
                                      height: axis(offset.height, frame: frame.height, content: content.height)),
                       fills: fills)
    }
}
