# Rakip tarama ve geliştirme önerileri (2026-12-07)

Kaynaklar: web taraması (aşağıda) + mevcut UnFat kapsamı (`docs/SPEC.md`, `docs/PLAN.md`). Not: incelemelerin çoğu rakip uygulama sitelerinden, yani taraflı; Reddit/forum verisi doğrudan alınamadı. Sıralamalara değil, tekrar eden özelliklere ve şikayetlere baktım.

## Rakipler ne iyi yapıyor

| Uygulama | Güçlü yanı | UnFat'ta durumu |
|---|---|---|
| MacroFactor | Adaptif TDEE, haftalık check-in ("Strategy": harcama, kilo ve hedefe bakıp ertesi haftanın makrolarını verir), hızlı loglama, kısayol çubuğu, tarif yönetimi | Adaptif TDEE kartı var, öneriyi kabul ediyorsun. Haftalık check-in akışı, tarif ve kısayol çubuğu yok |
| Cronometer | 80+ mikro besin, doğrulanmış veri, ücretsiz barkod | Mikro besin non-goal. Barkod var (OFF) |
| MyFitnessPal / Lose It | Büyük veritabanı; barkod ve makro takibi ücretli duvarın arkasına taşındı (şikayet konusu) | Hepsi ücretsiz ve reklamsız, bu zaten avantaj |
| Yazio (TR'de yaygın) | Türkçe, AI log | Şikayetler: abonelik/iade sorunu, Türk yemekleri zayıf, aynı yemek için farklı kalorili çok kayıt. Seed Türk yemekleri + OFF Türkiye paketi bu boşluğu kapatıyor |
| Hevy | Ücretsiz katman cömert; set tipleri, süperset, RPE, plaka hesaplayıcı, rest timer, Apple Watch (ücretsiz), rutin paylaşma, sosyal akış, Pro: progresif yüklenme önerisi | Set tipleri, süperset, RPE, plaka, rest timer, Live Activity var. Watch ve sosyal yok (non-goal) |
| Strong | Minimal, hızlı log; bir süredir yeni özellik eklemiyor | Aynı çizgideyiz |
| Fitbod | Otomatik antrenman üretimi, toparlanma | Yok. Reddedilmedi ama AI değil kural tabanlı olabilir |
| Liftosaur | Script ile özel ilerleme kuralları | Çift ilerleme önerisi var, özel kural yok |

Şikayet kalıpları (tek tek yorumlardan, küçük örneklem): Hevy'de zamanlı egzersiz bitişinde ses uyarısı yok, rest bildirimi sesi aşırı yüksek, Watch senkron hataları, Shortcuts/API isteği. Kalori uygulamalarında: ücretli duvar, abonelik/iade sorunları, kullanıcı girişli veritabanında yanlış barkod kayıtları, AI foto tahmininin hatalı olması.

## UnFat'ın zaten önde olduğu yerler
Sıfır ücret ve reklam, Türk yemekleri + Türkiye ürünleri çevrimdışı, adaptif TDEE, Live Activity ile kilit ekranından set kontrolü, kas hacmi ve vücut haritası, plaka/ısınma/yüzde araçları, her şey tek uygulamada (kalori + antrenman).

## Öneriler (öncelik sırasıyla)

Etiket: **K** küçük (bir oturum), **O** orta, **B** büyük.

### A. Günlük kullanımı hızlandıran (en yüksek getiri)
1. **Öğün kopyala / kayıtlı öğün (K-O).** "Dünkü kahvaltıyı kopyala" var; tek öğünü ve sık yenen kombinasyonları (örn. "yulaf + süt + muz") tek dokunuşla ekleme. MacroFactor ve Lose It'in en çok kullanılan hızlandırıcısı.
2. **Hızlı ekle kısayolları (K).** Bugün'e "son yenenler" şeridi, Ekle'de aynı saatte dün yenen önerisi. Hedef: 10 saniyeden kısa log.
3. **Siri / Kısayollar (App Intents) (O).** "Su ekle", "kcal ekle", "antrenman başlat". Hevy kullanıcıları bunu istiyor; Live Activity için zaten App Intents altyapısı var.
4. **Rest timer sesi ve titreşim ayarı (K).** Rakiplerdeki şikayet: ses çok yüksek / yok. Ayarlarda ses seç/kapat, zamanlı egzersiz bitiş sesi.

### B. Antrenman derinliği
5. **Zamanlı ve kardiyo setleri (O).** Plank, koşu bandı gibi süre/mesafe girişi; şu an set = kg × tekrar. Hevy'de var, süre bitince uyarı.
6. **Antrenman geçmişi takvimi + not/tekrar (K-O).** Ay görünümü, bir geçmiş seansı "tekrar başlat".
7. **Rutin klasörleri ve paylaşma (O).** Program şablonunu bağlantı/dosya olarak paylaş (sosyal olmadan, tek dosya). Hevy'nin rutin paylaşımının hafif hali.
8. **Veri içe aktarma: Strong/Hevy CSV (O).** Geçmişi olan kullanıcı geçiş yapabilsin; senin için de eski kayıtları taşımak değerli.
9. **Otomatik ilerleme kuralı seçimi (O).** Çift ilerleme önerisi var; egzersiz başına "kural seç" (çift ilerleme, haftalık +2,5 kg, RPE'ye göre). Liftosaur'un hafif hali, script yok.

### C. Beslenme zekâsı
10. **Haftalık check-in ekranı (O).** Adaptif TDEE kartını her hafta bir kez açılan kısa akışa çevir: geçen hafta ortalama, kilo trendi, yeni hedef önerisi, "kabul et / aynı kal". MacroFactor'ün çekirdek deneyimi; veri altyapın hazır.
11. **Tarif oluşturucu (B).** SPEC'te non-goal. İstersen sadece "birkaç yiyeceği tek kayıt olarak kaydet" (madde 1) yeter; tam tarif ayrı iş.
12. **Mikro besin (B).** Non-goal; sadece lif var. Türkiye'de ihtiyaç düşük, atla.

### D. Dışa açılan
13. **Veri dışa aktarma CSV/JSON (K).** Güven ve geçiş için; App Store incelemesinde de olumlu.
14. **Antrenman özeti paylaşım görseli (K-O).** Bitirince tek görsel (süre, hacim, PR) → Mesajlar/Instagram. Sosyal ağ olmadan paylaşım.
15. **Apple Watch (B, Mac yok).** Hevy'nin en sevilen özelliği ama non-goal ve Mac'siz CI ile zor; şimdilik hayır, Live Activity yeterli.

### E. Kalite ve güven
16. **Barkod hatası bildirimi / düzeltme (K).** Yanlış OFF verisi sık şikayet; ürün kartında "yanlış mı?" → kendi düzeltmeni yerel kaydet.
17. **Boş durum ve ilk açılış (K).** İlk kullanıcı için örnek program, onboarding sonrası "ilk yiyecek / ilk antrenman" yönlendirmesi.
18. **Erişilebilirlik gözden geçirme (K).** Dynamic Type büyük, VoiceOver etiketleri, koyu mod ekran kontrolü (screenshot job şu an sadece açık mod).

## Önerim
İlk dalga: 1, 4, 10, 13 (hepsi K-O, rakiplerle farkı kapatır, yeni altyapı gerektirmez). İkinci dalga: 5, 6, 3. Gerisi cihazda kullandıktan sonra gerçek ihtiyaca göre.

Yapılmayacaklar (KARARLAR.md): AI/foto tanıma, Firebase. Non-goal kalanlar: Watch, sosyal, abonelik, mikro besin, tarif oluşturucu.

## Kaynaklar
- [Fortune: 7 Best Calorie Counter Apps (2026)](https://fortune.com/article/best-calorie-counter-apps/)
- [MacroFactor dashboard revamp](https://macrofactor.com/dashboard-revamp/)
- [MacroFactor vs Cronometer](https://macrofactor.com/macrofactor-vs-cronometer/)
- [MacroFactor Review 2026](https://calorie-trackers.com/reviews/macrofactor/)
- [Hevy features guide](https://help.hevyapp.com/hc/en-us/articles/33106320824727-Everything-You-Need-to-Know-About-the-Hevy-App-2025-Features-Guide)
- [Fitbod vs Strong vs Jefit vs Hevy](https://www.jefit.com/blog/fitbod-vs-strong-vs-jefit-vs-hevy)
- [Diet App Scorecard Oct 2026 (MyNetDiary, rakip kaynak)](https://www.mynetdiary.com/diet-app-scorecard-october-2026.html)
- [Nutrola: Reddit on calorie trackers](https://nutrola.app/en/blog/what-does-reddit-think-about-calorie-tracking-apps-2026)
- [Yazio şikayetleri (SikayetVar)](https://www.sikayetvar.com/yazio)
