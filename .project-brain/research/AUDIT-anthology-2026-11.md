# ANTLOLOJİ DENETİMİ — benzersizlik, denge, görsel kimlik (PB-047, 2026-11-28)

> Kullanıcı: "Oyunlar gerçekten benzersiz olmalı, birbirinin benzeri oyunlar olmamalı.
> Görseller mükemmel olmalı... Sektör standardının üzerinde olmalı."
> Bu belge iddia değil, **ölçüm** içerir. Her sayı `flutter test` içinde üretildi.

## 1. Yöntem (tekrarlanabilir)

| Ölçüm | Komut | Ne yapıyor |
|---|---|---|
| Denge | `flutter test test/audit_passive_test.dart` | Her türün ilk ve son bölümü: 20 koşu **dokunmadan** 60 sn (kazandı/kaybetti/süre doldu), 20 koşu **rastgele dokunuşla** (her 20 karede bir rastgele nokta), hedefli botlar (beceri tavanı), kapsamlı atış taraması |
| Görsel | `flutter test test/audit_visual_capture_test.dart` → `flutter test test/audit_contact_sheet_test.dart` | Her tür için 2 gerçek render karesi (açılış + oynanış, 784×1688) ve 4 temas sayfası (`.project-brain/evidence/audit-visual/sheets/`) |

Rastgele kazanım oranı yüksekse oyun kendini oynuyor demektir; pasif kazanım varsa oyun
oyuncusuz bitiyor demektir. İkisi de "beceri oyunu" iddiasını çürütür.

## 2. Denge — ilk bölümde 20 koşu (K=kazandı / Y=kaybetti / S=süre doldu)

| Tür | Dokunmadan K/Y/S | Rastgele K/Y/S | Hüküm |
|---|---|---|---|
| KULE | 0/0/20 | 0/0/20 | sağlam |
| YILDIZ AVCISI | **16/4/0** (22 sn) | **17/3/0** | DÜZELT: sepet dururken yıldızlar sepete düşüyor |
| HALKA | 0/0/20 | 0/20/0 | sağlam (bot 8/8 kazanıyor) |
| FIRLAT | 0/0/20 | 0/20/0 | sağlam |
| BİRLEŞTİR | 0/20/0 | 0/20/0 | sağlam (bot 8/8) |
| TEK ÇİZGİ | 0/0/20 | 0/20/0 | sağlam |
| SIRALA | 0/0/20 | 0/0/20 | sağlam |
| DENGE | **2/18/0** | 0/20/0 | DÜZELT (küçük): başlangıç eğimi |
| SAVUN | 0/20/0 (2,8 sn) | 0/20/0 | sağlam (bot 7/7) |
| RİTİM | 0/20/0 (7,3 sn) | 0/20/0 | sağlam (bot 5/5) |
| RENK KAPI | 0/0/20 | 0/20/0 (5 sn) | mantık sağlam |
| NEON TEMİZLİK | 0/0/20 | 1/0/19 | sağlam |
| UZUN KARANLIK | **5/0/15** (56 sn) | **15/0/5** | DEĞİŞTİR: kendini oynuyor |
| HEXA NEON | **20/0/0 (4,5 sn)** | **20/0/0** | DEĞİŞTİR: tamamen kendiliğinden |
| PİN SIRRI | 0/0/20 | 0/9/11 | sağlam |
| NEON AKIŞ | 0/0/20 | 0/0/20 | sağlam |
| ZAMAN KIRICI | **20/0/0 (3,7 sn)** | **20/0/0** | DÜZELT: skor mesafe tabanlı |
| YERÇEKİMİ KAPISI | **20/0/0 (3,4 sn)** | **20/0/0** | DEĞİŞTİR: skor mesafe tabanlı; kalkan çarpışmada sayılmıyor |
| KATAMARİ ROLL | 0/0/20 | 0/17/3 | sağlam |
| KRİSTAL KESİK | 0/0/20 | 0/20/0 (0,9 sn) | mantık sağlam ama HALKA'nın kopyası |
| YIKIM EKİBİ | 0/0/20 | 0/20/0 (1,6 sn) | **KAZANILAMAZ** (aşağıda) |
| DÜĞÜM ÇÖZ | 0/0/20 | 0/0/20 | sağlam |
| YANKI | 0/0/20 | 0/20/0 (4,5 sn) | sağlam |
| IŞIK HUZMESİ | 0/0/20 | **18/0/2** | DÜZELT: bulmaca çözülmüş doğuyor |
| AYNA İKİZ | 0/0/20 | 1/19/0 | sağlam |

