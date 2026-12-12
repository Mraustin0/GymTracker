import SwiftUI
import UIKit

/// Thin bridge from SwiftUI's `.sheet` to `UIActivityViewController` so share
/// presentation waits for the image to finish rendering before the sheet
/// opens.
struct ShareSheet: UIViewControllerRepresentable {
    let items: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}

/// `.sheet(item:)` needs `Identifiable`; `UIImage` isn't. Thin wrapper.
struct ShareImageItem: Identifiable {
    let id = UUID()
    let image: UIImage
}
