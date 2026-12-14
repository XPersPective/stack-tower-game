# Current Architecture

Verified present reality only. Markers: VERIFIED | OBSERVED | INFERRED | STALE | UNKNOWN.

## Runtime
- Flutter (tek kod tabanı, Android+iOS); Flutter 3.47.2 stable / Dart 3.13.2, Windows host (VERIFIED)
- Paket kimliği (geliştirme): com.stacktower.stack_tower_game; uygulama adı "Stack Tower Game" (VERIFIED)
- Kaynak oyun: HTML/JS + Capacitor; `reference/www/` içinde donduruldu (VERIFIED)
- Premium katman: aurora canlı gökyüzü + cam panel + gradyan buton kütüphanesi `lib/ui/`; ortam animasyonları `AmbientMotion` kapısıyla testte kapalı (VERIFIED — PB-031 kapanışı)
- Doğrulama (kullanıcı yönü 2026-12-02 → C-025): ağır test/derleme/captcha yerel makinede çalıştırılmaz; `gates`/`test`/`android` işleri GitHub Actions'da koşar. `python tools/ci_verify.py` mevcut HEAD için CI sonucunu ve APK/AAB artifact'larını doğrular (VERIFIED — son yeşil run 49411875376, head eb75811: `gates`/`test`/`android` üçü yeşil; kapı ve denetim satırlarının okunması anthology bölümünde)
- Üretim teslimi (PB-046/PB-051): CI `apk-release` (3 ABI) + `appbundle` + `visual-identity-sheets` artifact'ları üretildi; release APK emülatörde kurulup açıldı (kanıt `.project-brain/evidence/PB-051/local_release_open.png`, commit 6c0b23a'da — 4ca1c40 boot GC ile çalışma kopyasından temizlendi; `git show 6c0b23a:.project-brain/evidence/PB-051/local_release_open.png`). Mağaza yükleme ve TD-001 paket kimliği kullanıcı kararına açık.