Ek ölçümler:
- **YIKIM EKİBİ kazanılamaz**: 5 bölümde tüm atış açısı kombinasyonları (3645 koşu/bölüm) tarandı.
  3 gülleyle en fazla 9–11 blok devriliyor; hedef 12–29. Kule `hedef+3` bloktan kuruluyor,
  gülle sayısı sabit 3.
- **IŞIK HUZMESİ** sahnesi çözülmüş durumda üretiliyor: her sahne "born solved", 2 dokunuşla bitiyor.
- **YERÇEKİMİ KAPISI** kalkanı işlevsiz: kalkan tükendikten 2 kare sonra ölüm (dokunulmazlık
  süresi çarpışma kontrolünde yok).
- Beceri tavanı (hedefli bot, ilk → son bölüm arası örnekler): HALKA 8/8, BİRLEŞTİR 8/8, SAVUN 7/7,
  RİTİM 5/5, KRİSTAL KESİK 5/5, HEXA 5/5, YILDIZ AVCISI 10/13 kazanıyor.

## 3. Benzersizlik — (çekirdek fiil, girdi modeli, zafer koşulu)

Tam kopya (üç alan da aynı): **HALKA ↔ KRİSTAL KESİK**, **FIRLAT ↔ YIKIM EKİBİ**.
Aynı fiil: **BİRLEŞTİR ↔ HEXA NEON** (eşitleri katla), **UZUN KARANLIK ↔ KATAMARİ ROLL ↔ YILDIZ AVCISI**
(topla-kaç; UZUN KARANLIK ve KATAMARİ ikisi de "iyiyi ye büyü / kötüyü ye küçül").

Yapısal sorun: 25 türün **13'ü "tek düğme + hedef sayı"**. Bunların 9'u aynı zihinsel iş
(**"doğru anda dokun"**: KULE, HALKA, FIRLAT, SAVUN, RİTİM, RENK KAPI, YERÇEKİMİ, KRİSTAL KESİK, YIKIM EKİBİ).
Oyuncu için bu, arka arkaya aynı oyunun başka kostümü demektir.

## 4. Görsel kimlik (temas sayfalarında gözlendi)

- Yalnızca **KULE** katmanlı bir sahneye sahip (şehir silüeti, aurora, ay, 3B bloklar, inşaat).
- Diğer 24 tür koyu degrade fon üzerinde küçük, düz geometrik şekiller; ekranın büyük kısmı boş.
  Silüet, paralaks, hava efekti, ışık yok — dünya teması yalnızca fon rengi olarak yansıyor.
- RENK KAPI ve YERÇEKİMİ KAPISI oynanış karesinde neredeyse boş; IŞIK HUZMESI ve AYNA İKİZ
  öğeleri ekranın küçük bir köşesine sıkışmış; YIKIM EKİBİ blokları çok küçük.
- Düz düzende ayırt edilebilenler: YANKI (6 büyük hücre), SIRALA (tüpler), NEON TEMİZLİK (ızgara).
- Sonuç: "ekran görüntüsünden hangi oyun olduğu anlaşılır mı?" sorusu 24 tür için hayır.

## 5. Karar

**Kalır (16):** KULE, HALKA, FIRLAT, BİRLEŞTİR, TEK ÇİZGİ, SIRALA, SAVUN, RİTİM, RENK KAPI,
NEON TEMİZLİK, PİN SIRRI, NEON AKIŞ, KATAMARİ ROLL, DÜĞÜM ÇÖZ, YANKI, AYNA İKİZ.

