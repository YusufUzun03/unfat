import SwiftUI

/// Disclaimer and the formulas behind the numbers (App Store guideline 1.4.1).
/// Values match `UnFatCore`; update both together.
struct MethodologyView: View {
    var body: some View {
        List {
            Section {
                Text("UnFat bir tıbbi cihaz değildir ve tıbbi tavsiye vermez. Hesaplanan değerler nüfus ortalamalarına dayanan tahminlerdir. Hamileysen, emziriyorsan, 18 yaşından küçüksen, bir hastalığın veya yeme bozukluğu geçmişin varsa hedef belirlemeden önce bir doktora ya da diyetisyene danış.")
            } header: {
                Text("Uyarı")
            }

            Section("Enerji") {
                MethodRow(title: "Bazal metabolizma", detail: "Mifflin-St Jeor denklemi: 10 × kilo + 6,25 × boy − 5 × yaş, erkekte +5, kadında −161.")
                MethodRow(title: "Günlük harcama", detail: "Bazal metabolizma × seçtiğin aktivite düzeyinin katsayısı.")
                MethodRow(title: "Kalori hedefi", detail: "1 kg vücut ağırlığı yaklaşık 7.700 kcal sayılır. Haftalık hedef hız, vücut ağırlığının en fazla yüzde 1'i olacak şekilde günlük açığa ya da fazlaya çevrilir.")
                MethodRow(title: "Alt sınır uyarısı", detail: "Hedef kadınlarda 1.200, erkeklerde 1.500 kcal'nin ya da bazal metabolizmanın altına düşerse uyarı gösterilir.")
            }

            Section("İlerleme") {
                MethodRow(title: "Eğilim kilosu", detail: "Günlük tartı dalgalanmalarını yumuşatmak için üstel hareketli ortalama (α = 0,1, yaklaşık 10 gün).")
                MethodRow(title: "Uyarlanan harcama", detail: "En az 14 gün, 10 tartı ve 10 kayıtlı gün olunca: ortalama alım − eğilim değişimi × 7.700 / gün sayısı. Öneri haftada en fazla yüzde 15 değişir ve sen onaylamadan hedefin değişmez.")
            }

            Section("Antrenman") {
                MethodRow(title: "Yakılan enerji", detail: "Net enerji: (MET − 1) × 3,5 × kilo / 200 × dakika. Dinlenme harcaması zaten günlük hesapta olduğu için çıkarılır. MET değerleri egzersiz türüne göre Compendium of Physical Activities'ten alınır.")
                MethodRow(title: "Tahmini 1 tekrar maksimum", detail: "Epley formülü: ağırlık × (1 + tekrar / 30). Yalnızca 10 ve altı tekrarlı setler için gösterilir.")
            }

            Section("Besin değerleri") {
                Text("Hazır yemeklerin değerleri USDA FoodData Central'daki malzemelerden tarifle hesaplanır; barkodlu ürünler Open Food Facts'ten gelir. Gerçek değerler tarife, porsiyona ve markaya göre değişebilir.")
            }
        }
        .navigationTitle("Yöntem ve uyarı")
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// Data sources and licenses (ODbL attribution for Open Food Facts).
struct AcknowledgementsView: View {
    var body: some View {
        List {
            Section {
                MethodRow(title: "Open Food Facts", detail: "Markalı ve barkodlu ürün verileri, Open Food Facts katkıcıları. Türkiye'de satılan ürünlerden türetilen veri tabanı uygulamayla birlikte gelir ve aynı lisansla (ODbL 1.0) github.com/YusufUzun03/unfat/tree/master/tools/off adresinde paylaşılır. İçerik Database Contents License 1.0.")
                Link("openfoodfacts.org", destination: URL(string: "https://world.openfoodfacts.org")!)
            }
            Section {
                MethodRow(title: "USDA FoodData Central", detail: "Malzeme besin değerleri, SR Legacy (Nisan 2018). Kamu malı (CC0 1.0).")
                Link("fdc.nal.usda.gov", destination: URL(string: "https://fdc.nal.usda.gov")!)
            }
            Section {
                MethodRow(title: "free-exercise-db", detail: "Egzersiz adları ve kas grupları. The Unlicense.")
                Link("github.com/yuhonas/free-exercise-db", destination: URL(string: "https://github.com/yuhonas/free-exercise-db")!)
            }
            Section {
                MethodRow(title: "Compendium of Physical Activities", detail: "Egzersizlerin MET değerleri (2024 Adult Compendium, Herrmann ve ark.).")
            }
        }
        .navigationTitle("Kaynaklar ve lisanslar")
        .navigationBarTitleDisplayMode(.inline)
    }
}

private struct MethodRow: View {
    let title: LocalizedStringKey
    let detail: LocalizedStringKey

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.xxs) {
            Text(title).font(.headline)
            Text(detail).font(.subheadline).foregroundStyle(Palette.secondaryLabel)
        }
        .padding(.vertical, Spacing.xxs)
    }
}
