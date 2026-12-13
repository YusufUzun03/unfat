# Büyük çaplı yenilik fikirleri (2026-12-13)

Kaynak: mevcut UnFat kapsamı (SPEC, PLAN, KARARLAR, ilk dalga sonrası durum) + web taraması. Sınırlar: rakip bilgileri uygulama mağazası sayfaları, üretici blogları ve haber siteleri; yani taraflı ve eksik. Watch/CI maddesi için çalışan bir örnek bulamadım (doğrulanmadı). Hiçbir şey uygulanmadı.

Elenenler (KARARLAR): AI/foto tanıma, Firebase, tekrar önerilmedi. Etiketler: **K** bir oturum, **O** birkaç oturum, **B** çok oturum / riskli.

## 1. Piyasada ne değişti (2026)

| Gelişme | Anlamı |
|---|---|
| MacroFactor, Ocak 2026'da ayrı **Workouts** uygulaması çıkardı: plan kuran, girdikçe ayarlayan, set aralığı genişleten ilerleme motoru; aylık ~6 $ (yıllık). Beslenme ile antrenman **henüz birbirine bağlı değil**. | Bu boşluk açık. Tek uygulamada kalori + antrenman koordinasyonu UnFat'ın doğal farkı. |
| Hevy, Şubat 2026'da **Trainer** çıkardı: program üretir, ağırlığı performansa göre kendisi ilerletir, takıldığında uyarır. Abonelik içinde. Ayrıca Strava senkronu, kas ısı haritası. | Akıllı program/ilerleme artık "olması beklenen" özellik. Ücretli duvarın arkasında; UnFat ücretsiz verebilir. |
| Strava (Mayıs 2026) set/tekrar/kas grubu ile kuvvet antrenmanı desteği ekledi. | Kuvvet verisinin dışarı akışı (Health, Strava) değer kazanıyor. |
| Recovery/hazırlık uygulamaları (Athlytic, FitSight vb.) HRV, uyku, nabızla skor veriyor; çoğu Apple Watch istiyor. | Kalabalık alan, Watch bağımlı, doğruluk tartışmalı. |
| Apple: App Intents widget, kontrol merkezi, Spotlight ve Siri'nin ortak temeli; etkileşimli snippet'ler. | Altyapımız (Live Activity intent'leri) zaten var; düşük riskle genişler. |
| Türkiye: şikayetler Türk yemeği eksikliği, aynı yemeğe çok farklı kalorili kayıt, saçma kalori değerleri, ücretli duvar. | UnFat'ın seed + OFF Türkiye paketi bunu kapatıyor; açık kalan: paketsiz ürünler ve ev yemeği/tarif. |

## 2. Fikirler (öneri sırasıyla)

### A. Akıllı program ve ilerleme motoru (B) — en büyük kaldıraç
Kural tabanlı, AI değil. Hedef, gün sayısı, ekipmana göre program önerir; her egzersiz için bir sonraki antrenmanın ağırlık/tekrarını söyler.
- **Verir:** Hevy Trainer / MacroFactor Workouts / Fitbod'un ücretli çekirdeğinin ücretsiz karşılığı. "Ne yükleyeyim?" sorusu biter.
- **Zaten elimizde:** e1RM, çift ilerleme önerisi, RPE alanı, kas hacmi hedef aralıkları, set tipleri, geçmiş. Eksik: egzersiz başına kural seçimi, takılma (plateau) ve deload tespiti, hacim hedefine göre set ekle/çıkar önerisi, program üretici.
- **Mantık UnFatCore'da, testli** (CI'ya uygun, Mac gerekmez). Parça parça gidebilir: (1) ilerleme kuralları + takılma uyarısı (O), (2) program üretici (O), (3) haftalık hacim ayarı (O).
- **Risk:** Yanlış öneri güveni yıkar; muhafazakâr varsayılanlar ve "neden bu öneri" satırı şart.

### B. Antrenman–beslenme koordinasyonu (O-B) — rakiplerde yok
Antrenman günü / dinlenme günü hedefleri, haftalık check-in'e antrenman yükünün eklenmesi, deload haftasında kalori önerisi, kuvvet kaybı + kilo kaybı birlikte gelirse "açığı küçült" uyarısı.
- **Verir:** İki ayrı uygulamayı birleştirmenin gerçek gerekçesi. MacroFactor Workouts'ta olmayan şey.
- **Elimizde:** adaptif TDEE, haftalık check-in (yeni), antrenman kcal, makro hedefleri. Eksik: gün tipine göre hedef (kalori/karbonhidrat döngüsü), check-in'e kuvvet trendi.
- **Risk:** Sağlık iddiası; "öneri, tavsiye değil" dili (1.4.1) ve alt sınır kontrolleri korunmalı.

