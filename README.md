# Viorca iOS (iPad & iPhone)

Android projesinden (`C:\AI KARISIK\Keman\apk`) tamamen ayrı, **SwiftUI + AVFoundation** tabanlı tam özellikli **Viorca iOS** projesi (`iOS 16.0+`, `iPhone` & `iPad`).

## Özellikler
- **Ana Ekran:** `bg_home` & `viorca_emblem` görselleri, `BUGÜN · SERİ · TOPLAM · USTALIK · FAVORİ` istatistikleri, hızlı erişim düğmeleri.
- **Eserler (`131` içerik):** Gruplanmış liste, arama, favori filtresi, `48×48` kalp düğmesi, ustalık rozetleri ve en iyi başarı yüzdesi.
- **5 Nota Görünümü (`SheetPracticeView`):** `Orijinal`, `Ham Nota`, `Nota+İsim`, `Nota+Prm`, `Parmak` — tüm modlarda tempoya göre kesintisiz akan imleç, yay işaretleri (`Π/V`), ölçü çizgileri, çift bitiş çizgisi, `Sol3` alt çizgi–söz ayrımı ve vuruş (`vr`) bilgisi.
- **Ses & Çalışma Araçları:**
  - `ViolinSamplerEngine`: `30` CC0 `VSCO-2-CE` gerçek akustik keman notası (`ph_55–ph_84.pcm`) ile doğrudan nota çalma.
  - `MicrophoneEngine`: RAM-only YIN canlı akort & nota doğruluk ölçümü (`%` başarı + `ProgressStore` kaydı).
  - `MetronomeEngine`: Vurgu/alt vuruş destekli metronom.
  - `ReferenceToneEngine`: `SOL / RE / LA / Mİ` referans ve sürekli dem sesi.
  - `SelfRecorderEngine`: `60` saniyelik geçici RAM-only kendini kaydet & dinle.
- **Rehber (`4` sekme):** Duruş & Tutuş (3D görseller + bakım kontrol listesi), Yay & Temas (3D görseller), Çalışma Planı (doğrudan derse gider), **Nota Okuma** (etkileşimli 16 notalı dizek + gerçek keman sesi + mini test).
- **Akort (`TunerView`):** Canlı frekans/sent göstergesi + `SOL/RE/LA/Mİ` dem sesi.
- **İkon & Varlıklar:** `1024×1024` `AppIcon.png` (`Assets.xcassets`), `guide_*.jpg`, `bg_home.jpg`, `viorca_emblem.png`, `eserler.json`, `30` CC0 `.pcm` ve `CREDITS.txt`.

## Nasıl Derlenir (Windows'ta Mac olmadan)
1. Bu `ios/` klasörünü ayrı bir GitHub reposunun **kök dizini** olarak push edin.
2. GitHub'da **Actions → Build iOS (Viorca) → Run workflow** çalıştırın.
3. Çıkan `Viorca-iOS-unsigned-ipa` paketini indirip **Sideloadly / AltStore** ile iPad'e kurabilir veya ücretli **Apple Developer (\$99/yıl)** ile **TestFlight / App Store** imzalamasına geçebilirsiniz.
4. İsterseniz WSL2 üzerinde `xtool` (`xtool-org/xtool`) ile USB üzerinden doğrudan iPad'e de derleyebilirsiniz.

## Teknik Notlar
- iOS `AVAudioPlayer` **Ogg Vorbis (`.ogg`)** dosyalarını doğrudan oynatmadığı için Android'deki `.ogg` eşlikleri buraya kopyalanmadı; bunun yerine **30 CC0 akustik keman örneği** üzerinden yerel sentezleme eklendi. İleride stüdyo eşlikleri istenirse `.ogg` → `.m4a` (AAC) dönüşümü yapılıp eklenebilir.
- Windows üzerinde Swift/Xcode derleyicisi olmadığından **ilk gerçek derleme ve runtime testi macOS CI / Xcode** üzerinde yapılmalıdır.
