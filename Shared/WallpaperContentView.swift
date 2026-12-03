//
//  WallpaperContentView.swift
//  W4llsky — shared by the app and the screen saver bundle.
//
//  Layer-backed host for the video: a blurred backdrop layer underneath, the
//  AVPlayerLayer on top. Manually added sublayers inherit neither the view's
//  size nor its contentsScale, so both are re-synced on every geometry or
//  backing-property change — a sublayer left at contentsScale 1 renders the
//  video at half resolution on a Retina display.
//

import AVFoundation
import AppKit

final class WallpaperContentView: NSView {
    let videoLayer: AVPlayerLayer
    let backdropLayer = CALayer()

    /// > 1 draws the video layer larger than the view, which crops it — see
    /// `VideoPresentation.zoom`. The root layer masks, so nothing spills out.
    var videoZoom: CGFloat = 1 {
        didSet { if videoZoom != oldValue { syncLayers() } }
    }

    init(videoLayer: AVPlayerLayer) {
        self.videoLayer = videoLayer
        super.init(frame: .zero)

        wantsLayer = true
        layer?.backgroundColor = NSColor.black.cgColor
        layer?.masksToBounds = true

        backdropLayer.contentsGravity = .resizeAspectFill
        backdropLayer.masksToBounds = true
        backdropLayer.isHidden = true
        for sublayer in [backdropLayer, videoLayer as CALayer] {
            sublayer.actions = Self.noGeometryAnimation
        }

        layer?.addSublayer(backdropLayer)
        layer?.addSublayer(videoLayer)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("not used from a nib") }

    override func setFrameSize(_ newSize: NSSize) {
        super.setFrameSize(newSize)
        syncLayers()
    }

    override func layout() {
        super.layout()
        syncLayers()
    }

    override func viewDidChangeBackingProperties() {
        super.viewDidChangeBackingProperties()
        syncLayers()
    }

    /// Resolution/arrangement changes would otherwise animate the layers into place over
    /// ~0.25s, which reads as a glitch on a wallpaper. Per-layer `actions` rather than a
    /// `CATransaction.setDisableActions`: an outermost explicit transaction commits
    /// *synchronously*, and in the saver that commit deadlocked inside QuartzCore
    /// (`CA::Context::send_deferrals` against `CA::Fence::Observer`) with the lock
    /// screen's fence in flight, which left the lock screen black until the process died.
    static let noGeometryAnimation: [String: CAAction] = [
        "bounds": NSNull(), "position": NSNull(), "contentsScale": NSNull(),
    ]

    private func syncLayers() {
        let scale = window?.backingScaleFactor ?? layer?.contentsScale ?? 2
        for sublayer in [backdropLayer, videoLayer as CALayer] {
            sublayer.contentsScale = scale
        }
        backdropLayer.frame = bounds
        // Negative insets: the layer grows around the view's centre, so the crop is
        // centred like every other gravity here.
        videoLayer.frame = bounds.insetBy(
            dx: bounds.width * (1 - videoZoom) / 2,
            dy: bounds.height * (1 - videoZoom) / 2
        )
    }
}
