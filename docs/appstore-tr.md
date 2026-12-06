# App Store metadata draft (tr)

Turkey storefront only. Paste into App Store Connect; limits in brackets.

## App information
- **Name** [30]: UnFat
- **Subtitle** [30]: Kalori ve antrenman takibi
- **Primary category**: Health & Fitness · **Secondary**: Food & Drink
- **Age rating**: answer "None" to every question (4+). Re-check the Gemini terms when task 9 ships; switch to 18+ only if they require it.
- **Privacy policy URL**: https://yusufuzun03.github.io/unfat/privacy.html
- **Support URL**: https://github.com/YusufUzun03/unfat/issues
- **Price**: free, no in-app purchases

## Version
**Promotional text** [170]:
Ne yediğini saniyeler içinde kaydet, antrenmanını kilit ekranından yönet, haftalık eğilimini gör. Hesap yok, reklam yok.

**Description** [4000]:
UnFat, kalori ve antrenmanı tek yerde, sade biçimde takip etmen için yapıldı.

YEMEK
• 400'den fazla Türk yemeği ve temel gıda: kase, kepçe, dilim gibi alışık olduğun porsiyonlarla
• Barkod okut, ürün bilgisi Open Food Facts'ten gelsin
• Son yediklerin, favoriler, hızlı kalori ve dünü kopyala
• Günlük kalori halkası ve makro çubukları

ANTRENMAN
• Hazır programlar: Tüm vücut, Üst-Alt, İtme-Çekme-Bacak, ya da kendin oluştur
• Son seansından otomatik doldurulan setler
• Dinlenme sayacı kilit ekranında ve Dynamic Island'da
• Tahmini 1 tekrar maksimum ve kişisel rekorlar

İLERLEME
• Günlük tartı dalgalanmasını yumuşatan eğilim kilosu
• Haftalık alım ve hedef karşılaştırması
• Gerçek verine göre güncellenen harcama tahmini

SAĞLIK VE GİZLİLİK
• Sağlık uygulamasından adım, aktif enerji ve kilo okur; antrenmanlarını Sağlık'a yazar
• Hesap yok, reklam yok, izleme yok
• İstersen kendi iCloud hesabınla cihazların arasında eşitle

UnFat tıbbi tavsiye vermez. Hesaplamaların nasıl yapıldığı uygulamadaki "Yöntem ve uyarı" sayfasında yazar.

**Keywords** [100]:
kalori,diyet,makro,protein,kilo,antrenman,spor,fitness,beslenme,barkod,öğün,set,tekrar,egzersiz

**What's New**: İlk sürüm.

## App Privacy (nutrition label)
- Data collection: **Data Not Collected** (everything stays on device or in the user's private iCloud; barcode lookups send only the barcode number).
- Revisit with task 9: photos sent to Gemini make "Photos or Videos" / "Other User Content" collected, not linked to identity, not used for tracking.

## App Review notes
UnFat needs no account. HealthKit: reads body mass, steps and active energy to show daily totals and estimate energy expenditure; writes finished strength workouts. Health data is stored only in a local, non-synced store and never sent to iCloud or any server. iCloud sync (CloudKit private database) is opt-in from Settings. The methodology and disclaimer page is in Settings > Yöntem ve uyarı.

## Screenshots (6.9", from the CI screenshots job)
1. `today` — günlük halka ve öğünler
2. `add-search` — Türk yemeği arama
3. `session` — aktif antrenman
4. `gallery-live-activity` crop or a device capture of the Lock Screen rest timer
5. `progress` — eğilim ve haftalık alım
6. `settings` — gizlilik vurgusu (optional)
