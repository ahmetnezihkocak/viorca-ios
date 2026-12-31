import SwiftUI
import UIKit

enum BundleAssets {
    static func image(_ name: String, ext: String = "jpg") -> UIImage? {
        let candidates: [URL?] = [
            Bundle.main.url(forResource: name, withExtension: ext, subdirectory: "Images"),
            Bundle.main.url(forResource: name, withExtension: ext, subdirectory: "Resources/Images"),
            Bundle.main.url(forResource: name, withExtension: ext)
        ]
        for case let url? in candidates {
            if let img = UIImage(contentsOfFile: url.path) { return img }
        }
        return nil
    }
}

/// Complete 1:1 SwiftUI port of Android `GuideView.java`:
/// 4 equal-width luthier tabs (`Duruş & El · Yay & Ses · Plan · Nota Okuma`),
/// persistent care checklist & timer presets, 6 structured weekly curriculum cards,
/// and all 6 `Nota Okuma` interactive cards (with vector rests — zero `[?]`!).
struct GuideView: View {
    let songs: [ScoreItem]
    let onBack: () -> Void
    var onOpenTuner: (() -> Void)? = nil
    let onSelectSong: (ScoreItem) -> Void

    @EnvironmentObject private var violin: ViolinSamplerEngine
    @EnvironmentObject private var progress: ProgressStore
    @EnvironmentObject private var metronome: MetronomeEngine

    @AppStorage("viorca_guide_tab") private var selectedTab = 0
    @AppStorage("viorca_plan_preset") private var planPreset = 1
    @AppStorage("viorca_care_mask") private var careMask = 0
    @AppStorage("viorca_done_blocks_mask") private var doneBlocksMask = 0
    @AppStorage("viorca_done_weeks_mask") private var doneWeeksMask = 0

    @State private var timerBlockIdx = 0
    @State private var timerRemainingSec = 300
    @State private var timerRunning = false
    @State private var timerSessionSec = 0
    private let stageNames = ["Akort & Boş Tel", "Teknik & Parmak", "Gam & Makam", "Eser & Eşlik"]
    private let timerTick = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    private let careItems = [
        "Çalmadan önce reçineyi yaya 2–3 kez sür.",
        "Yay kıllarını çalarken gergin, işin bitince gevşek bırak.",
        "Çalışma sonrası gövde ve telleri kuru mikrofiber bezle sil.",
        "Kemanı kalorifer ve doğrudan güneş ışığından uzak kutusunda sakla.",
        "Çalmadan önce akordu (Sol–Re–La–Mi) kontrol et."
    ]

    private struct WeekPlan: Identifiable {
        let id: Int
        let kicker: String
        let title: String
        let desc: String
        let criteria: String
        let lessonTitles: [String]
    }

    private let weeks: [WeekPlan] = [
        .init(id: 1, kicker: "1. HAFTA", title: "Temel Duruş, Boş Tel & Düz Yay",
              desc: "Ayna karşısında rahat tutuş, paralel yay çekişi ve komşu teller arasında temiz dirsek geçişi.",
              criteria: "Geçiş ölçütü: Komşu tele çarpmadan 4 boş telde kesintisiz, cızırtısız ses.",
              lessonTitles: ["Boş tel alıştırması", "Tel geçişi · Komşu teller", "Ritimli boş tel (Dur-Kalk)"]),
        .init(id: 2, kicker: "2. HAFTA", title: "1. Pozisyon Parmak Kalıbı (0–4)",
              desc: "Dört telde de kavisli parmak uçlarıyla doğru basış ve 2–3 bitişik (yarım ses) kalıbını oturtma.",
              criteria: "Geçiş ölçütü: Viorca Alıştırma modunda her telde hatasız 0–4–0 iniş çıkış.",
              lessonTitles: ["La teli · 0–4 parmak", "Re teli · 0–4 parmak", "Sol teli · 0–4 parmak", "Mi teli · 0–4 parmak"]),
        .init(id: 3, kicker: "3. HAFTA", title: "Konumlar (Kapalı / Geri), 4. Parmak & Gam",
              desc: "Bemol (Geri 1) ve doğal (Kapalı 2) parmak ayrımlarını netleştirip 4. parmağı boş telle eşleme.",
              criteria: "Geçiş ölçütü: Re Majör gamda Fa# ve Do# seslerinin ibrede yeşil kalması.",
              lessonTitles: ["Kapalı 2. parmak · Re & La", "Geri 1. parmak · Sib & Fa", "4. parmak · Boş tel eşleme", "Re Majör gam (1 oktav)"]),
        .init(id: 4, kicker: "4. HAFTA", title: "Makamlar, Bağlı Geçiş & İlk Eserler",
              desc: "Türk müziği geçişlerini (1→0 bağlı kaydırma), Sarı Gelin melodisini ve gerçek solo keman eşliğini birleştirme.",
              criteria: "Geçiş ölçütü: Sarı Gelin ve Bach Menuet I'de ritmi koparmadan baştan sona akış.",
              lessonTitles: ["Uşşak dizisi (La karar)", "Bağlı geçiş etüdü (1→0)", "Sarı Gelin", "Bach · Partita No. 3 Menuet I (Solo Kayıt)"]),
        .init(id: 5, kicker: "5. HAFTA  ·  ORTA SEVİYE", title: "Hicaz & Rast Makamı, Noktalı Ritimler",
              desc: "Artık ikili (Sib–Do#) entonasyonunu, Rast dizisinde tel geçişlerini ve noktalı yay ritimlerini oturtma.",
              criteria: "Geçiş ölçütü: Hicaz ve Rast dizilerinde geri/kapalı parmaklarda sapma < 15 sent.",
              lessonTitles: ["Hicaz dizisi (La karar)", "Rast dizisi (Sol karar)", "Noktalı ritim etüdü", "Üsküdar'a Gider İken"]),
        .init(id: 6, kicker: "6. HAFTA  ·  REPERTUVAR & KONSER", title: "Aksak Türküler & Vivaldi Konser Pasajı",
              desc: "9/8 aksak tartım, uzun bağlı cümleler ve Vivaldi İlkbahar ile üst pozisyonlara ilk adım.",
              criteria: "Geçiş ölçütü: A–B döngüsüyle zor pasajları temizleyip gerçek keman kaydına eşlik.",
              lessonTitles: ["Eklemedir Koca Kavak", "Fikrimin İnce Gülü", "Harmandalı", "Vivaldi · İlkbahar · 1. Bölüm"])
    ]