### C. Siri, Kısayollar, Kontrol Merkezi, Eylem Düğmesi, Spotlight (O) — en iyi fayda/risk
"Su ekle", "250 kcal ekle", "dünkü öğünü kopyala", "antrenmanı başlat", "seti tamamla"; Kontrol Merkezi/Kilit ekranı düğmesi; Eylem Düğmesine antrenman başlat; Spotlight'ta son yiyecekler ve kayıtlı öğünler.
- **Verir:** Loglama süresi saniyelere iner, uygulama açmadan kayıt; Hevy kullanıcılarının istediği özellik.
- **Elimizde:** Live Activity `LiveActivityIntent`'leri, App Group snapshot. Yeni altyapı yok.
- **Risk:** Düşük. Arka plan intent'inde SwiftData erişimi dikkat ister (widget'lar DB okumaz kuralı: intent'ler uygulama sürecinde çalışmalı). Cihazda test şart.

### D. Besin etiketi okuma (OCR) + barkod düzeltme (O)
Barkod bulunamazsa etiketin besin tablosunu kamerayla oku (Vision text recognition, cihaz içi), değerleri ayrıştır, kendi yiyeceğin olarak kaydet. OFF yanlışsa "düzelt" ile yerel kayıt.
- **Verir:** Barkodsuz/paketsiz ve yanlış kayıtlı ürün şikayeti (en sık kalori uygulaması sorunu) kapanır; veritabanını sen büyütmeden doldurursun.
- **Not:** Etiket metni okumak yemek tanıma değil; KARARLAR'daki AI kararına yaklaşıyor, yine de senin onayın şart. Ayrıştırma mantığı (Türkçe etiket kalıpları: "Enerji", "Yağ", "Karbonhidrat"...) UnFatCore'da testlenebilir.
- **Risk:** OCR hataları: sonuçta her zaman onay/düzenleme ekranı gerekir.

### E. Tarif oluşturucu (O-B) — non-goal'dan çıkarılırsa
Malzeme listesi + porsiyon sayısı → porsiyon başı makro; kayıtlı öğün altyapısının (`SavedMeal`) genişletilmişi.
- **Verir:** Türkiye'de en büyük açık: ev yemeği. Her annenin/kendi yemeğinin kalorisi doğru çıkar.
- **Elimizde:** SavedMeal, seed yiyecekler, snapshot modeli. Eksik: yield/porsiyon, pişirme kaybı (ham/pişmiş) notu.
- **Risk:** Orta, kapsam genişleyebilir; sadece "malzeme + porsiyon" ile sınırlı tut.

### F. Apple Watch uygulaması (B, riskli) — non-goal; sadece spike önerilir
Bileğinden set tamamla, dinlenme sayacı titreşimi, kalp atışı.
- **Verir:** Hevy'nin en sevilen özelliği; Live Activity'nin Watch'a yansıdığını bilgi olarak biliyorum ama bu taramada doğrulamadım; doğruysa marjinal kazanç sınırlı.
- **Mac yok:** XcodeGen + watchOS hedefini CI'da derleyip TestFlight'a gömmek doğrulanmadı; forumlarda bağımsız watchOS yükleme sorunları var. Cihazda test de zor. Gerçek maliyeti: B.
- **Öneri:** Önce 1 günlük CI "watch hedefi derleniyor mu" spike'ı; olmazsa vazgeç.

### G. Sağlık entegrasyonunu derinleştirme (K-O)
Günlük makroları (protein/karb/yağ) Apple Sağlık'a yaz (şu an yalnızca enerji ve su), vücut ölçülerini yaz, kuvvet antrenmanını kas grubuyla yaz; uyku/RHR'yi sadece yerelde okuyup antrenman günü notu olarak göster.
- **Verir:** Ekosistemdeki diğer uygulamalarla uyum, güven. "Hazırlık skoru" ayrı iş; Watch yoksa verisi zayıf, önermiyorum.
- **Risk:** Sağlık verisi sync etmez kuralı (5.1.3) bozulmamalı.

