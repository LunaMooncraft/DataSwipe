import Photos
import UIKit

/// Loads photos from the library and keeps track of which ones should be deleted.
/// Nothing is deleted until the user taps "Delete". iOS then asks for confirmation,
/// and the photos go to the "Recently Deleted" album first.
@MainActor
final class PhotoLibrary: ObservableObject {
    enum Access { case unknown, granted, denied }

    enum Order: String, CaseIterable, Identifiable {
        case random, newestFirst, oldestFirst
        var id: String { rawValue }
        var title: String {
            switch self {
            case .random: "Random"
            case .newestFirst: "Newest first"
            case .oldestFirst: "Oldest first"
            }
        }
    }

    /// Order in which photos are shown. Saved so it is remembered between launches.
    @Published var order: Order = Order(rawValue: UserDefaults.standard.string(forKey: "order") ?? "") ?? .random {
        didSet {
            UserDefaults.standard.set(order.rawValue, forKey: "order")
            queue = sorted(queue)
        }
    }

    @Published private(set) var access: Access = .unknown
    /// Photos that still need to be reviewed (newest first).
    @Published private(set) var queue: [PHAsset] = []
    /// Photos that were swiped left.
    @Published private(set) var toDelete: [PHAsset] = []
    @Published private(set) var keptCount = 0
    @Published private(set) var totalCount = 0

    /// History for "Undo": (photo, was it marked for deletion?)
    private var history: [(asset: PHAsset, markedForDeletion: Bool)] = []
    private let imageManager = PHCachingImageManager()

    var canUndo: Bool { !history.isEmpty }

    func requestAccess() async {
        let status = await PHPhotoLibrary.requestAuthorization(for: .readWrite)
        switch status {
        case .authorized, .limited:
            access = .granted
            reload()
        default:
            access = .denied
        }
    }

    func reload() {
        let options = PHFetchOptions()
        options.sortDescriptors = [NSSortDescriptor(key: "creationDate", ascending: false)]
        let result = PHAsset.fetchAssets(with: .image, options: options)

        var assets: [PHAsset] = []
        assets.reserveCapacity(result.count)
        result.enumerateObjects { asset, _, _ in assets.append(asset) }

        queue = sorted(assets)
        totalCount = assets.count
        toDelete = []
        keptCount = 0
        history = []
    }

    func keep(_ asset: PHAsset) {
        guard removeFromQueue(asset) else { return }
        keptCount += 1
        history.append((asset, false))
    }

    func markForDeletion(_ asset: PHAsset) {
        guard removeFromQueue(asset) else { return }
        toDelete.append(asset)
        history.append((asset, true))
    }

    func undo() {
        guard let last = history.popLast() else { return }
        if last.markedForDeletion {
            toDelete.removeAll { $0.localIdentifier == last.asset.localIdentifier }
        } else {
            keptCount -= 1
        }
        queue.insert(last.asset, at: 0)
    }

    /// Deletes all marked photos at once. Throws if the user taps "Don't Allow"
    /// in the iOS dialog, in which case the list is kept.
    func deleteMarked() async throws {
        let assets = toDelete
        guard !assets.isEmpty else { return }
        try await PHPhotoLibrary.shared().performChanges {
            PHAssetChangeRequest.deleteAssets(assets as NSArray)
        }
        toDelete = []
        totalCount -= assets.count
        // Deleted photos can no longer be restored in the app (only in "Recently Deleted").
        history.removeAll { $0.markedForDeletion }
    }

    func image(for asset: PHAsset, targetSize: CGSize) async -> UIImage? {
        let options = PHImageRequestOptions()
        options.deliveryMode = .highQualityFormat // delivers exactly one image
        options.resizeMode = .fast
        options.isNetworkAccessAllowed = true // download photos from iCloud if needed

        return await withCheckedContinuation { continuation in
            imageManager.requestImage(
                for: asset,
                targetSize: targetSize,
                contentMode: .aspectFit,
                options: options
            ) { image, _ in
                continuation.resume(returning: image)
            }
        }
    }

    private func sorted(_ assets: [PHAsset]) -> [PHAsset] {
        switch order {
        case .random:
            return assets.shuffled()
        case .newestFirst:
            return assets.sorted { ($0.creationDate ?? .distantPast) > ($1.creationDate ?? .distantPast) }
        case .oldestFirst:
            return assets.sorted { ($0.creationDate ?? .distantPast) < ($1.creationDate ?? .distantPast) }
        }
    }

    /// Removes the photo from the queue. Returns false if it was not (or no longer) in it.
    private func removeFromQueue(_ asset: PHAsset) -> Bool {
        if queue.first?.localIdentifier == asset.localIdentifier {
            queue.removeFirst()
            return true
        }
        guard let index = queue.firstIndex(where: { $0.localIdentifier == asset.localIdentifier }) else {
            return false
        }
        queue.remove(at: index)
        return true
    }
}