**Düzeltilir (4):** YILDIZ AVCISI (yıldızlar sepetin üstüne doğmasın), DENGE (başlangıç eğimi),
ZAMAN KIRICI (skor = atlatılan mermi; mermiler gemiye nişanlı), IŞIK HUZMESİ (sahne çözülmemiş doğsun).

**Yeni mekanikle değiştirilir (4)** — her biri antolojide olmayan bir zihinsel iş ve girdi modeli getirir:

| Giden | Gelen | Girdi | Zihinsel iş |
|---|---|---|---|
| UZUN KARANLIK | **ÇEVRELE** — aynı renk noktaları çizilen çemberle yakala | sürükle (kapalı çizim) | uzamsal kuşatma |
| HEXA NEON | **ZİNCİR** — tek dokunuşla kıvılcımı yerleştir, zincirleme patlama | hedefli dokunuş | zamanlama + konum |
| KRİSTAL KESİK | **DÖNDÜR-GEÇ** — düşen şekli duvar deliğine uyacak biçimde döndür | sol/sağ = yönünde döndür | zihinsel rotasyon |
| YERÇEKİMİ KAPISI | **RENK LABI** — kaynaklara dokunarak damla ekle, hedef rengi tuttur | hedefli dokunuş | nicel tahmin |

**Yeniden yazılır (1):** YIKIM EKİBİ → sürükle-nişan (yay) fiziği; FIRLAT'tan (bas-tut şarj) ayrışır;
kazanma eşiği kule boyutuna göre yeniden kurulur.

Sonuçta girdi modelleri: tek düğme 6, seç-koy 5, hedefli dokunuş 5, sol-sağ 4, sürükle 2, bas-tut 1, döndür 1.

## 6. Kalite kapıları (PB-050 — CI'da zorunlu olacak)

- G1 Pasif kazanılmazlık: hiçbir tür 60 sn dokunmadan kazanmıyor (0/20).
- G2 Rastgele direnç: rastgele dokunuşla kazanım ≤ 2/20.
- G3 Kazanılabilirlik: her tür için hedefli bot ilk ve son bölümde hedefe ulaşıyor.
- G4 Kopya yok: iki tür aynı (fiil, girdi) çiftini paylaşmıyor (bildirilen meta veri tablosu testi).
- G5 Render sağlamlığı: NaN yok, save/restore dengeli, tüm türler 60 kare çiziliyor.
- G6 Görsel kimlik: temas sayfaları insan/ajan incelemesine sunulur (kanıt şart).

## 7. Kapanış ölçümleri (PB-048 → PB-053)

Ölçüm: CI run 49411875376, head eb75811 (2026-12-14), `gates` işi `GATE|` satırları ve `test`
işi `AUDIT|` satırları. Biçim: **G1 pasif · G2 rastgele · G3 gerçek girdi botu**, ilk bölüm /
son bölüm, 20 koşu. Eşikler tür ayrımı olmadan: G1 = 0, G2 ≤ 2, G3 ≥ 16.

### 7.1 Bulgu alan türler — önce / sonra

