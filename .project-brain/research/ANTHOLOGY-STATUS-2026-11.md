# ANTLOLOJİ DURUM RAPORU — 2026-11 (PB-040)

> Not: bu rapor 2026-11-03/04 tarihli çalışmanın durum özetidir. 2026-11-28'de sayısal hataları ve yanıltıcı "kazanıldı" ifadeleri düzeltilmiştir. Benzersizlik, denge ve görsel kimlik ölçümleri için bkz. AUDIT-anthology-2026-11.md (PB-047).
>
> Not (2026-12-15): altındaki tablo **tasarım anını** yansıtır; dört tür PB-048'de (denetim bulgularıyla) kökten farklı mekanikle değiştirildi — 13 UZUN KARANLIK → **ÇEVRELE** (sürükle: çemberle kuşat), 14 HEXA NEON → **ZİNCİR** (tek dokunuş: zincirleme patlama), 20 KRİSTAL KESİK → **DÖNDÜR-GEÇ** (sol/sağ: şekli deliğe uydur), 18 YERÇEKİMİ KAPISI → **RENK LABI** (dokun: damlayla hedef rengi tuttur). 17 ZAMAN KIRICI PB-052'de nişanlı tek mermi yerine **kayan kristal duvar + tek gedik** mekanizmasına geçti; 11 RENK KAPI PB-053'te **duran top + zamanlama yasası + aldatıcı açıklık** ile rastgele direnç kazandı. Güncel kadro ve ipuçları: `lib/game/levels.dart` `kKindSpecs`; kapanış ölçümleri: AUDIT §7.
## 1. ANTLOLOJİ — 25 TÜR (10 → 25)
| # | Tür | Glif | DNA | Mekanik (tek dokunuş C-022) | Görev |
|---|-----|------|-----|------------------------------|-------|
| 1 | KULE | kutup | Stack | süzülen bloğu bırak | çekirdek (kimlik, 3 slot) |
| 2 | YILDIZ AVCISI | yildiz | Catch | yön değiştir, topla | PB-030 |
| 3 | HALKA | halka | Ring | tam isabet | PB-030 |
| 4 | FIRLAT | firlat | Launch | bas-tut şarj (HoldGame) | PB-030 |
| 5 | BİRLEŞTİR | birlestir | 2048 | aynı parçayı katla | PB-030 |
| 6 | TEK ÇİZGİ | cizgi | One-line | düğüm gez | PB-030 |
| 7 | SIRALA | sirala | Sort | renk taşı | PB-030 |
| 8 | DENGE | denge | Balance | denge koru | PB-030 |
| 9 | SAVUN | savun | Defend | dalga blokla | PB-030 |
| 10 | RİTİM | ritim | Rhythm | vuruşta dokun | PB-030 |
| 11 | RENK KAPI | kapi | Color Switch | pencere rengiyle zıpla, perde rengini değiştir | PB-041 |
| 12 | NEON TEMİZLİK | temizlik | Block Blast | satır+SÜTUN temizle | PB-041 |
| 13 | UZUN KARANLIK | karanlik | Hole.io | delik yönlendir, renk eşleyerek yut | PB-041 |
| 14 | HEXA NEON | hexa | 2048-drop | sütuna düşür, katla | PB-042 |
| 15 | PİN SIRRI | pin | Pull the Pin | pim çek, kavşakla yönlendir | PB-042 |
| 16 | NEON AKIŞ | akis | Flow Free | uçları seç-uzat-bağla | PB-042 |
| 17 | ZAMAN KIRICI | zaman | SUPERHOT | basılı tut = zaman donar (HoldGame) | PB-043 |
| 18 | YERÇEKİMİ KAPISI | gravite | Gravity Guy | dokun = yerçekimi ters | PB-043 |
| 19 | KATAMARİ ROLL | katamari | Katamari | yuvarlan-yut-büyü | PB-043 |
| 20 | KRİSTAL KESİK | kristal | Fruit Ninja | tarama kesik, tam merkez MÜKEMMEL | PB-044 |
| 21 | YIKIM EKİBİ | yikim | Angry Birds | dönme nişan, zincir takla fiziği | PB-044 |
| 22 | DÜĞÜM ÇÖZ | dugum | Planarity | düğüm taşı, kesişim 0 | PB-045 |
| 23 | YANKI | yanki | Simon/Echo | diziyi dinle-yankıla | PB-045 |
| 24 | IŞIK HUZMESİ | isik | Monument Valley | aynaları çevir, ışığı kristale götür | PB-045 |
| 25 | AYNA İKİZ | ikiz | Mirror | ikizler ayna adımı, BFS-çözülebilir | PB-045 |

