import SwiftUI
import UIKit

struct AnimatedGifView: UIViewRepresentable {
    let url: URL

    func makeUIView(context: Context) -> UIImageView {
        let view = UIImageView()
        view.contentMode = .scaleAspectFit
        view.clipsToBounds = true
        view.backgroundColor = .clear
        return view
    }

    func updateUIView(_ uiView: UIImageView, context: Context) {
        guard let data = try? Data(contentsOf: url),
              let image = UIImage(data: data) else {
            uiView.image = nil
            return
        }
        uiView.image = image
    }
}