    private let staffNotes: [(name: String, midi: Int, step: Int, posDesc: String, hand: String)] = [
        ("Sol3", 55, -3, "2. ek çizgi altı", "SOL · 0"),
        ("La3", 57, -2, "2. ek çizgi", "SOL · 1"),
        ("Si3", 59, -1, "1. ek çizgi altı", "SOL · 2"),
        ("Do4", 60, 0, "1. ek çizgi", "SOL · 3"),
        ("Re4", 62, 1, "1. çizgi altı", "RE · 0"),
        ("Mi4", 64, 2, "1. çizgi", "RE · 1"),
        ("Fa#4", 66, 3, "1. aralık", "RE · 2"),
        ("Sol4", 67, 4, "2. çizgi", "RE · 3"),
        ("La4", 69, 5, "2. aralık", "LA · 0"),
        ("Si4", 71, 6, "3. çizgi", "LA · 1"),
        ("Do#5", 73, 7, "3. aralık", "LA · 2"),
        ("Re5", 74, 8, "4. çizgi", "LA · 3"),
        ("Mi5", 76, 9, "4. aralık", "Mİ · 0"),
        ("Fa#5", 78, 10, "5. çizgi", "Mİ · 1"),
        ("Sol#5", 80, 11, "5. çizgi üstü", "Mİ · 2"),
        ("La5", 81, 12, "Üst 1. ek çizgi", "Mİ · 3")
    ]
    @State private var tappedNoteIdx = 8 // La4

    @State private var quizTargetIdx = 4
    @State private var quizOptions: [Int] = [0, 4, 8, 12]
    @State private var quizFeedback = "Hangi nota?"
    @State private var quizStreak = 0

    private let tabTitles = ["Duruş & El", "Yay & Ses", "Plan", "Nota Okuma"]

