import Foundation
import SwiftUI
import AVKit

struct StreamRequest: Identifiable, Equatable {
    let id = UUID()
    let url: URL
    let title: String
    let referer: String
    let cookieHeader: String
    let userAgent: String
}

struct NativePlayerView: UIViewControllerRepresentable {
    let request: StreamRequest
    let onDismiss: () -> Void

    func makeUIViewController(context: Context) -> AVPlayerViewController {
        var headers: [String: String] = [
            "Origin": AppConfig.playerOrigin,
            "Referer": request.referer.isEmpty ? AppConfig.playerReferer : request.referer,
            "Accept-Language": AppConfig.acceptLanguage,
            "User-Agent": request.userAgent.isEmpty ? AppConfig.userAgent : request.userAgent,
        ]
        if !request.cookieHeader.isEmpty {
            headers["Cookie"] = request.cookieHeader
        }

        let asset = AVURLAsset(
            url: request.url,
            options: ["AVURLAssetHTTPHeaderFieldsKey": headers]
        )
        let item = AVPlayerItem(asset: asset)
        let player = AVPlayer(playerItem: item)
        player.automaticallyWaitsToMinimizeStalling = true

        let controller = AVPlayerViewController()
        controller.player = player
        controller.allowsPictureInPicturePlayback = true
        controller.canStartPictureInPictureAutomaticallyFromInline = true
        controller.entersFullScreenWhenPlaybackBegins = false
        controller.delegate = context.coordinator

        player.play()
        return controller
    }

    func updateUIViewController(_ uiViewController: AVPlayerViewController, context: Context) {}

    func makeCoordinator() -> Coordinator {
        Coordinator(onDismiss: onDismiss)
    }

    final class Coordinator: NSObject, AVPlayerViewControllerDelegate {
        let onDismiss: () -> Void

        init(onDismiss: @escaping () -> Void) {
            self.onDismiss = onDismiss
        }

        func playerViewController(
            _ playerViewController: AVPlayerViewController,
            willEndFullScreenPresentationWithAnimationCoordinator coordinator: UIViewControllerTransitionCoordinator
        ) {
            coordinator.animate(alongsideTransition: nil) { _ in
                playerViewController.player?.pause()
                self.onDismiss()
            }
        }
    }
}