## Map
<!-- path — role. Orientation index: read this instead of exploring. <=40 lines. -->
- `docs/SPEC.md` — yetkili spec (devir brifingi, Stack Tower Game rebrand)
- `lib/game/levels.dart` — 10 tema + 150 bölüm + günlük/serbest (JS birebir; 150×12 alan snapshot paritesi)
- `lib/game/progress.dart` — ekonomi/kayıt (JS birebir; SaveState SPEC §5 şeması, LCG rakipler)
- `lib/game/drop_core.dart` — saf bırakma matematiği (game.js CORE birebir)
- `lib/game/twists.dart` — 7 twist türü + tur-farkında dağıtım yasası (yalnız stack bölümleri; ilk-5 şeması sabit)
- `lib/game/gameplay.dart` — motor durumu/tik/efekt havuzları (game.js birebir; ADR-002)
- `lib/game/scene_painter.dart` — tüm render katmanları (game.js render birebir; inceleme PASS)
- `lib/game/game_session.dart` — oturum/akış orkestrasyonu (ui.js onEngineEvent karşılığı)
- `lib/game/mini_game.dart` + `lib/game/kinds/*` — antoloji: MiniGame sözleşmesi + 25 mini-oyun (ilk 10: stack,catcher,ring,launch,merge,path,sort,balance,defend,rhythm; +15 tür PB-041..045; 4 kopya tür PB-048'de yenisiyle değişti: encircle, chain, rotFit, colorMix) + opsiyonel yetenek arayüzleri (HapticPatternHost, InputGate, HoldGame, DragGame)
- `lib/game/market.dart` — pazar yeri saf mantığı (gün tohumlu rotasyon, satın alma, sandık, kalıntı parçası)
- `lib/preview/preview_painter.dart` — önizleme sahnesi painter'ı (preview.js draw birebir; PB-009 kabul)
- `lib/game/audio.dart` — ses denetleyicisi (27 varlık; eksik varlık güvenli); +6 premium WAV (assets/sounds/)
- `lib/screens/*` — menu, map(3B takımada), preview, play+HUD, flow_overlays(kutu→tören→tahta→sonuç), market, shop+relics, missions, settings, router
- `lib/ui/{premium_kit,aurora_background,ambient}.dart` — premium ortak kit (cam panel, gradyan buton, giriş animasyonları, canlı gökyüzü, AmbientMotion kapısı)
- `lib/widgets/{gift_box,monument_ceremony}.dart` — hediye kutusu + dünya anıtı töreni (ışık köprüleri)
- `lib/ui/premium_kit.dart` — **ortak premium bileşenler** (PB-032): GlassPanel, GradientButton, PressableCard, PremiumHeader, ResourceChip, CountUpText, GradientTitle, FadeSlideIn, InfoChip, CoinGlyph, StarGlyph
- `lib/ui/aurora_background.dart` — **canlı arka plan** (PB-032): aurora şeritleri, paralaks yıldız, gezegen, vinyet
- `lib/ui/ambient.dart` — **ortam animasyonu kapısı** (PB-032): üretimde açık, testte kapalı
- `lib/widgets/gift_box.dart` — hediye kutusu açılış animasyonu (PB-032)
- `lib/widgets/construction_art.dart`, `lib/widgets/monument_ceremony.dart` — inşaat + dünya töreni görselleri + premium sayfa geçişleri
- `lib/services/storage.dart` — KeyValueStorage (SharedPreferences/Memory)
- `lib/services/leaderboard_service.dart` — kalıcı skor kuyruğu + toplu flush + fetchBoard (dart:io taşıyıcı, ek paket yok)
- `lib/services/session.dart` — oturum belirteci (SecureStore soyutlaması), AuthProvider arayüzü, hesap silme
- `test/` — 772 test öğesi + worker 12/12 (CI run 49411875376, 2026-12-14:
  analyze 0 konu, hepsi yeşil): parite snapshot, ekonomi, drop, motor, twist,
  juice, ekran akışları, antoloji mini-oyunları, mazar, pazar, dağıtım, duman +
  entegrasyon, skor istemcisi, premium anlık görüntü + ayarlar etkileşimi,
  **kalite kapıları (G1-G5)**, **negatif kapı kanıtı**, **kare bütçesi**, görsel
  kimlik denetimi
- `tools_js/gen_levels_snapshot.js` — JS parite fixture üreteci (node)
- `worker/` — Cloudflare Workers + D1 API (auth/me/leaderboard/score/account; jwt.ts + providers.ts + logic.ts; node:test 12 test, 2026-10-30 yeşil)
- `store/app-store.md`, `store/google-play.md` — mağaza metinleri (25 tür); `store/privacy-policy.html` — gizlilik politikası; `.github/workflows/build.yml` — CI (`test`: analyze + test + worker + ses varlıkları; `gates`: G1–G5 + negatif kanıt + kare bütçesi + görsel kimlik sayfaları; `android`: release APK + AAB)
- `android/app/**` + `ios/Runner/**` — platform kabukları (ikon/splash PB-014, native kimlik yapılandırması PB-031: Podfile, Info.plist yer tutucuları)
- `tools/gen_sounds.dart` — 27 ses varlığı üreteci; `test/tools/gen_icons_test.dart` — ikon seti üreteci (PB_ICONS=1)
- `README.md` — kurulum + test + Üretim adımları (OAuth id'leri, Apple yeteneği, worker deploy)

## Domains

### game-core
Status: VERIFIED (levels/progress/drop_core birebir port; JS snapshot + birim testler; bağımsız inceleme PASS; twist dağıtım yasası PB-015 DONE — review PASS)
Sources: `lib/game/{levels,progress,drop_core,twists}.dart`, `test/{levels,progress,drop_core,twists}_test.dart`
- Kayıt anahtarı stacktower_save_v2; 60 para başlangıç; şema SPEC §5 (ADR-001)
- twist yasası: yalnız stack bölümleri twist alır, 1. stack twistsiz, ilk-5 [null,altın,rüzgar,zıt,kritik], ardışık ≤2; mevcut 9 modifier aynen (çiftkule C-002 kapsam dışı)

### game-engine
Status: VERIFIED (gameplay+scene_painter JS birebir; 13 motor testi; inceleme PASS — MAJOR karanlık perde durakları düzeltildi; twist kancaları PB-015 DONE; juice paketi PB-016 DONE — ADR-010; **PB-033 sunum katmanı: repaint onarımı + alt-adım + imza/zoom/ateş/final — inceleme sürüyor**)
Sources: `lib/game/{gameplay,scene_painter,twists}.dart`, `lib/game/levels.dart`, `test/{gameplay,twists,levels}_test.dart`
- render sırası game.js render() ile aynı; dt clamp 0.05 play_screen'de
- twist kancaları (spawn yönü/açısı, daralan duvar + uçuş clamp'i, altın/kritik zarı, hayalet ikiz, hit-stop) `twist != null` koşullu — twistsiz bölümlerde referans pacing birebir; drop_core paritesine dokunmaz (C-002); KRİTİK ×5 + altın blok paraları onWin'de cüzdana ödenir
- juice (PB-016, ADR-010): hit-stop her mükemmelde 40ms+4ms×kombo (tavan 70ms, kritik dahil), squash&stretch 120ms ±%12, tam-ekran flaş (mükemmel α0.18 tema / kritik α0.35 beyaz, 90ms), haptic desenleri (`HapticPatternHost`, başlangıç anları), 12 konfeti + yıldız izi, `_fxRnd` sunum RNG'si; efektler `fxDt` saatiyle akar; hit-stop penceresinde dokunuş `InputGate` ile yok sayılır
- **PB-033 sunum katmanı (kayıma kök nedeni onarıldı):** play_screen `_MiniGamePainter` artık `repaint` listenable bağlı (`_SceneRepaint`, her tik notify) + `RepaintBoundary` — PB-022'de kopan kare-başı render döndü (kamera inişi/süzülen blok her karede); dt sabit alt-adım (≤1/60, tavan 3) host'ta; kamera zoom A4 (8+ blok 0.92, kazanınca fit, pivot alt-merkez); ateş modu A2 (combo≥3 kor izi `_fxRnd`'li); A1 parlak 2. halka; B1 final rotasyonu `finaleFor(i)` 4 stil (konfeti/meteor/kuş/aurora, ardışık çakışmasız); popup Picture önbelleği (LRU 240, alpha 12 adım); `levelSignature(i)` deterministik hue/skyPhase/silVariant — dünya içinde 15 bölüm farklı palet fazında (A3: 60sn ±4° hue döngüsü); C-002 korunur (drop_core diff boş); **oynanabilirlik onarımı: resize() taban bloğu (w-baseW)/2'ye sabitleyip kuleyi aynı deltayla taşır (initState w=0 dünyası + ilk-kare-sonrası resize akışı kuleyi sol kenarda yarı kesik doğuruyordu — kullanıcı raporu, birim testli)**
- `lib/game/levels.dart` son değişiklikleri antoloji kayıtlarıdır: `kKindSpecs`/`kKindMechanics` tür kayıtları ve ipuçları (en son ZAMAN KIRICI ipucu, cd9afc1); bölüm verisi paritesi CI'daki snapshot testiyle korunur

### screens
Status: OBSERVED (tüm ekranlar emülatörde çalışıyor: menü→harita→önizleme→oyun→sonuç→mağaza/görevler; ekran kanıtları .project-brain/evidence/PB-006/)
Sources: `lib/screens/**`, `lib/preview/**`, `lib/ui/**`, `test/{widget,play_screen,screens,preview,premium_snapshot}_test.dart`
- harita 3B takımada + inşaat önizlemesi; dünya panelinde "SIRADA: <yapı> · n/m" ipucu (metin + Semantics)
- önizleme sinematik ekranı preview.js/ui.js sadakatli (PB-009 DONE: review PASS — günlük slot sırası, saveLayer hale, introLock düzeltildi; görsel kanıt evidence/PB-030/kind_card.png + PB-031)
- twist duyuru toast'u play_screen'de (PB-015): Türkçe ad+hint, IgnorePointer, ToastHost yuva kuyruğu — eşzamanlı toast'lar üst üste binmez
- sosyal bildirim balonu (PB-039): statik magenta balon + `Semantics(label: 'Okunmamış mesaj: N')`; meydan okuma günlük bölümü `LevelDefKind.kind` gereği her zaman STACK → `dailyHistory[day]` blok birimiyle karşılaştırılabilir (regression testli)
- önizleme tür kartı (PB-030): "BU BÖLÜM: <tür>" + ipucu + "SIRADA: <sonraki tür>" — oyuncu bölüme girmeden oyunu bilir
- dağıtım (PB-030): 150 bölümde ardışık aynı tür yok, ilk-5 beş farklı tür, patron imza türleri 10/10 farklı; tür ödülü: stack 0 (twist parası ayrı), diğerleri 2/3 — rapor=cüzdan
- menü takımyıldızı (PB-033 tur 2): _SkyPainter bağlantı çizgisi PaintingStyle.stroke'suzdu — FILL dolgu dev gri açısal poligonlar çiziyordu (kullanıcı raporu); stroke + yakın-2-komşu takımyıldız ağı; aurora şeritleri yuvarlak join/cap + doygun-dar
- günlük takvim + streak (PB-034): save v3 (streakLastDay/streakDays/streakShield/calendarClaimDay/calendarIndex; anahtar `stacktower_save_v2` korunur — v2 üst-küme migrasyon); touchStreak/claimCalendar saf fonksiyonlar; GÖREVLER'de 7 slotlu takvim kartı (7. gün büyük ödül + telafi kalkanı); ÖDÜL ODASI defter: "N parça eksik" + SERİ rozetleri (3/7/14/30, yatay kaydırma); pazar "YARIN: 3 ürün" şeridi (tomorrowStock); harita paneli "SIRADA: ... · %N"; ceremony v2 (yıldız pop+haptic); flow_overlays popStep post-frame erteleme
- arka plan müziği (PB-033 tur 2): prosedürel dikişsiz döngü music_loop.wav (84 BPM, I–V–vi–IV pad+arp+bas, 8 bar ≈ 22.9 sn, 22050 Hz mono ~1 MB; gen_sounds musicLoop); AudioController.ensureMusic — mute'ta duraklar, açınca sürer; main'de başlatılır
- bölüm imzası (PB-033): `levelSignature(i)` önizleme paletine + oyun sahnesi temasına kayma uygular; önizleme parça sayıları değişmez (preview_test korunur)
- yenilgi ekranı (PB-033 C5): bölüm kaybında "NEREDEYSE!" + "Rekoruna N blok kaldı" amber satırı (endless/daily metni korunur)
- premium katman (PB-031): aurora zemin + cam kartlar + gradyan butonlar; menü nefes alan logo; ayarlar G/Ç + hesap silme (onaylı, hata yolunda oturum korunur); 390×844 + 360×640'da taşmasız (snapshot + widget test kanıtı)

### anthology
Status: VERIFIED (25/25 tür oynanabilir + kalite kapılı; PB-047 denetim → PB-048 yeniden yazım → PB-049 görsel kimlik → PB-050 kapılar KAPANDI → PB-052 ZAMAN KIRICI → PB-053 RENK KAPI)
Sources: `lib/game/mini_game.dart`, `lib/game/kinds/*.dart`, `lib/game/fx/scene_kit.dart`, `test/quality_gates_test.dart`, `test/render_budget_test.dart`, `test/support/skill_bots.dart`, `test/support/kind_kit.dart`, `test/color_gate_test.dart`, `test/time_freeze_test.dart`, `test/audit_visual_capture_test.dart`
- MiniGame sözleşmesi; antoloji host play_screen içinde
- **25 türün 25'i de kalite kapısında**: G1 dokunmadan kazanılmaz · G2 rastgele
  direnç (≤2/20) · G3 beceriyle kazanılır (≥16/20, gerçek girdi botuyla) ·
  G4 benzersizlik · G5 render sağlamlığı → `test/quality_gates_test.dart` (188
  test, negatif kapı kanıtıyla; tür başına gevşetilmiş eşik yok — `kGateLimits` boş)
- **Ölçüm günlüğü**: kapı sonucu CI `gates` işinde satır satır yazılır —
  `GATE|G<1-3>|GameKind.<tür>|<ilk|son>|won=n/20[|hedef=..|skorlar=..]`; kare
  bütçesi `budget|<tür>|min=..ms`; denetim modeli `test` işinde
  `AUDIT|FIRST|<tür>|passive=K/Y/S|..|randWin=n|..` (`test/audit_passive_test.dart`).
  Okuma: `gh api --allow-escape-sequences repos/<sahip>/<depo>/actions/jobs/<iş-id>/logs`
  (koşu sürerken `gh run view --log` çalışmaz).
- **Kapanış ölçümü (CI run 49411875376, head eb75811; tablo `research/AUDIT-anthology-2026-11.md` §7)**:
  G1 25/25 tür ilk ve son bölümde 0/20; G2 en yüksek 1/20 (NEON TEMİZLİK ilk+son,
  AYNA İKİZ ilk); G3 24 tür ilk ve son bölümde 20/20, NEON TEMİZLİK son bölüm
  19/20; kare bütçesi en yüksek 0,55 ms/kare (DÖNDÜR-GEÇ).
- **ZAMAN KIRICI (PB-052)**: nişanlı tek mermi yerine yana kayan tam genişlik
  kristal duvar + tek gedik (gedik asla gemide açılmaz); skor duvar başına;
  donmuş zamanda duvar saati ve kalkan dokunulmazlığı oyun zamanında akar.
  Bot 20/20, rastgele 0/20 (denetim modelinde önce ilk bölümde 5/20).
- **RENK KAPI (PB-053)**: top zeminde durur; ZAMANLAMA YASASI (pencere, kapı
  zıplama tepesinin %55'i yüksekliğine indiği anda topun sütununda); her kapıda
  topun rengindeki parlak pencerenin yanında koyu ALDATICI açıklık. Bot 20/20
  (önce 17/20 ilk, 18/20 son bölüm), rastgele 0/20; dokunmayan oyuncu ilk
  bölümde ~6 sn'de kaybediyor.
- **Girdi modelleri 7 çeşit**: tek düğme, seç-koy, hedefli dokunuş, sol-sağ,
  sürükle, bas-tut, yuvarlan (KATAMARI). `HoldGame.onHoldMove` ile basılı tut
  türleri YÖNLENİR (play_screen ham işaretçi dinleyicisi ile beslenir —
  hızlı sürüklemede `onTapDown` gelmediği için şarj/yön başlamıyordu).
- **Mini-game RNG'leri bölüme göre tohumlanır** (DENGE, ZAMAN KIRICI, KATAMARI,
  RENK KAPI): aynı bölüm aynı sonucu üretir → denge bir şans değil ölçülebilir
  kuvvet, kalite kapıları tekrarlanabilir.
- **Görsel kimlik (PB-049)**: her türün kendi imza katmanı
  (`SceneKit._signature`) + HUD'ta türün kimlik rengi → ekran görüntüsünden
  oyun tanınır. Kare bütçesi: en yüksek 0,55 ms/kare (run 49411875376; sınır 16,6).
- **Bilinen sınırlar**: NEON TEMİZLİK botu tohumsuz RNG'ye bağlı → son bölümde
  koşudan koşuya 19/20 ya da 20/20 (eşik ≥ 16); denetim modelinde tek tük rastgele
  1/20 (SIRALA ilk: 19 koşu süre doldu; AYNA İKİZ ilk); mini-oyun tuvalinde ekran
  okuyucu semantiği yok; PB-052/PB-053 sonrası cihaz/emülatör turu yapılmadı.

### construction-meta
Status: VERIFIED (PB-029 DONE: tamamlanan bölüm adada yapı parçası yükseltir; haritada 1.2s ease-out yükselme + parıltı, blueprint metin/Semantics ipucu; dünya anıtı töreni görseli + harita obeliski PB-031 premium kapanışında: `MonumentCeremony` (ışık köprüleri) + `_drawMonument`)
Sources: `lib/map/construction.dart`, `lib/map/map3d.dart`, `lib/screens/map_screen.dart`, `lib/screens/flow_overlays.dart`, `lib/widgets/monument_ceremony.dart`

### theme
Status: VERIFIED (kThemes 10/10 alan bağımsız karşılaştırmayla eşleşti; Inter variable woff2→ttf; premium token'ları + Cupertino sayfa geçişleri PB-031)

### services
Status: VERIFIED (storage + skor kuyruğu + oturum; PB-011 DONE; native kimlik PB-031)
- kuyruk: board+day başına en yüksek skor, tavan 50, kalıcı; flush tek eşzamanlı, hata → kuyruk korunur; fetchBoard hata → null (yerel tahtaya düşer)
- oturum: belirteç FlutterSecureStore'da (keychain/keystore; PrefsSecureStore yalnız testte); GoogleAuthProvider/AppleAuthProvider; Apple butonu yalnız iOS (C-011); e-posta yok; hesap silme YALNIZ sunucu onayından sonra yerel temizlik (hata → oturum korunur)
- tahta: `boardIsCloud` bayrağı — "Bulut tahtası" rozeti yalnız gerçek bulut görünümü uygulanınca görünür

### backend
Status: VERIFIED kod (worker/ DONE; deploy edilmedi — wrangler + D1 hesabı gerekir)
- uçlar: POST /auth/google|apple, GET /me, GET /leaderboard, POST /score, DELETE /account; HS256 oturum (30g), RS256+JWKS sağlayıcı doğrulama, UTC gün, tavanlar, hız sınırı
- testler: node --experimental-strip-types --test → 12/12 (D1 entegrasyonu miniflare gerektirir, koşulmadı)

### delivery
Status: OBSERVED (CI `gates` → `test` → `android` üçü yeşil: run 49411875376, head eb75811; release APK/AAB artifact'ları üretiliyor; mağaza metinleri hazır, yükleme bu repoda yapılmaz)
Sources: `.github/workflows/build.yml`, `store/app-store.md`, `store/google-play.md`, `store/privacy-policy.html`
- `gates`: kalite kapıları + negatif kapı kanıtı (188 test), kare bütçesi (25), görsel yakalama (25) + temas sayfaları artifact'ı `visual-identity-sheets`
- `test`: `flutter analyze` + `flutter test` (772) + worker (12) + ses varlıkları; `android`: release APK (3 ABI) + AAB
- aynı dalda eski koşu iptal edilir (`concurrency`, cancel-in-progress); Gradle bağımlılık önbelleği `gradle/actions/setup-gradle@v4` (e9957a9 — android işi Maven 429 ile bir kez düşmüştü; izleyen koşullar yeşil)
- `store/`: App Store + Google Play metinleri (25 tür) ve gizlilik politikası; paket kimliği TD-001 ve yükleme geliştirici kararı
### gameplay-variety
Status: VERIFIED (7 twist türü + tur-farkında dağıtım yasası PB-015 DONE — review PASS; juice paketi PB-016 DONE — ADR-010; ayrıntı game-engine bölümünde)
Sources: `lib/game/twists.dart`, `test/twists_test.dart`
- twist'ler yalnız stack bölümlerinde; ilk-5 şeması sabit; çekirdek JS paritesi korunur (C-002)

### economy-market
Status: OBSERVED (pazar yeri saf mantığı `lib/game/market.dart`: gün tohumlu rotasyon, satın alma, sandık, kalıntı parçası; `test/market_test.dart` saat enjeksiyonuyla deterministik — PB-032; mağaza ekranı emülatörde çalışıyor — screens)
Sources: `lib/game/market.dart`, `test/market_test.dart`, `lib/screens/market_screen.dart`

### audio
Status: VERIFIED (27 varlık + 6 premium WAV + dikişsiz arka plan döngüsü; eksik varlık güvenli; WebAudio parametre birebirliği PB-010 DONE)
Sources: `lib/game/audio.dart`, `tools/gen_sounds.dart`, `test/audio_test.dart`, `assets/sounds/`
- mute'ta müzik duraklar, açınca sürer (`AudioController.ensureMusic`, main'de başlatılır)

## Known Unknowns
- dünya anıtı töreni ÇÖZÜLDÜ: `MonumentCeremony` widget'ı (flow_overlays world adımı) + haritada tamamlanan dünyalarda `_drawMonument` (ışık köprüli obelisk) — construction-meta kapsamında PB-031 ile kapandı.
- native giriş SDK'ları BAĞLANDI (google_sign_in v7 / sign_in_with_apple / flutter_secure_storage) — PB-031 DONE. Gerçek OAuth istemci id'leri + Sign in with Apple yeteneği + worker deploy = geliştirici adımı (README "Üretim adımları"). Tanımsızsa çevrimdışı çalışır.
- TD-001 yayın paket kimliği açık; TD-002 tahtada ad (şu an otomatik takma ad)
- Ses varlık üretimi WebAudio parametre birebirliği (PB-010) — DONE (27 WAV, analyze/test yeşil)
- **PB-032 ÜRETIM DÜZELTMESİ:** release (APK/AAB) derlemesinde INTERNET izni YOKTU (yalnız debug/profile manifestlerinde vardı) → Google/Apple girişi ve bulut skor tahtası üretimde sessizce ölüydü. Ana manifest'e eklendi. Release imzası `key.properties` ile, R8 + shrink etkin, ProGuard kuralları eklendi, Android 12+ splash eklendi.
- **PB-032 TEST KIRILGANLIĞI DÜZELTİLDİ:** `test/market_test.dart` tarihe bağlıydı (prepareLevel → günün sürpriz döngüsü) → her 4 günde bir kendiliğinden kırılıyordu. Saat enjeksiyonu ile deterministik yapıldı.
- Eşzamanlı oturum riski: bu makinede başka bir ajan (zcode-glm53) Brain görevlerini araya girip sahipleniyor — atomik takeover+accept komutlarıyla yönetiliyor
- **Antoloji kapanışı ve son denetim (PB-047..053, 2026-12-15):** plan boş (35/35 DONE). Kalan
  sınırlar: anthology bölümü "Bilinen sınırlar" + `research/AUDIT-anthology-2026-11.md` §7.4.
  Başarı koşullarından "cihazda doğrulanır" için kayıt yalnız emülatör gözlemi (screens: OBSERVED);
  gerçek cihaz turu ve worker D1 entegrasyonu (miniflare) brain'de kanıtsız — açık.