    var body: some View {
        ZStack {
            LinearGradient(colors: [Color(hex: 0x221710), ViorcaTheme.bg, Color(hex: 0x120C09)],
                           startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()

            GeometryReader { geo in
                let wide = geo.size.width >= 560
                let hPad: CGFloat = wide ? 24 : 14
                let maxW = wide ? min(760, geo.size.width - hPad * 2) : geo.size.width - hPad * 2

                VStack(spacing: 10) {
                    HStack(spacing: 12) {
                        LuthierButton(title: "‹ Geri", style: .ebony, fontSize: 13.5, height: 38) {
                            stopTimerAndFlush()
                            onBack()
                        }
                        VStack(alignment: .leading, spacing: 1) {
                            Text("Duruş, Yay & Çalışma Planı")
                                .font(.system(size: wide ? 21 : 18.5, weight: .bold, design: .serif))
                                .foregroundColor(ViorcaTheme.ivory)
                                .lineLimit(1)
                            Text("İnteraktif 3D teknik rehber  ·  6 haftalık müfredat")
                                .font(.system(size: 11.5))
                                .foregroundColor(ViorcaTheme.brass)
                                .lineLimit(1)
                        }
                        Spacer()
                    }

                    HStack(spacing: 6) {
                        ForEach(0..<4, id: \.self) { idx in
                            LuthierButton(
                                title: tabTitles[idx],
                                style: .ebony,
                                active: selectedTab == idx,
                                fullWidth: true,
                                fontSize: wide ? 12.2 : 10.5,
                                height: 38
                            ) {
                                if selectedTab == 2 && idx != 2 { stopTimerAndFlush() }
                                selectedTab = idx
                            }
                        }
                    }

                    ScrollView(showsIndicators: false) {
                        VStack(spacing: 14) {
                            switch selectedTab {
                            case 0: postureTab
                            case 1: bowTab
                            case 2: planTab
                            default: noteReadingTab
                            }
                        }
                        .padding(.top, 2)
                        .padding(.bottom, 26)
                    }
                }
                .frame(width: max(280, maxW))
                .padding(.top, 12)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            }
        }
        .onAppear {
            timerRemainingSec = presetMinutes(planPreset)[0] * 60
            makeQuiz()
        }
        .onDisappear { stopTimerAndFlush() }
        .onReceive(timerTick) { _ in
            guard timerRunning else { return }
            timerSessionSec += 1
            if timerRemainingSec > 1 {
                timerRemainingSec -= 1
            } else {
                flushTimerSeconds()
                doneBlocksMask |= (1 << timerBlockIdx)
                let mins = presetMinutes(planPreset)
                if timerBlockIdx < 3 {
                    timerBlockIdx += 1
                    timerRemainingSec = mins[timerBlockIdx] * 60
                } else {
                    timerRemainingSec = 0
                    timerRunning = false
                }
            }
        }
    }

    // MARK: - Tab 1: Duruş & El (1:1 Android GuideView.buildPostureTab)

    private var postureTab: some View {
        VStack(spacing: 12) {
            GuideHeroCard(imageName: "guide_posture", badgeText: "3D REHBER  ·  TEMEL DURUŞ")

            GuideStepCard(
                heading: "Temel Duruş ve Keman Yerleşimi",
                lead: "Doğru duruş omuz ve boyun yorgunluğunu önler; yayın kendiliğinden düz çekilmesini sağlar.",
                steps: [
                    ("Ayak ve Gövde Dengesi", "Ayaklar omuz genişliğinde açık olsun; sol ayak hafif önde durabilir. Ağırlığını iki ayağa eşit dağıt, dizleri kilitleme ve omurgayı dik ama rahat tut."),
                    ("Köprücük Kemiği & Omuzluk", "Kemanı omuzun tepesine değil sol köprücük kemiğinin üzerine yerleştir. Omuzluğu boynunun uzunluğuna göre ayarla; sol omzunu yukarı kaldırarak kemanı sıkıştırma."),
                    ("35°–45° Keman Açısı & Salyangoz", "Kemanın yüzünü yaklaşık 35°–45° sola çevir ve salyangozu yere paralel (burun hizasında) tut. Keman aşağı düşerse yay köprüden kayıp klavyeye doğru kaçar."),
                    ("Ayna ile Gevşeklik Kontrolü", "İlk hafta günde 2 dakika ayna karşısında çal. Çeneni hafifçe çeneliğe bırak, sol elini bıraktığında bile kemanın kısa süre dengede kalabildiğini hisset.")
                ]
            )

            GuideDoDontCard(
                heading: "Sık Yapılan Hatalar → Doğrusu",
                pairs: [
                    ("Sol omzu yukarı çekip kemanı boyunla sıkıştırmak", "Omuzlar aynı yatay hizada ve tamamen gevşek kalmalı; yüksekliği omuzluk tamamlar."),
                    ("Keman salyangozunun yere doğru sarkması", "Salyangozu hafif yukarıda ve yere paralel tut; böylece ses daha dolgun çıkar."),
                    ("Çeneyi aşırı bastırarak boynu kasmak", "Çene sadece başın doğal ağırlığıyla çeneliğe oturur; sıkma hissi olmamalı.")
                ]
            )

            GuideHeroCard(imageName: "guide_lefthand", badgeText: "3D REHBER  ·  SOL EL & 1. POZİSYON")
                .padding(.top, 4)

            GuideStepCard(
                heading: "Sol El, Bilek ve 1. Pozisyon Kalıbı",
                lead: "Temiz entonasyon için sol el kemanı taşımaz; sadece parmak uçlarıyla tellere hafifçe dokunur.",
                steps: [
                    ("Düz Bilek Kuralı", "Sol bileğini ne dışa şişir ne de içe bükerek kemanın sapına daya. Ön kolun sırtı ile elin sırtı tek ve doğal bir çizgi oluşturmalı."),
                    ("Başparmak & Hava Boşluğu", "Başparmağını sapın yan tarafına, işaret parmağının (1) karşısına yakın bir noktaya yumuşakça daya. Sapın altında başparmak kökü ile avuç arasında küçük bir üçgen hava boşluğu kalsın."),
                    ("Kavisli Parmak Uçları & Hafif Basınç", "Parmaklarını köprü gibi kıvrık tut ve teli tırnak dibindeki etli uçla bas. Teli tahtaya ezme; sesin cızırdamadığı en hafif basınç hız ve vibrasyon kazandırır."),
                    ("4. Parmak (Serçe) Uzanışı", "Serçe parmak kısa olduğu için sol dirseği biraz gövdenin altına (sağa) döndür. Bu küçük dönüş 4. parmağa zahmetsiz erişim verir.")
                ]
            )

            FingerboardMapInteractiveView()

            GuideGlossaryCard(
                heading: "Viorca 1. Pozisyon Konum Sözlüğü",
                items: [
                    ("0", "Boş tel — parmak basılmaz; akordun doğruluğunu kontrol et."),
                    ("Geri 1", "1. parmağı üst eşiğe yaklaştır (La'da Sib4, Mi'de Fa5)."),
                    ("Kapalı 2", "2. parmağı 1. parmağa bitişik bas (yarım ses aralığı)."),
                    ("2–3 Yakın", "Temel Majör kalıp: 2. ve 3. parmaklar birbirine bitişik."),
                    ("İleri 3", "3. parmağı köprüye doğru yarım ses kaydırarak bas."),
                    ("4 Serçe", "Boş telle aynı sesi verir; temizliği bir sonraki boş telle eşle.")
                ]
            )

            GuideStepCard(
                heading: "3. Pozisyon & Vibrato'ya Giriş",
                lead: "Orta seviye eserler (ör. Vivaldi İlkbahar) için elini 1. pozisyondan yukarı güvenle kaydırma ve sese canlılık katma.",
                steps: [
                    ("3. Pozisyon Referansı (1 = Eski 3)", "1. parmağını, 1. pozisyonda 3. parmağın bastığı yere kaydır. La telinde 1. parmak artık Re5 verir; bunu boş Re teliyle oktav olarak doğrulayabilirsin."),
                    ("Avuç Kökü Keman Omzuna Dokunur", "3. pozisyonda sol elinin tabanı keman gövdesinin omzuna hafifçe temas eder. Bu doğal temas elinin mesafeyi ezberlemesini kolaylaştırır."),
                    ("Hafif Kaydırma (Shift) Kuralı", "Pozisyon değiştirirken parmak basıncını %50 azalt, başparmak ve parmağı tek parça halinde kaydır. Sapı sıkmak geçişi sertleştirir."),
                    ("Bilekten Vibrato (~ ~)", "Önce 3. parmakta çalış: parmak ucunu perdeden kaydırmadan bileği geriye (hafif pes) ve tekrar hedef sese düzenli salınımla hareket ettir.")
                ]
            )

            GuideStepCard(
                heading: "Keman Bakımı & Hazırlık Kontrol Listesi",
                lead: "Temiz ses ve uzun ömürlü enstrüman için her çalışma öncesi ve sonrası 1 dakikalık rutin.",
                steps: [
                    ("Yay Gerginliği (1 Kalem Payı)", "Çalmadan önce topuk vidasını saat yönünde çevirerek çubuk ile kıllar arasında ~7–8 mm (bir kurşun kalem kalınlığı) boşluk bırak. Çaldıktan sonra mutlaka gevşet."),
                    ("Reçine Kullanımı", "Yeni yaya 10–15 uzun geçiş reçine sür; günlük kullanımda 2–3 hafif geçiş yeterlidir. Aşırı reçine sesi cızırtılı ve tozlu yapar."),
                    ("Burgu & Fiks ile Güvenli Akort", "Küçük farkları (%10–15 cent) kuyruktaki fiks vidalarıyla ayarla. Burgu çevirirken önce hafifçe gevşet, sonra içeri doğru nazikçe bastırarak sık — ani çekiş tel koparabilir."),
                    ("Çalma Sonrası Temizlik", "Her çalışma bitiminde tellerin ve göğüs tahtasının üzerindeki beyaz reçine tozunu kuru, yumuşak mikrofiber bezle sil; parmak yağını klavyeden al.")
                ]
            )

            LuthierCard(featured: false, padding: 14) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Hızlı Hazırlık İşaretleme")
                        .font(.system(size: 14.5, weight: .bold, design: .serif))
                        .foregroundColor(ViorcaTheme.gold)
                    ForEach(careItems.indices, id: \.self) { i in
                        let done = (careMask & (1 << i)) != 0
                        Button { careMask ^= (1 << i) } label: {
                            HStack(spacing: 10) {
                                Image(systemName: done ? "checkmark.circle.fill" : "circle")
                                    .foregroundColor(done ? ViorcaTheme.green : ViorcaTheme.muted)
                                Text(careItems[i])
                                    .font(.system(size: 12.8))
                                    .foregroundColor(done ? ViorcaTheme.muted : ViorcaTheme.ivory)
                                    .strikethrough(done)
                                    .multilineTextAlignment(.leading)
                                Spacer()
                            }
                            .padding(.vertical, 2)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            GuideCalloutCard(
                heading: "Çalmadan Önce 2 Dakikalık Isınma & Esneme",
                accent: ViorcaTheme.gold,
                bodyText: "• Omuzlar: Her iki omzu yavaşça 5 kez geriye, 5 kez öne çevirip tamamen bırak.\n• Boyun: Başını sağa ve sola yumuşakça eğ; çene sıkma alışkanlığını sıfırla.\n• Bilek & Parmaklar: İki elini serbestçe silkele, parmakları tek tek hafifçe açıp kapa.\n• Dokunuş: Kemanı aldıktan sonra 10 saniye boyunca parmakları tele basmadan havada kavisli gezdir."
            )
        }
    }

    // MARK: - Tab 2: Yay & Ses (1:1 Android GuideView.buildBowTab)

    private var bowTab: some View {
        VStack(spacing: 12) {
            GuideHeroCard(imageName: "guide_bowhold", badgeText: "3D REHBER  ·  YAY (ARŞE) TUTUŞU")

            GuideStepCard(
                heading: "Sağ El ve Yay (Arşe) Tutuşu",
                lead: "İyi sesin yarısı sağ eldedir. Parmaklar yayın ağırlığını sıkmadan taşıyan esnek bir süspansiyon gibi çalışır.",
                steps: [
                    ("Bükülü Başparmak Dayanağı", "Sağ başparmağını topuğun (frog) altındaki girintiye hafif bükülü şekilde yerleştir. Başparmağı düz kilitleme; düz başparmak tüm eli sertleştirir."),
                    ("Orta & Yüzük Parmak Dengesi", "Orta (2) ve yüzük (3) parmaklarını başparmağın tam karşısından topuğun üzerine yumuşakça bırak. Yayın ana dengesi bu üç noktada kurulur."),
                    ("İşaret Parmağı & Kol Ağırlığı", "İşaret parmağını deri sargının üzerinde ikinci boğumuna yakın yatır. Gerekli sesi parmakla ezerek değil, kolun doğal ağırlığını buraya aktararak üret."),
                    ("Yuvarlak Uçlu Serçe Parmak", "Serçe parmağı düzleştirmeden yuvarlak ucuyla sekizgen çubuğun üstüne koy. Özellikle yay topuğa gelirken yay dengesini serçe parmak korur.")
                ]
            )

            GuideCalloutCard(
                heading: "Kalem Alıştırması (Yaysız · Günde 2 dk)",
                accent: ViorcaTheme.brass,
                bodyText: "Yayı eline almadan önce normal bir kurşun kalemle tutuşunu otomatikleştirebilirsin:\n• Başparmağını bükülü tut, kalemi orta ve yüzük parmakla kavra.\n• Yuvarlak serçe parmağını kalemin üstüne koyup kalemi 5 kez yukarı-aşağı kaldır.\n• Bileğin ve parmakların kasılmadan kalemin dengede kaldığını gör."
            )

            GuideHeroCard(imageName: "guide_bowzone", badgeText: "3D REHBER  ·  TEMAS NOKTASI & BÖLGELER")
                .padding(.top, 4)

            BowPaceTrainerCardView()

            SoundDiagnosticCardView { lessonTitle in
                if let found = songs.first(where: { $0.title == lessonTitle }) {
                    stopTimerAndFlush()
                    onSelectSong(found)
                }
            }

            GuideStepCard(
                heading: "Temas Noktası, 3 Yay Bölgesi ve Tel Seviyeleri",
                lead: "Temiz ve parlak keman sesi için yayın köprüye paralel çizgide ve doğru hız–ağırlık dengesinde akması gerekir.",
                steps: [
                    ("Köprüye Paralel 90° Ses Koridoru", "Yayın kıllarını köprü ile klavye ucunun tam ortasındaki koridorda, tellere 90° dik tut. Köprüye yaklaştıkça ses güçlenir, klavyeye yaklaştıkça yumuşar."),
                    ("3 Temel Yay Bölgesi", "Topuk (ağır, kısa vurgular), Orta (rahat ritim ve dur-kalk etütleri) ve Uç (hafif, uzun bağlı cümleler). Başlangıçta tam yayın ortasından başla."),
                    ("Sağ Dirsek Tel Seviyeleri", "Tel değiştirirken yalnızca bileği değil tüm sağ kolu dirsekten kaldırıp indir. SOL teli en yüksek dirsek seviyesi, Mİ teli ise en alçak seviyedir."),
                    ("Hız × Ağırlık × Temas Dengesi", "Yavaş çektiğinde hafif ağırlıkla köprüye biraz yaklaş; hızlı çektiğinde ağırlığı azaltıp merkeze dön. İki parametre değişmeden tekini zorlamak tonu bozar.")
                ]
            )

            GuideDoDontCard(
                heading: "Ses Sorunları & Hızlı Çözüm",
                pairs: [
                    ("Cızırtılı / ezilen ses → Çok baskı veya yavaş yay", "Kol ağırlığını azalt, yayı biraz daha hızlı ve köprü–klavye ortasından çek."),
                    ("Havalı / fısıltılı ses → Çok az baskı veya klavyeye kayma", "Yayı köprüye doğru 1 cm kaydır ve işaret parmağıyla hafif doğal ağırlık ver."),
                    ("Komşu tele çarpma → Sabit kalmayan dirsek açısı", "Çalacağın tek telin açısında dirseğini sabitle; önce boş telde tel geçişi çalış.")
                ]
            )

            GuideGlossaryCard(
                heading: "Temel Yay Teknikleri & İfade Sözlüğü",
                items: [
                    ("Détaché", "Her nota ayrı, pürüzsüz ve kesintisiz yay değişimiyle çalınır."),
                    ("Legato (╰▸)", "Tek yay çekişinde iki veya daha fazla notayı yumuşakça bağlama."),
                    ("Staccato", "Yayın ortasında kısa ve net dur-kalk vurgulu artikülasyon."),
                    ("p · mf · f", "Gürlük kontrolü: ağırlık + köprüye yakınlık + yay hızı dengesi."),
                    ("Vibrato (~ ~)", "Sabit parmak ucunda bilekten geriye–öne yumuşak salınım (önce 3. parmak).")
                ]
            )

            GuideStepCard(
                heading: "Keman & Yay Bakım Rehberi",
                lead: "Düzenli küçük bakım, kemanının tonunu ve yayının dengesini yıllarca korur.",
                steps: [
                    ("Çalım Bitince Yay Vidasını Gevşet", "Çubuğun doğal kavisi bozulmasın diye her çalışma sonunda yay kıllarını hafifçe gevşet."),
                    ("Ölçülü Reçine Kullan", "Günde 2–3 hafif sürüş yeterlidir; fazla reçine tellerde beyaz toz ve cızırtı yapar."),
                    ("Reçine Tozunu Mikrofiber Bezle Sil", "Her çalışmadan sonra telleri, köprü çevresini ve verniği kuru, yumuşak bezle nazikçe temizle."),
                    ("Nem (%40–60) ve Sıcaklık Koruması", "Kemanı kalorifer, güneş ışığı veya soğuk araç içinde bırakma; her zaman kutusunda sakla.")
                ]
            )
        }
    }

    // MARK: - Tab 3: 6-Week Plan & Daily Timer

    private var planTab: some View {
        let mins = presetMinutes(planPreset)
        let totalMin = mins.reduce(0, +)
        let dailyDone = (0..<4).filter { (doneBlocksMask & (1 << $0)) != 0 }.count
        let weekDone = (1...6).filter { (doneWeeksMask & (1 << $0)) != 0 }.count
        let pct = Int(Double(dailyDone + weekDone) * 100.0 / 10.0)
        let blockDescs = [
            "4 boş teli 440 Hz referansla akortla; her telde 4 yavaş tam yay çek.",
            "Yavaş tempoda 0–4 kalıbı, kapalı 2 veya geri 1. parmak yerleşimi.",
            "Günün gamını/makamını temiz entonasyonla çıkıp in; 4. parmağı boş telle eşle.",
            "Seçtiğin eserin zor 4–5 notalık bölümünü A–B döngüsüyle çalışıp eşlikle çal."
        ]

        return VStack(spacing: 12) {
            // Progress Banner
            LuthierCard(featured: false, padding: 14) {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("Bugün: \(dailyDone)/4  ·  Hafta: \(weekDone)/6")
                            .font(.system(size: 13, weight: .bold, design: .serif))
                            .foregroundColor(ViorcaTheme.ivory)
                        Spacer()
                        if dailyDone > 0 {
                            Button("Bugünü sıfırla") { doneBlocksMask = 0 }
                                .font(.system(size: 11.5, weight: .bold))
                                .foregroundColor(ViorcaTheme.brass)
                        }
                    }
                    GeometryReader { g in
                        ZStack(alignment: .leading) {
                            RoundedRectangle(cornerRadius: 4).fill(Color(hex: 0x38291D))
                            RoundedRectangle(cornerRadius: 4)
                                .fill(LinearGradient(colors: [Color(hex: 0xC98620), ViorcaTheme.gold, Color(hex: 0x5AD98A)], startPoint: .leading, endPoint: .trailing))
                                .frame(width: g.size.width * CGFloat(pct) / 100.0)
                        }
                    }
                    .frame(height: 7)
                }
            }

            // Daily Live Countdown Timer
            LuthierCard(featured: true, padding: 15) {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Günlük \(totalMin) Dakikalık Canlı Akış")
                        .font(.system(size: 17, weight: .bold, design: .serif))
                        .foregroundColor(ViorcaTheme.ivory)
                    Text("Süreyi seçip zamanlayıcıyı başlat; her aşama bitince sonrakine geçer ve günlük çalışma sürene işlenir.")
                        .font(.system(size: 12)).foregroundColor(ViorcaTheme.dim)

                    HStack(spacing: 6) {
                        LuthierButton(title: "15 dk Hızlı", style: .chip, active: planPreset == 0, fullWidth: true, fontSize: 11.5, height: 34) { selectPreset(0) }
                        LuthierButton(title: "30 dk Dengeli", style: .chip, active: planPreset == 1, fullWidth: true, fontSize: 11.5, height: 34) { selectPreset(1) }
                        LuthierButton(title: "45 dk Yoğun", style: .chip, active: planPreset == 2, fullWidth: true, fontSize: 11.5, height: 34) { selectPreset(2) }
                    }

                    LuthierCard(featured: false, padding: 12) {
                        VStack(spacing: 8) {
                            HStack {
                                Text("Aşama \(timerBlockIdx + 1)/4  ·  \(stageNames[timerBlockIdx])")
                                    .font(.system(size: 12.5, weight: .bold))
                                    .foregroundColor(ViorcaTheme.gold)
                                Spacer()
                                Text(String(format: "%02d:%02d", timerRemainingSec / 60, timerRemainingSec % 60))
                                    .font(.system(size: 22, weight: .bold, design: .serif))
                                    .foregroundColor(ViorcaTheme.ivory)
                            }
                            HStack(spacing: 6) {
                                LuthierButton(title: timerRunning ? "⏸ Duraklat" : "▶ Başlat", style: .brass, fullWidth: true, fontSize: 12.5, height: 38) {
                                    timerRunning.toggle()
                                    if !timerRunning { flushTimerSeconds() }
                                }
                                LuthierButton(title: "⏭ Sonraki", style: .ebony, fullWidth: true, fontSize: 12, height: 38) {
                                    flushTimerSeconds()
                                    timerBlockIdx = (timerBlockIdx + 1) % 4
                                    timerRemainingSec = mins[timerBlockIdx] * 60
                                }
                                LuthierButton(title: "↺", style: .ebony, fontSize: 14, height: 38) {
                                    stopTimerAndFlush()
                                    timerBlockIdx = 0
                                    timerRemainingSec = mins[0] * 60
                                }
                                .frame(width: 44)
                            }
                        }
                    }

                    ForEach(0..<4, id: \.self) { i in
                        let done = (doneBlocksMask & (1 << i)) != 0
                        Button { doneBlocksMask ^= (1 << i) } label: {
                            HStack(alignment: .top, spacing: 10) {
                                Image(systemName: done ? "checkmark.circle.fill" : "circle")
                                    .foregroundColor(done ? ViorcaTheme.green : ViorcaTheme.muted)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("\(mins[i]) dk  ·  \(stageNames[i])")
                                        .font(.system(size: 13, weight: .bold))
                                        .foregroundColor(done ? ViorcaTheme.muted : ViorcaTheme.ivory)
                                    Text(blockDescs[i])
                                        .font(.system(size: 11.5))
                                        .foregroundColor(ViorcaTheme.dim)
                                        .multilineTextAlignment(.leading)
                                }
                                Spacer()
                            }
                        }
                        .buttonStyle(.plain)
                    }

                    if let onOpenTuner {
                        LuthierButton(title: "Akort Ekranını Aç ›", style: .brass, fullWidth: true, fontSize: 13.5, height: 42) {
                            stopTimerAndFlush()
                            onOpenTuner()
                        }
                    }
                }
            }

            // 6 Weekly Curriculum Cards
            ForEach(weeks) { week in
                let wDone = (doneWeeksMask & (1 << week.id)) != 0
                LuthierCard(featured: false, padding: 14) {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text(week.kicker)
                                .font(.system(size: 10, weight: .bold))
                                .tracking(1.1)
                                .foregroundColor(ViorcaTheme.gold)
                            Spacer()
                            Button {
                                doneWeeksMask ^= (1 << week.id)
                            } label: {
                                Label(wDone ? "Tamamlandı" : "İşaretle", systemImage: wDone ? "checkmark.seal.fill" : "circle")
                                    .font(.system(size: 11.5, weight: .bold))
                                    .foregroundColor(wDone ? ViorcaTheme.green : ViorcaTheme.muted)
                            }
                            .buttonStyle(.plain)
                        }
                        Text(week.title)
                            .font(.system(size: 16, weight: .bold, design: .serif))
                            .foregroundColor(ViorcaTheme.ivory)
                        Text(week.desc)
                            .font(.system(size: 12.5))
                            .foregroundColor(ViorcaTheme.dim)
                        Text(week.criteria)
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundColor(Color(hex: 0x86EFAC))
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: 6)], spacing: 6) {
                            ForEach(week.lessonTitles, id: \.self) { lt in
                                LuthierButton(title: "♪ \(lt)", style: .chip, fullWidth: true, fontSize: 11.2, height: 34) {
                                    if let found = songs.first(where: { $0.title == lt }) ?? songs.first(where: { $0.title.localizedCaseInsensitiveContains(lt.components(separatedBy: " ").first ?? lt) }) {
                                        stopTimerAndFlush()
                                        onSelectSong(found)
                                    }
                                }
                            }
                        }
                    }
                }
            }

            LuthierCard(featured: true, padding: 14) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Altın Çalışma İlkeleri")
                        .font(.system(size: 15, weight: .bold, design: .serif))
                        .foregroundColor(ViorcaTheme.gold)
                    Text("1. Hız değil temiz ses ve gerginliksiz tutuş önceliklidir; önce 45–60 BPM ile başla.\n2. Parçanın tamamını baştan sona tekrarlamak yerine takıldığın 4–5 notayı 5 kez temiz çal.\n3. Omuz, boyun veya bilekte ağrı hissedersen hemen durup 1 dakika kollarını salla.\n4. Türk müziğindeki koma sesleri uygulamada en yakın yarım sese yuvarlanarak gösterilir.")
                        .font(.system(size: 12.2))
                        .foregroundColor(ViorcaTheme.dim)
                        .lineSpacing(3)
                }
            }
        }
    }

    // MARK: - Tab 4: Nota Okuma (All 6 Android Cards)

    private var noteReadingTab: some View {
        let sel = staffNotes[tappedNoteIdx]
        return VStack(spacing: 12) {
            // 1. Etkileşimli Porte & Nota Haritası (Scrollable 16-note staff)
            LuthierCard(featured: false, padding: 15) {
                VStack(alignment: .leading, spacing: 9) {
                    Text("Etkileşimli Porte & Nota Haritası")
                        .font(.system(size: 17, weight: .bold, design: .serif))
                        .foregroundColor(ViorcaTheme.ivory)
                    Text("Kemanın 1. pozisyondaki 16 doğal notası. Herhangi bir notaya dokun: porte yerini, tel/parmağını gör ve sesini dinle.")
                        .font(.system(size: 12.5)).foregroundColor(ViorcaTheme.dim)

                    ScrollView(.horizontal, showsIndicators: false) {
                        interactiveStaffCanvas
                            .frame(width: 16 * 50 + 70, height: 156)
                    }
                    .background(LinearGradient(colors: [ViorcaTheme.lightTop, ViorcaTheme.lightBot], startPoint: .top, endPoint: .bottom))
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(ViorcaTheme.parchmentBorder, lineWidth: 1.2))

                    Text("\(sel.name)  ·  \(sel.posDesc)  ·  \(sel.hand)")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(ViorcaTheme.gold)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                        .background(Color(hex: 0x1B130E))
                        .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous).stroke(ViorcaTheme.brass.opacity(0.55), lineWidth: 1))
                }
            }

            // 2. Nota Süreleri ve Es (Susma) İşaretleri (Vector drawn — zero [?]!)
            LuthierCard(featured: false, padding: 15) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Nota Süreleri ve Es (Susma) İşaretleri")
                        .font(.system(size: 17, weight: .bold, design: .serif))
                        .foregroundColor(ViorcaTheme.ivory)
                    Text("Nota başının içi, sapı, bayrağı ve yanındaki nokta sesin kaç vuruş süreceğini belirler.")
                        .font(.system(size: 12.5)).foregroundColor(ViorcaTheme.dim)
                    durationLegendCanvas
                        .frame(height: 228)
                        .background(LinearGradient(colors: [ViorcaTheme.lightTop, ViorcaTheme.lightBot], startPoint: .top, endPoint: .bottom))
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(ViorcaTheme.parchmentBorder, lineWidth: 1.2))
                }
            }

            // 3. Arıza, Ölçü ve Keman İşaretleri (8-row glossary)
            LuthierCard(featured: false, padding: 15) {
                VStack(alignment: .leading, spacing: 9) {
                    Text("Arıza, Ölçü ve Keman İşaretleri")
                        .font(.system(size: 17, weight: .bold, design: .serif))
                        .foregroundColor(ViorcaTheme.ivory)
                    let rows: [(String, String)] = [
                        ("♯  Diyez", "Notayı yarım ses tizleştirir; parmağı yarım parmak ileri (köprüye doğru) kaydır."),
                        ("♭  Bemol", "Notayı yarım ses pesleştirir; parmağı yarım parmak geri (üst eşiğe doğru) çek."),
                        ("♮  Natürel (Bekar)", "Önceki diyez veya bemolü iptal eder, notayı doğal yerine döndürür."),
                        ("4/4 · 3/4 · 9/8", "Üst rakam ölçüde kaç vuruş olduğunu, alt rakam 1 vuruşun hangi nota olduğunu gösterir."),
                        ("Π (Aşağı) / V (Yukarı)", "Π yayı topuktan uca çek; V yayı uçtan topuğa it."),
                        ("⌒  Bağ (Legato)", "Aynı iki nota arasında tek uzun ses; farklı notalarda yayı durdurmadan tek yayda çal."),
                        (":||  Tekrar İşareti", "İki noktalı çizgi arasındaki bölümü başa dönüp bir kez daha çal."),
                        ("~ ~  Vibrato · tr Tril", "~ ~ uzun notada sol bilekten sıcak titreşim; tr komşu notayla hızlı gidip gelme.")
                    ]
                    ForEach(rows, id: \.0) { sym, desc in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(sym).font(.system(size: 13, weight: .bold)).foregroundColor(ViorcaTheme.gold)
                            Text(desc).font(.system(size: 12)).foregroundColor(ViorcaTheme.dim)
                        }
                        .padding(.vertical, 2)
                    }
                }
            }

            // 4. Hızlı Nota Tanıma Testi (with streak counter)
            LuthierCard(featured: true, padding: 15) {
                VStack(spacing: 10) {
                    HStack {
                        Text("Hızlı Nota Tanıma Testi")
                            .font(.system(size: 17, weight: .bold, design: .serif))
                            .foregroundColor(ViorcaTheme.ivory)
                        Spacer()
                        Text("Seri: \(quizStreak)")
                            .font(.system(size: 12.5, weight: .bold))
                            .foregroundColor(ViorcaTheme.gold)
                    }
                    singleNoteStaff(step: staffNotes[quizTargetIdx].step, color: ViorcaTheme.ink)
                        .frame(height: 122)
                        .background(LinearGradient(colors: [ViorcaTheme.lightTop, ViorcaTheme.lightBot], startPoint: .top, endPoint: .bottom))
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(ViorcaTheme.parchmentBorder, lineWidth: 1.2))
                    Text(quizFeedback)
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(quizFeedback.hasPrefix("✓") ? ViorcaTheme.green : (quizFeedback.hasPrefix("✗") ? ViorcaTheme.red : ViorcaTheme.dim))
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                        ForEach(quizOptions, id: \.self) { idx in
                            LuthierButton(title: staffNotes[idx].name, style: .ebony, fullWidth: true, fontSize: 14, height: 42) { answerQuiz(idx) }
                        }
                    }
                    LuthierButton(title: "↻ Yeni Nota", style: .chip, fullWidth: true, fontSize: 12, height: 36) { makeQuiz() }
                }
            }

            // 5. 3. Pozisyona Giriş (Oktav Eşleme)
            LuthierCard(featured: false, padding: 15) {
                VStack(alignment: .leading, spacing: 9) {
                    Text("3. Pozisyona Giriş (Oktav Eşleme)")
                        .font(.system(size: 17, weight: .bold, design: .serif))
                        .foregroundColor(ViorcaTheme.ivory)
                    Text("3. pozisyonda 1. parmak, eski 3. parmağın yerine geçer. Çiftleri sırayla dinle: alt boş telle kusursuz oktav tınlıyorsa yerin doğrudur.")
                        .font(.system(size: 12.2)).foregroundColor(ViorcaTheme.dim)
                    HStack(spacing: 8) {
                        LuthierButton(title: "♪ RE boş tel (Re4)", style: .ebony, fullWidth: true, fontSize: 11.5, height: 38) { violin.playNote(midi: 62, duration: 1.0) }
                        LuthierButton(title: "♪ LA · 1. prm (Re5)", style: .brass, fullWidth: true, fontSize: 11.5, height: 38) { violin.playNote(midi: 74, duration: 1.0) }
                    }
                    HStack(spacing: 8) {
                        LuthierButton(title: "♪ LA boş tel (La4)", style: .ebony, fullWidth: true, fontSize: 11.5, height: 38) { violin.playNote(midi: 69, duration: 1.0) }
                        LuthierButton(title: "♪ Mİ · 1. prm (La5)", style: .brass, fullWidth: true, fontSize: 11.5, height: 38) { violin.playNote(midi: 81, duration: 1.0) }
                    }
                }
            }

            // 6. Hızlı Ezber Kuralı
            LuthierCard(featured: true, padding: 14) {
                VStack(alignment: .leading, spacing: 5) {
                    Text("Hızlı Ezber Kuralı")
                        .font(.system(size: 15, weight: .bold, design: .serif))
                        .foregroundColor(ViorcaTheme.gold)
                    Text("5 çizgi alttan üste: Mi – Sol – Si – Re – Fa.\n4 aralık alttan üste: Fa – La – Do – Mi.\nSol anahtarının kıvrımı 2. çizgiyi sarar ve o çizginin Sol4 olduğunu gösterir.")
                        .font(.system(size: 12.5)).foregroundColor(ViorcaTheme.dim).lineSpacing(3)
                }
            }
        }
    }

    private var interactiveStaffCanvas: some View {
        Canvas { ctx, size in
            let step: CGFloat = 11.5
            let half = step * 0.5
            let staffTop: CGFloat = 34
            let baseY = staffTop + step * 4
            for i in 0..<5 {
                let y = staffTop + CGFloat(i) * step
                var p = Path(); p.move(to: CGPoint(x: 12, y: y)); p.addLine(to: CGPoint(x: size.width - 12, y: y))
                ctx.stroke(p, with: .color(ViorcaTheme.ink.opacity(0.55)), lineWidth: 1.0)
            }
            EngravingGlyphs.drawTrebleClef(ctx: &ctx, x: 26, y: staffTop + step * 3, scale: 0.92, color: ViorcaTheme.ink)
            for (i, n) in staffNotes.enumerated() {
                let cx = 64 + CGFloat(i) * 50
                let isSel = i == tappedNoteIdx
                if isSel {
                    ctx.fill(Path(roundedRect: CGRect(x: cx - 22, y: 10, width: 44, height: size.height - 20), cornerRadius: 8),
                             with: .color(ViorcaTheme.gold.opacity(0.28)))
                }
                let cy = baseY - CGFloat(n.step + 3) * half
                let strName = n.hand.components(separatedBy: " ").first ?? "LA"
                let col = ViorcaTheme.stringColor(for: strName)
                var l = 0
                while l >= n.step + 3 {
                    let ly = baseY - CGFloat(l) * half
                    var lp = Path(); lp.move(to: CGPoint(x: cx - 10, y: ly)); lp.addLine(to: CGPoint(x: cx + 10, y: ly))
                    ctx.stroke(lp, with: .color(ViorcaTheme.ink.opacity(0.7)), lineWidth: 1.0)
                    l -= 2
                }
                var h = 10
                while h <= n.step + 3 {
                    let hy = baseY - CGFloat(h) * half
                    var hp = Path(); hp.move(to: CGPoint(x: cx - 10, y: hy)); hp.addLine(to: CGPoint(x: cx + 10, y: hy))
                    ctx.stroke(hp, with: .color(ViorcaTheme.ink.opacity(0.7)), lineWidth: 1.0)
                    h += 2
                }
                ctx.fill(Path(ellipseIn: CGRect(x: cx - 6.8, y: cy - 4.8, width: 13.6, height: 9.6)), with: .color(col))
                ctx.draw(Text(n.name).font(.system(size: 10, weight: isSel ? .bold : .medium)).foregroundColor(col),
                         at: CGPoint(x: cx, y: size.height - 24))
                ctx.draw(Text(n.hand).font(.system(size: 8.5)).foregroundColor(ViorcaTheme.inkSoft),
                         at: CGPoint(x: cx, y: size.height - 11))
            }
        }
        .contentShape(Rectangle())
        .onTapGesture { location in
            let idx = Int((location.x - 39) / 50)
            if staffNotes.indices.contains(idx) {
                tappedNoteIdx = idx
                violin.playNote(midi: staffNotes[idx].midi, duration: 0.95)
            }
        }
    }

    private var durationLegendCanvas: some View {
        let items: [(String, Double, String)] = [
            ("Birlik", 4.0, "4 vuruş"),
            ("İkilik", 2.0, "2 vuruş"),
            ("Dörtlük", 1.0, "1 vuruş"),
            ("Noktalı 4'lük", 1.5, "1,5 vuruş"),
            ("Sekizlik", 0.5, "0,5 vuruş"),
            ("Onaltılık", 0.25, "0,25 vuruş")
        ]
        return Canvas { ctx, size in
            let rowH = size.height / CGFloat(items.count)
            for (i, item) in items.enumerated() {
                let yTop = CGFloat(i) * rowH + 6
                let step: CGFloat = 6.0
                if i > 0 {
                    var sep = Path(); sep.move(to: CGPoint(x: 12, y: CGFloat(i) * rowH)); sep.addLine(to: CGPoint(x: size.width - 12, y: CGFloat(i) * rowH))
                    ctx.stroke(sep, with: .color(Color(hex: 0xC2A77D, alpha: 0.45)), lineWidth: 0.8)
                }
                let dummy = ScoreNote(id: i, start: 0, beats: item.1, midi: 69, step: 5, name: "La4", rawHand: "LA · 0", lyric: "", mark: "")
                EngravingGlyphs.drawNoteGlyph(ctx: &ctx, note: dummy, cx: 44, staffTop: yTop, half: step * 0.5, ink: ViorcaTheme.ink, paperBg: ViorcaTheme.lightTop)
                EngravingGlyphs.drawRest(ctx: &ctx, beats: item.1, cx: 108, staffTop: yTop, step: step, ink: ViorcaTheme.inkSoft)
                ctx.draw(Text(item.0).font(.system(size: 13, weight: .bold)).foregroundColor(ViorcaTheme.ink),
                         at: CGPoint(x: 190, y: yTop + rowH * 0.36))
                ctx.draw(Text(item.2).font(.system(size: 12, weight: .semibold)).foregroundColor(ViorcaTheme.colSol),
                         at: CGPoint(x: size.width - 48, y: yTop + rowH * 0.36))
            }
        }
    }

    private func singleNoteStaff(step: Int, color: Color) -> some View {
        Canvas { ctx, size in
            let gap: CGFloat = 12.5
            let top: CGFloat = (size.height - gap * 4) / 2
            let baseY = top + gap * 4
            let stepPx = gap / 2
            for i in 0..<5 {
                let y = top + CGFloat(i) * gap
                var p = Path(); p.move(to: CGPoint(x: 24, y: y)); p.addLine(to: CGPoint(x: size.width - 24, y: y))
                ctx.stroke(p, with: .color(color.opacity(0.55)), lineWidth: 1)
            }
            EngravingGlyphs.drawTrebleClef(ctx: &ctx, x: 44, y: top + gap * 3, scale: 0.92, color: color)
            let cx = size.width / 2 + 12
            let cy = baseY - CGFloat(step + 3) * stepPx
            ctx.fill(Path(ellipseIn: CGRect(x: cx - 10, y: cy - 7, width: 20, height: 14)), with: .color(ViorcaTheme.colSol))
            var l = 0
            while l >= step + 3 {
                let ly = baseY - CGFloat(l) * stepPx
                var lp = Path(); lp.move(to: CGPoint(x: cx - 16, y: ly)); lp.addLine(to: CGPoint(x: cx + 16, y: ly))
                ctx.stroke(lp, with: .color(color.opacity(0.75)), lineWidth: 1.2)
                l -= 2
            }
            var h = 10
            while h <= step + 3 {
                let hy = baseY - CGFloat(h) * stepPx
                var hp = Path(); hp.move(to: CGPoint(x: cx - 16, y: hy)); hp.addLine(to: CGPoint(x: cx + 16, y: hy))
                ctx.stroke(hp, with: .color(color.opacity(0.75)), lineWidth: 1.2)
                h += 2
            }
        }
    }

    private func presetMinutes(_ preset: Int) -> [Int] {
        if preset == 0 { return [3, 4, 4, 4] }
        if preset == 2 { return [7, 10, 13, 15] }
        return [5, 7, 8, 10]
    }

    private func selectPreset(_ p: Int) {
        stopTimerAndFlush()
        planPreset = p
        timerBlockIdx = 0
        doneBlocksMask = 0
        timerRemainingSec = presetMinutes(p)[0] * 60
    }

    private func stopTimerAndFlush() {
        timerRunning = false
        flushTimerSeconds()
    }

    private func flushTimerSeconds() {
        if timerSessionSec >= 3 {
            progress.addPracticeSeconds(timerSessionSec)
        }
        timerSessionSec = 0
    }

    private func makeQuiz() {
        quizTargetIdx = Int.random(in: 0..<staffNotes.count)
        var opts: Set<Int> = [quizTargetIdx]
        while opts.count < 4 { opts.insert(Int.random(in: 0..<staffNotes.count)) }
        quizOptions = Array(opts).shuffled()
        quizFeedback = "Hangi nota?"
    }

    private func answerQuiz(_ idx: Int) {
        let ans = staffNotes[quizTargetIdx]
        if idx == quizTargetIdx {
            quizStreak += 1
            violin.playNote(midi: ans.midi, duration: 0.75)
            quizFeedback = "✓ Doğru!  \(ans.name)  (\(ans.hand))"
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.95) { makeQuiz() }
        } else {
            quizStreak = 0
            quizFeedback = "✗ Yanlış — Doğrusu: \(ans.name) (\(ans.posDesc) · \(ans.hand))"
        }
    }

    private func guideCard(title: String, imageName: String, body: String) -> some View {
        LuthierCard(featured: false, padding: 15) {
            VStack(alignment: .leading, spacing: 10) {
                Text(title)
                    .font(.system(size: 16, weight: .bold, design: .serif))
                    .foregroundColor(ViorcaTheme.gold)
                if let uiImg = BundleAssets.image(imageName, ext: "jpg") {
                    Image(uiImage: uiImg)
                        .resizable()
                        .scaledToFill()
                        .frame(maxWidth: .infinity, minHeight: 260, maxHeight: 290)
                        .clipped()
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(ViorcaTheme.brass.opacity(0.45), lineWidth: 1))
                }
                Text(body)
                    .font(.system(size: 13.5))
                    .foregroundColor(ViorcaTheme.ivory)
                    .lineSpacing(3)
            }
        }
    }
}
