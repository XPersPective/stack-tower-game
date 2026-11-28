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
