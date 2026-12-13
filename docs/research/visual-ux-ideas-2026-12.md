# Görsel ve işlev iyileştirmeleri (2026-12-13)

Yusuf 16 maddenin hepsini seçti. Dayanak: mevcut ekran görüntüleri (`docs/review/`) + iOS 26 HIG / loglama UX araştırması. Henüz kod yazılmadı.

Araştırmanın özeti: loglama sürtünmesi terk etmenin ana nedeni; ilk ve ikinci öğün onboarding'in asıl testi; set girişinde dokunuş sayısı ve yanlış dokunma (tek el, nefes nefese) belirleyici; iOS 26'da sistem bileşenleri yeniden derlenince cam görünümü kendiliğinden alır, özel sheet arka planları bunu bozar.

Ekranlarda gördüklerim:
- Bugün: protein/karbonhidrat/yağ çubukları aynı turuncu, ayırt etmek zor. Alttaki yüzen sekme çubuğu içeriği kesiyor.
- Antrenman: tamamlanan setler hepsi aynı pembe, aktif set belli değil. Dinlenme kartı alttaki egzersizi kapatıyor. Her egzersiz büyük bir kart, ekranda 1,5 egzersiz sığıyor.
- Ekle sheet'i: 4 büyük kutu ilk ekranın yarısını yiyor, son eklenenler aşağı itilmiş. Satırda hızlı ekleme yok.
- İlerleme: kilo kartı çift çerçeveli (kart içinde kart). Grafikler dokunulunca değer göstermiyor.

## Dalgalar

**1. Loglama hızı**
- Ekle sheet'i sadeleştir: arama üstte, 4 kutu tek satır kısayol şeridi, son yenenler öne.
- Satırda tek dokunuş `+`: son porsiyonla ekle (son eklenenler, kayıtlı öğünler).
- Bugün'de satır kaydırma: sağa = bugüne tekrar ekle, sola = sil.
- Saate göre öneri: kahvaltı/öğle/akşam penceresinde "dünkü X'i ekle" kartı.

**2. Antrenman ekranı**
- Büyük +/- adım butonları (kg ±2,5, tekrar ±1).
- Biten seti kilitle (uzun basınca düzenle).
- Set rengi ayrımı: biten soluk onay, aktif vurgulu, bekleyen nötr.
- Odak modu: aktif egzersiz açık, biten egzersizler tek satıra daralır; dinlenme çubuğu ince şerit, içeriği kapatmaz.

**3. Görsel**
- Makro renk ayrımı (turuncu ailesinden üç ton + çubuk etiketleri).
- Grafikte dokunup değer okuma (kilo, haftalık kalori); kilo kartındaki çift çerçeve temizliği.
- iOS 26 cam: sekme çubuğu kaydırınca küçülsün (`tabBarMinimizeBehavior`), sheet'lerde özel arka planı kaldır.
- Koyu mod: screenshots job'ına koyu mod ekle, bozuk yerleri düzelt.

**4. Cila**
- Animasyon + haptic (halka dolması, sayı akışı, PR kutlaması), Reduce Motion'a saygılı.
- İlk açılış rehberi: boş durumlarda ilk öğün / ilk antrenman yönlendirmesi, örnek program.
- Erişilebilirlik: Dynamic Type büyük boyutlar, VoiceOver etiketleri, kontrast.
- Etkileşimli widget: su/hızlı kcal düğmesi (App Intent gerektirir; "App Intents paketi" fikriyle ortak zemin).

## Notlar
- Dalga 1 ve 2 en büyük günlük kullanım kazancı. Dalga 3-4 çoğu görsel; screenshots job ile doğrulanır.
- Yeni ekran/rota gerekirse `-UNFAT_SCREEN` fixture'ı eklenir, `filemap.md` güncellenir.
- Hepsi derleme + test CI'da; cihazda his kontrolü (özellikle set girişi) Yusuf'ta.