### H. Tutma ve alışkanlık katmanı (K-O)
Akıllı yerel hatırlatmalar ("akşam yemeğini girmedin", "bugün antrenman günü"), seri (streak) ama baskısız, haftalık ve yıllık özet ("Yıl sonu özeti": toplam hacim, PR'lar, kilo trendi) paylaşım görseli.
- **Verir:** Sosyal ağsız büyüme (görsel paylaşma) ve kullanım sürekliliği.
- **Risk:** Bildirim yorgunluğu; hepsi kapatılabilir olmalı.

### I. Geçiş ve taşınabilirlik (O)
Strong/Hevy CSV içe aktarma, rutin paylaşma (tek dosya, `ShareLink`), tam yedek (JSON). İlk dalgadaki CSV dışa aktarımın devamı.
- **Verir:** Geçmişi olan kullanıcının uygulamaya geçmesi; senin eski kayıtlarının taşınması.

### J. Zamanlı/kardiyo setleri ve takvim (O) — ikinci dalgadan
Plank, koşu bandı, mesafe/süre; antrenman geçmişi ay görünümü. Değerli ama "büyük" değil; A'nın altyapısına eklenir.

### K. App Store'a çıkış (O) — görünmeyen en büyük iş
Plan 15 hâlâ `[~]`: store metni, ekran görüntüleri, gizlilik cevapları, inceleme gönderimi. Yenilik yığmadan önce yayınlamak gerçek kullanıcı verisi getirir ve neyin gerçekten gerektiğini söyler. İngilizce yerelleştirme (String Catalog hazır) ayrı, istenirse.

## 3. Önerilen sıra

| Sıra | İş | Neden |
|---|---|---|
| 1 | **K: yayın hazırlığını bitir** + cihazda ilk dalgayı dene | Gerçek geri bildirim, yeni özelliklerin görsel doğrulaması hâlâ eksik |
| 2 | **C: App Intents paketi** | Düşük risk, hemen hissedilir, altyapı hazır |
| 3 | **A: ilerleme motoru → program üretici** | UnFat'ı "kayıt tutucu"dan "koç"a çevirir; ücretsiz oluşu avantaj |
| 4 | **B: antrenman–beslenme koordinasyonu** | A'dan sonra: kuvvet trendi hazır olur; rakiplerde yok |
| 5 | **D: etiket OCR** (onayınla) ve **E: tarif** | Türkiye'ye özgü veri boşluklarını kapatır |
| Spike | **F: Watch** | Yalnızca "CI'da derleniyor mu" sorusuna cevap; sonuca göre karar |

## 4. Önermediklerim
- Hazırlık/toparlanma skoru: Watch'a bağımlı, doğruluğu tartışmalı, alan kalabalık.
- Mikro besin: Türkiye'de ihtiyaç düşük, OFF verisi eksik; lif/şeker/sodyum dışında değer az.
- iPad/Mac, abonelik, sosyal akış: hedefle uyumsuz.

## Kaynaklar
- [MacroFactor Workouts (Ocak 2026 lansmanı)](https://macrofactor.com/mm-jan-2026/)
- [MacroFactor Workouts sayfası](https://macrofactor.com/workouts/)
- [MacroFactor Workouts incelemesi](https://dr-muscle.com/macrofactor-workouts/)
- [Hevy Trainer duyurusu](https://www.hevyapp.com/announcing-hevy-trainer/)
- [Hevy topluluk güncellemeleri (Temmuz 2026)](https://www.hevyapp.com/community-updates/july-26/)
- [Strava kuvvet antrenmanı desteği (9to5Mac)](https://9to5mac.com/2026/05/21/strava-adds-dedicated-strength-training-support-for-sets-reps-weight-and-muscle-groups/)
- [Apple: App Intents, widget ve kontroller](https://developer.apple.com/documentation/appintents/widgets-live-activities-and-controls.md)
- [WWDC25 oturum 322: HealthKit ile iOS'ta antrenman](https://developer.apple.com/videos/play/wwdc2025/322)
- [WWDC24 Vision: metin tanıma ile ürün tanıma](https://developer.apple.com/videos/play/wwdc2024/10163/?time=67)
- [Apple geliştirici forumu: bağımsız watchOS TestFlight sorunu](https://developer.apple.com/forums/thread/760388)
- [Jefit: 2026'da hacim/toparlanma uygulamaları](https://www.jefit.com/blog/best-fitness-apps-tracking-volume-sets-recovery-2026)
- [App Store: Athlytic](https://apps.apple.com/gb/app/id1543571755)
- [Yazio Türkiye mağaza sayfası](https://apps.apple.com/cy/app/yazio-ai-kalori-hesaplama/id946099227?l=tr)