(15 yeni tür PB-041..045 dalgalarında; toplam 25 oynanabilir tür.)

## 2. DAĞITIM YASASI (C-020 güncel)
- kindFor(i): i<5 → ilk-5 kanca (aynı); aksi 27 slotlu döngü
  (STACK 3 slot — kimlik oyunu seyrelmesin); patron (idx 14) dünya imza türü.
- Patron-sınır çakışma koruması: idx 13 bölümü patron türüyle aynı olamaz.
- test/distribution_test.dart: tüm türler 150 bölümde oynanır,
  ardışık tekrar ≤1 — yeşil.

## 3. TASARIM YASALARI (RESEARCH-organic → uygulamada)
- L1 3-sn anlaşılırlik: her türün KindSpec.hint tek cümle + glif;
  sahnede durum tek bakışta (kesişen kablolar kırmızı, hedef dilim nabızlı,
  çözüm yolu hayalet, donma buz faseti).
- L2 kayıpta-comeback: hedef barı + X8 comeback (PB-037) tüm türlerde.
- L3 juice: her etkileşimde ses+haptic+parçacık; perfect anlarında
  slow-mo (KRİSTAL KESİK) / flash (NEON TEMİZLİK) / shake (YIKIM).
- L4 cliff-hanger: GÖZLEM KULESİ koleksiyonu (1/4 parça) + günlük
  tahta + YANKI "bir tur daha" dizileri.
- L5 beceri tavanı: seed'li üretim + zorluk eğrisi (def.speed) her türde.
- L6 tek dokunuş: HoldGame yalnız LAUNCH ve ZAMAN KIRICI'da (fikir aynı: bas-tut).

> Düzeltme (2026-11-28): Aşağıdaki iki "kazanıldı" ekranı, oyuncu neredeyse hiç dokunmadan oyun 3–4 saniyede **kendiliğinden biterken** alındı. Bu bir denge kusurudur, başarı kanıtı değildir; PB-047'de ölçülür ve PB-048'de düzeltilir.

## 4. CİHAZ DOĞRULAMASI (emülatör, Medium_Phone_API_36.0, 3.5GB RAM)
- YERÇEKİMİ KAPISI: harita → önizleme → BAŞLA → oynandı → 12/12 KAZANILDI
  (konfeti, +30 para, 1 yıldız) → GÖZLEM KULESİ töreni (FENER 1/4 parça).
- UZUN KARANLIK: 11/11 KAZANILDI (x3 kombo, +42 para, 2 yıldız).
- PB-039: günlük bot selamı ilk mesaj olarak geldi (bildirim balonu "1"),
  hazırcümle + bot yanıtı, MEYDAN OKUMA perdesi (bot 16 — aynı tohum teklifi).
- Kanıtlar: .project-brain/evidence/PB-041..045/*.png, PB-039/*.png.
- Tam süit: 481 test yeşil; flutter analyze 0 konu.

## 5. BİLİNEN NOTLAR (bloklayıcı değil)
- Debug build CPU menüde yüksek (~%120): AOT olmayan JIT + ambient gökyüzü
  animasyonu + zayıf emülatör. Release/profil derlemesinde ölçülmeli.
- flow_overlays "mükemmel bırakış" metni stack dışı türlerde de öyle —
  tür-farklı metin (ör. "5 mükemmel kesim") küçük cila; yapılacaklar.
- Emülatör ilk-açılış ANR'ı (shader derlemesi) zayıf ortamda görüldü;
  ikinci açılış sıcak. Gerçek cihazda beklenmeyen durum değil.

## 6. SONRAKİLER (kullanıcı kararıyla)
- Release/profil derleme ölçümü + gerçek cihaz turu.
- Mağaza: yeni türlerin skin temaları (tür başına 2 alternatif görünüm —
  tur 11 isteği) — ayrı görev önerisi: PB-046.
- Firebase/worker deploy kararı (PB-038 F0) — kullanıcı hesabı bekler.