| Tür | 2026-11-28 bulgusu (§2) | Müdahale | Kapanış (ilk / son) |
|---|---|---|---|
| YILDIZ AVCISI | dokunmadan **16/20**, rastgele **17/20** | PB-048: yıldız sepete düşmez | 0 · 0 · 20 / 0 · 0 · 20 |
| DENGE | dokunmadan **2/20** | PB-048 başlangıç eğimi, PB-049 tohum | 0 · 0 · 20 / 0 · 0 · 20 |
| RENK KAPI | §2 "mantık sağlam"; PB-053 öncesi bot **17/20** (ilk) ve **18/20** (son), eşikleri gevşek (≤3 / ≤4 / ≥8), denetimde rastgele 1/20 | PB-053: duran top + zamanlama yasası + aldatıcı açıklık | 0 · 0 · 20 / 0 · 0 · 20 (skor 10 / 28 = hedef) |
| UZUN KARANLIK → ÇEVRELE | dokunmadan **5/20**, rastgele **15/20** | PB-048: çemberle kuşat (sürükle) | 0 · 0 · 20 / 0 · 0 · 20 |
| HEXA NEON → ZİNCİR | dokunmadan **20/20** (4,5 sn) | PB-048: kıvılcım + zincirleme patlama | 0 · 0 · 20 / 0 · 0 · 20 |
| ZAMAN KIRICI | dokunmadan **20/20** (3,7 sn); denetimde rastgele **5/20** (run 47028519458) | PB-048 skor = atlatma; PB-052 kayan kristal duvar + tek gedik | 0 · 0 · 20 / 0 · 0 · 20 |
| YERÇEKİMİ KAPISI → RENK LABI | dokunmadan **20/20** (3,4 sn) | PB-048: damlayla hedef rengi tuttur | 0 · 0 · 20 / 0 · 0 · 20 |
| KRİSTAL KESİK → DÖNDÜR-GEÇ | HALKA'nın kopyası | PB-048: şekli deliğe uydur (sol/sağ) | 0 · 0 · 20 / 0 · 0 · 20 |
| YIKIM EKİBİ | **KAZANILAMAZ** | PB-048: sürükle-nişan (yay) fiziği | 0 · 0 · 20 / 0 · 0 · 20 |
| IŞIK HUZMESİ | rastgele **18/20** (çözülmüş doğuyor) | PB-048: sahne çözülmemiş doğar | 0 · 0 · 20 / 0 · 0 · 20 |

### 7.2 Tüm Kadro (25 tür, 150 kapı satırı)

- **G1** 25/25 tür, ilk ve son bölümde **0/20**.
- **G2** en yüksek **1/20**: NEON TEMİZLİK (ilk ve son), AYNA İKİZ (ilk). Diğer 22 tür 0/20.
- **G3** 24 tür ilk ve son bölümde **20/20**; NEON TEMİZLİK son bölüm **19/20**
  (botun RNG'si tohumsuz — bir önceki koşuda 20/20; eşik ≥ 16).
- **Kare bütçesi** (PictureRecorder, 40 kare ortalaması, 5 koşunun en iyisi): en yüksek
  **0,548 ms** (DÖNDÜR-GEÇ); RENK KAPI 0,221 ms; ZAMAN KIRICI 0,282 ms. Sınır 16,6 ms.
- **Denetim modeli** (`AUDIT|` satırları, `test` işi): RENK KAPI pasif 0/20/0 (ilk ~6,4 sn,
  son ~9,3 sn), rastgele 0/20; ZAMAN KIRICI pasif 0/20/0 (~3,7–3,8 sn), rastgele 0/20.
  Rastgele 1/20 kalanlar: SIRALA ilk (19 koşu süre doldu), AYNA İKİZ ilk.
- **Süit**: 772 test yeşil + worker 12/12, `flutter analyze` 0 konu; `gates` işi 188 + 25 + 25 + 1.

### 7.3 Görsel kimlik

PB-049'dan beri her türün imza katmanı var; temas sayfaları (4 adet) CI artifact'ı
`visual-identity-sheets` ve `.project-brain/evidence/audit-visual/sheets/` içinde
(run 49411875376 sürümü). PB-052 ve PB-053 ile ZAMAN KIRICI (dolu kristal duvar + gedik)
ve RENK KAPI (parlak pencere + koyu aldatıcı + zeminde duran top) kareleri yenilendi.

### 7.4 Açık sınırlar (dürüst liste)

- NEON TEMİZLİK botu tohumsuz: son bölüm sonucu koşudan koşuya 19/20 ya da 20/20.
- SIRALA ve AYNA İKİZ'de denetim modelinde tek tük rastgele kazanım (1/20); kalite
  kapısında 0/20.
- Mini-oyun tuvalinde ekran okuyucu semantiği yok (25 türün ortak sınırı); renk körü
  ve TalkBack turu cihazda yapılmadı.
- PB-052/PB-053 sonrası cihaz ya da emülatör turu yapılmadı; doğrulama CI ölçümleriyle.
