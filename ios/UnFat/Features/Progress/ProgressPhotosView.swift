import PhotosUI
import SwiftData
import SwiftUI

/// Progress photos: stored in the local-only store, never synced or uploaded.
struct ProgressPhotosView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \ProgressPhoto.date, order: .reverse) private var photos: [ProgressPhoto]
    @State private var picked: PhotosPickerItem?
    @State private var viewing: ProgressPhoto?

    private let columns = [GridItem(.adaptive(minimum: 100), spacing: Spacing.xs)]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.md) {
                Text("Fotoğraflar yalnızca bu cihazda saklanır; iCloud'a veya başka bir yere gönderilmez.")
                    .font(.footnote)
                    .foregroundStyle(Palette.secondaryLabel)
                if photos.isEmpty {
                    Text("Henüz fotoğraf yok.").foregroundStyle(Palette.secondaryLabel)
                } else {
                    LazyVGrid(columns: columns, spacing: Spacing.xs) {
                        ForEach(photos, id: \.uuid) { photo in
                            Button { viewing = photo } label: { thumbnail(photo) }
                                .buttonStyle(.plain)
                                .contextMenu {
                                    Button("Sil", systemImage: "trash", role: .destructive) {
                                        context.delete(photo)
                                        try? context.save()
                                    }
                                }
                        }
                    }
                }
            }
            .padding()
        }
        .background(Palette.groupedBackground)
        .navigationTitle("Fotoğraflar")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                PhotosPicker(selection: $picked, matching: .images) { Image(systemName: "plus") }
                    .accessibilityLabel(Text("Fotoğraf ekle"))
            }
        }
        .onChange(of: picked) { _, item in
            guard let item else { return }
            Task {
                if let data = try? await item.loadTransferable(type: Data.self) {
                    context.insert(ProgressPhoto(imageData: data))
                    try? context.save()
                }
                picked = nil
            }
        }
        .sheet(item: $viewing) { photo in
            NavigationStack {
                VStack {
                    if let image = uiImage(photo) {
                        Image(uiImage: image).resizable().scaledToFit()
                    }
                }
                .navigationTitle(photo.date.formatted(.dateTime.day().month(.wide).year()))
                .navigationBarTitleDisplayMode(.inline)
            }
        }
    }

    private func uiImage(_ photo: ProgressPhoto) -> UIImage? {
        photo.imageData.flatMap(UIImage.init(data:))
    }

    private func thumbnail(_ photo: ProgressPhoto) -> some View {
        ZStack {
            Palette.track
            if let image = uiImage(photo) {
                Image(uiImage: image).resizable().scaledToFill()
            }
        }
        .frame(height: 130)
        .clipShape(RoundedRectangle(cornerRadius: 10))
        .overlay(alignment: .bottomLeading) {
            Text(photo.date, format: .dateTime.day().month(.abbreviated))
                .font(.caption2)
                .padding(4)
                .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 6))
                .padding(4)
        }
    }
}

extension ProgressPhoto: Identifiable {
    var id: UUID { uuid }
}
