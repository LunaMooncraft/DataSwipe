import Photos
import SwiftUI

/// A photo card that can be swiped left (delete) or right (keep).
struct PhotoCard: View {
    let asset: PHAsset
    /// Called after the swipe: true = keep, false = delete.
    let onDecision: (Bool) -> Void

    @EnvironmentObject private var library: PhotoLibrary
    @Environment(\.displayScale) private var displayScale
    @State private var image: UIImage?
    @State private var offset: CGSize = .zero

    private let swipeThreshold: CGFloat = 110

    var body: some View {
        GeometryReader { geo in
            ZStack {
                Color(.secondarySystemBackground)

                if let image {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFit()
                } else {
                    ProgressView()
                }

                stamp
            }
            .overlay(alignment: .bottomLeading) { dateLabel }
            .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
            .shadow(color: .black.opacity(0.15), radius: 8, y: 4)
            .offset(offset)
            .rotationEffect(.degrees(Double(offset.width / 18)))
            .gesture(
                DragGesture()
                    .onChanged { offset = $0.translation }
                    .onEnded { value in
                        if value.translation.width > swipeThreshold {
                            flyOut(keep: true, width: geo.size.width)
                        } else if value.translation.width < -swipeThreshold {
                            flyOut(keep: false, width: geo.size.width)
                        } else {
                            withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
                                offset = .zero
                            }
                        }
                    }
            )
            .task(id: asset.localIdentifier) {
                let size = CGSize(
                    width: geo.size.width * displayScale,
                    height: geo.size.height * displayScale
                )
                image = await library.image(for: asset, targetSize: size)
            }
        }
    }

    /// "KEEP" / "DELETE" stamp that fades in while swiping.
    private var stamp: some View {
        let progress = min(abs(offset.width) / swipeThreshold, 1)
        let keep = offset.width > 0
        return Text(keep ? "KEEP" : "DELETE")
            .font(.system(size: 34, weight: .heavy))
            .foregroundStyle(keep ? .green : .red)
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .stroke(keep ? .green : .red, lineWidth: 4)
            )
            .rotationEffect(.degrees(keep ? -15 : 15))
            .opacity(Double(progress))
    }

    @ViewBuilder
    private var dateLabel: some View {
        if let date = asset.creationDate {
            Text(date.formatted(date: .long, time: .omitted))
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.white)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(.black.opacity(0.45), in: Capsule())
                .padding(12)
        }
    }

    private func flyOut(keep: Bool, width: CGFloat) {
        withAnimation(.easeOut(duration: 0.2)) {
            offset = CGSize(width: keep ? width * 1.5 : -width * 1.5, height: offset.height)
        }
        Task {
            try? await Task.sleep(for: .milliseconds(200))
            onDecision(keep)
        }
    }
}
