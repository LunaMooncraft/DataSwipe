import Photos
import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var library: PhotoLibrary
    @State private var confirmDelete = false
    @State private var errorMessage: String?

    var body: some View {
        Group {
            switch library.access {
            case .unknown:
                ProgressView()
                    .task { await library.requestAccess() }
            case .denied:
                deniedView
            case .granted:
                swipeView
            }
        }
    }

    // MARK: - Main view

    private var swipeView: some View {
        VStack(spacing: 16) {
            header

            ZStack {
                if library.queue.isEmpty {
                    doneView
                } else {
                    // The top card is drawn last so it sits in front.
                    ForEach(Array(library.queue.prefix(2)).reversed(), id: \.localIdentifier) { asset in
                        PhotoCard(asset: asset) { keep in
                            decide(asset, keep: keep)
                        }
                        .id(asset.localIdentifier)
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .padding(.horizontal)

            buttons
        }
        .padding(.vertical)
        .confirmationDialog(
            "Delete \(library.toDelete.count) photos?",
            isPresented: $confirmDelete,
            titleVisibility: .visible
        ) {
            Button("Delete \(library.toDelete.count) photos", role: .destructive) {
                Task { await deleteMarked() }
            }
        } message: {
            Text("The photos go to \"Recently Deleted\", where you can restore them for 30 days.")
        }
        .alert("Couldn't delete photos", isPresented: .constant(errorMessage != nil)) {
            Button("OK") { errorMessage = nil }
        } message: {
            Text(errorMessage ?? "")
        }
    }

    private var header: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text("DataSwipe").font(.title2.bold())
                Text("\(library.queue.count) of \(library.totalCount) left · \(library.keptCount) kept")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Menu {
                Picker("Order", selection: $library.order) {
                    ForEach(PhotoLibrary.Order.allCases) { order in
                        Text(order.title).tag(order)
                    }
                }
                if library.order == .random {
                    Button("Shuffle again", systemImage: "shuffle") {
                        library.order = .random
                    }
                }
            } label: {
                Image(systemName: library.order == .random ? "shuffle" : "arrow.up.arrow.down")
                    .font(.headline)
                    .frame(width: 36, height: 36)
            }
            Button {
                confirmDelete = true
            } label: {
                Label("\(library.toDelete.count)", systemImage: "trash")
                    .font(.headline)
            }
            .buttonStyle(.borderedProminent)
            .tint(.red)
            .disabled(library.toDelete.isEmpty)
        }
        .padding(.horizontal)
    }

    private var buttons: some View {
        HStack(spacing: 32) {
            roundButton("xmark", color: .red, size: 64) {
                if let first = library.queue.first { decide(first, keep: false) }
            }
            .disabled(library.queue.isEmpty)

            roundButton("arrow.uturn.backward", color: .gray, size: 48) {
                withAnimation { library.undo() }
            }
            .disabled(!library.canUndo)

            roundButton("heart.fill", color: .green, size: 64) {
                if let first = library.queue.first { decide(first, keep: true) }
            }
            .disabled(library.queue.isEmpty)
        }
    }

    private func roundButton(_ systemImage: String, color: Color, size: CGFloat, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: size * 0.4, weight: .bold))
                .foregroundStyle(color)
                .frame(width: size, height: size)
                .background(Circle().fill(Color(.systemBackground)))
                .shadow(color: .black.opacity(0.15), radius: 6, y: 3)
        }
    }

    // MARK: - Other states

    private var doneView: some View {
        VStack(spacing: 12) {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 60))
                .foregroundStyle(.green)
            Text("You've seen all your photos!").font(.title3.bold())
            if !library.toDelete.isEmpty {
                Text("Tap the trash can at the top to delete \(library.toDelete.count) photos.")
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.secondary)
            }
            Button("Start over") { library.reload() }
                .padding(.top, 8)
        }
        .padding()
    }

    private var deniedView: some View {
        VStack(spacing: 16) {
            Image(systemName: "photo.on.rectangle.angled")
                .font(.system(size: 56))
                .foregroundStyle(.secondary)
            Text("No access to your photos").font(.title3.bold())
            Text("Allow DataSwipe to access your photos in Settings.")
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
            Button("Open Settings") {
                if let url = URL(string: UIApplication.openSettingsURLString) {
                    UIApplication.shared.open(url)
                }
            }
            .buttonStyle(.borderedProminent)
        }
        .padding(32)
    }

    // MARK: - Actions

    private func decide(_ asset: PHAsset, keep: Bool) {
        withAnimation(.easeOut(duration: 0.15)) {
            if keep {
                library.keep(asset)
            } else {
                library.markForDeletion(asset)
            }
        }
    }

    private func deleteMarked() async {
        do {
            try await library.deleteMarked()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
