# Yazılım Mühendisliği için Yenilik Algoritması (Ruby 3.4)

Bu proje; **Hız**, **System 1 Karar Modelleri (TypeSafe Jev / Decision API)** ve **Altshuller TRIZ Yenilik Algoritması** kavramlarını harici gem kullanmadan, yalnızca Ruby standart kütüphanesi (`net/http`, `uri`, `json`, `minitest`, `stringio`) ile bir araya getiren 4 adımlı terminal uygulamasıdır (`ruby yenilik.rb`).

---

## 1. Kurulum ve Çalıştırma

### Ön Koşullar
- Ruby `3.4` (`.ruby-version`) — harici gem kurulumu gerekmez.

### Çalıştırma (Çevrimdışı / Yerel System 1 Motoru)
```bash
ruby yenilik.rb
```

### Canlı System 1 / Decision API ile Çalıştırma
API anahtarları **asla koda gömülmez**; yalnızca ortam değişkenlerinden `ENV.fetch(...)` ile okunur:

**TypeSafe Jev API (`https://api.typesafe.ai/v1/systemone`):**
```powershell
# PowerShell
$env:TYPESAFE_API_KEY="ts_..."
ruby yenilik.rb
```
```bash
# Bash / Zsh
TYPESAFE_API_KEY="ts_..." ruby yenilik.rb
```

**OpenRouter Jev Decisions API (`https://openrouter.ai/api/alpha/decisions`):**
```powershell
$env:OPENROUTER_API_KEY="sk-or-..."
ruby yenilik.rb
```

**Gemini Decision API:**
```powershell
$env:GEMINI_API_KEY="AIza..."
ruby yenilik.rb
```

**İsteğe bağlı CLI bayrakları:**
- `ruby yenilik.rb --mode=local` — API anahtarı tanımlı olsa bile yerel kalibreli System 1 motorunu zorlar.
- `ruby yenilik.rb --no-color` — ANSI renk çıktılarını kapatır (`NO_COLOR=1` ile de kapatılabilir).

### Birim Testlerini Çalıştırma (Ağsız Minitest)
Tüm testler fake/stub yanıtlarla tamamen ağsız çalışır:

**PowerShell:**
```powershell
ruby -Ilib -Itest -e 'Dir.glob(%q[test/*_test.rb]).sort.each { |f| require File.expand_path(f) }'
```

**Bash / Zsh:**
```bash
ruby -Ilib -Itest -e 'Dir.glob("test/*_test.rb").sort.each { |f| require File.expand_path(f) }'
```

---

## 2. Nasıl Çalışır? (4 Adımlı Akış & 100 Puan Özellikleri)

1. **Adım 1 — Niyet / Problem Girişi:** Kullanıcı yaşadığı yazılım mühendisliği problemini tek cümleyle girer.
2. **Adım 2 — İyileştirilecek Problemi Seçme:** 5 güçlü yazılım mühendisliği adayı + `other/none` sunulur. Kullanıcı seçimini yaparken karar modeli `Thread.new` ile **paralelde** kalibreli olasılıklarını hesaplar (cevap o anda gizli kalır).
3. **Adım 3 — TRIZ Çelişkisi (Bozulan Parametre) ve Çözüm Adayı:** Önce iyileştirme sırasında neyin bozulacağı (çelişki), ardından bu çelişkiyi aşacak TRIZ çözüm kalıbı seçilir; her iki adımda da model paralelde çalışır.
4. **Adım 4 — Renkli Tablo Karne, Hız Kıyaslaması, Fail-Closed ve Çoklu Tur:**
   - **Ceza Puanı:** Modelin 1. sırası → `0` ceza, 2. sırası → `2` ceza, 3. sırası → `4` ceza, 4. ve altı → `6` ceza puanı.
   - **Canlı Hız Kıyaslaması:** Her adımın yanıt süresi (`ms`) ölçülür ve karne sonunda tipik Generative LLM (System 2: `5.000–11.000 ms`) süresiyle kıyaslanır.
   - **Fail-Closed Davranışı:** Kapsam dışı veya belirsiz bir problemde sabit seçeneklerde güçlü eşleşme yoksa model `other/none` seçer (veya `<%35` güvende uyarı verir) ve karneye `[FAIL-CLOSED UYARISI]` basar.
   - **Çoklu Tur Desteği:** Her tur sonunda kullanıcı yeni bir senaryoyla devam edebilir; oturum bitiminde kümülatif özet gösterilir.

---

## 3. Örnek Terminal Karne Çıktısı

```text
==============================================================================
  ADIM 4 — OYUNLAŞTIRMA VE TRIZ KARAR KARNESİ
==============================================================================
Niyet: "Uygulamam cok yavas"

┌──────────────────────────┬────────────────────────┬────────────────────────┬──────┬──────────┐
│ Adım                     │ Model 1. (%)           │ Senin Seçimin          │ Ceza │     Süre │
├──────────────────────────┼────────────────────────┼────────────────────────┼──────┼──────────┤
│ Adım 2 (İyileştirilecek… │ %79 Yanıt Süresi ve V… │ Yanıt Süresi ve Verim… │    0 │    0.2ms │
│ Adım 3A (Bozulan Çelişk… │ %82 Bellek ve Kaynak … │ Bellek ve Kaynak Tüke… │    0 │    0.8ms │
│ Adım 3B (TRIZ Çözümü)    │ %77 Önbellekleme ve Ö… │ Paralelleştirme ve As… │    2 │    0.3ms │
└──────────────────────────┴────────────────────────┴────────────────────────┴──────┴──────────┘

Adım 2 (İyileştirilecek Problem):
  Model %79 Yanıt Süresi ve Verim (Hız / Gecikme) dedi (2. güçlü: %5 Kod İnceleme ve Teknik Hakimiyet).
  Sen Yanıt Süresi ve Verim (Hız / Gecikme) dedin (model olasılığı: %79, sıra: 1.) → TAM İSABET → 0 ceza puanı.
  [Refleks süresi: 0.2 ms | Motor: local]

Adım 3A (Bozulan Çelişki):
  Model %82 Bellek ve Kaynak Tüketimi dedi (2. güçlü: %7 Veri Tutarlılığı ve Güncellik).
  Sen Bellek ve Kaynak Tüketimi dedin (model olasılığı: %82, sıra: 1.) → TAM İSABET → 0 ceza puanı.
  [Refleks süresi: 0.8 ms | Motor: local]

Adım 3B (TRIZ Çözümü):
  Model %77 Önbellekleme ve Ön-Hesaplama dedi (2. güçlü: %21 Paralelleştirme ve Asenkron Kuyruk).
  Sen Paralelleştirme ve Asenkron Kuyruk dedin (model olasılığı: %21, sıra: 2.) → 2 ceza puanı.
  [Refleks süresi: 0.3 ms | Motor: local]

------------------------------------------------------------------------------
  Toplam Ceza Puanı : 2
  Yenilik Skoru     : 90 / 100
  Seviye            : Seviye 4 — Refleks Mimarı
  Kazanılan Rozet   : [System 1 Uzmanı]

  [HIZ ÖLÇÜMÜ & SYSTEM 1 vs. SYSTEM 2 LLM KIYASLAMASI]
  Ortalama Karar Süresi : 0.4 ms (System 1 refleks hızı)
  Generative LLM (Sys 2): 5000–11000 ms (ort. ~8000 ms)
  Hız Kazancı           : ~8000.0x daha hızlı (serbest metin üretmeden kalibreli olasılık)
==============================================================================
```

---

## 4. Araştırma Görevi: Fortune 500 + TypeSafe Jev Kullanım Senaryosu (Kaynakçalı)

### 4.1. Fortune 500 Benimsenme Durumu ve Şeffaflık Notu

TypeSafe AI'ın Eylül 2026'da yayımladığı **System 1 karar modeli Jev**, lansmanından kısa süre sonra büyük kurumsal ölçekte benimsenmiştir. Resmî Seri A (*Series AI*) duyurusu, Andreessen Horowitz (a16z) yatırım yazısı ve TechCrunch haberlerine göre:

- **Fortune 500 Kapsamı:** TypeSafe AI, Fortune 500 şirketlerinin yaklaşık **üçte birinin (~%33)** Jev'i kullanmaya başladığını; baş yatırımcı Andreessen Horowitz (a16z) ise Fortune 500 şirketlerinin **%25'inin** Jev'i üretim iş akışlarına (production workflows) entegre ettiğini raporlamıştır.
- **Doğrulama / İsim Gizliliği Notu:** *Tahmin etme, kaynağı olmayanı yazma* kuralı gereği özellikle belirtilmelidir ki; TypeSafe AI ve a16z, rekabet ve müşteri gizliliği gerekçeleriyle **bireysel Fortune 500 şirket isimlerini kamuya açık vaka çalışması olarak paylaşmamıştır**. Bu nedenle doğrulanmamış bir Fortune 500 şirket adı üretilmemiştir.
- **Raporlanan Fortune 500 Kullanım Alanları:** Kamuya açık raporlarda bu kurumların Jev'i özellikle **dolandırıcılık incelemesi (fraud review)**, **yüksek hacimli yönlendirme ve triyaj (routing & triage)**, **veri sınıflandırma (data classification)** ve **politika/güvenlik denetimi (guardrails)** gibi yazılım-içi yüksek hacimli karar düğümlerinde kullandığı belirtilmektedir.

### 4.2. Doğrulanabilir Gerçek Üretim (Production) Örnekleri

Fortune 500 kurumsal benimsenmesine ek olarak, kamuya açık doğrulanabilir teknik raporlarda ve resmî vaka çalışmalarında yer alan somut şirket kullanımları şunlardır:

#### Örnek A: Vercel — Güvenlik Komutu Sınıflandırması (Safety Command Classification)
- **Çözülen Problem:** Otomasyon / ajan iş akışlarında çalıştırılacak komutların güvenli olup olmadığını gerçek zamanlı olarak sınıflandırmak.
- **Neden LLM Yerine Jev Seçildi?**
  - Klasik üretken LLM'ler (OpenAI modelleri) her karar için metin token'ları üretmek zorunda olduğundan gecikme (latency) yüksek kalıyordu.
  - Jev, serbest metin üretmeden yalnızca önceden tanımlı seçenekler üzerinden **kalibreli olasılık ve tip-güvenli karar** döndürdüğü için şema halüsinasyonu riskini ortadan kaldırdı ve **18 kata kadar hız artışı** sağladı.
- **Kaynak:** TechCrunch (18 Eylül 2026) — [A new kind of AI model from a ChatGPT inventor is thrilling developers](https://techcrunch.com/2026/09/18/a-new-kind-of-ai-model-from-a-chatgpt-inventor-is-thrilling-developers/)

#### Örnek B: Jack & Jill (Yetenek Pazaryeri) — Yüksek Hacimli Aday Ön Eleme Hattı
- **Çözülen Problem:** Günlük binlerce aday profilinin ilk aşama (initial screening) değerlendirmesi ve üst aşamaya aktarılacak adayların filtrelenmesi.
- **Neden LLM Yerine Jev Seçildi?**
  - Şirket, ön eleme adımındaki çağrıların tamamını üretken bir LLM'den (**Google Gemini 3.1 Flash Lite**) **TypeSafe Jev**'e taşıdı.
  - Metin üretim yükü kalktığı ve paralel karar değerlendirmesi yapıldığı için:
    - **Maliyet:** **%88 azaldı** (1.000 aday başına $0,755 → $0,092; yıllık tahmini ~$500.000 tasarruf).
    - **Hız:** Medyan eleme süresi yarıya indi (~20,3 saniye → 10,3 saniye).
    - **Doğruluk:** Eşleştirme kalitesi korundu ve hafifçe arttı (%93,9 → %94,6).
- **Kaynak:** TypeSafe AI Resmî Vaka Çalışması — [Jack & Jill Jev Case Study](https://typesafe.ai/blog/jack-jill-jev-case-study)

### 4.3. Genel Değerlendirme: Kurumsal Sistemlerde Neden LLM (System 2) Yerine Jev (System 1)?

| Kriter | Geleneksel LLM (System 2) | TypeSafe Jev (System 1) |
| :--- | :--- | :--- |
| **Çıktı Biçimi** | Serbest metin / otoregresif token akışı | Tip-güvenli karar (`Choice`, `Score`, `Noul`) + kalibreli olasılık |
| **Gecikme (Hız)** | Saniyeler (genellikle 5–11 sn) | Milisaniyeler (~100–500 ms, refleks hızı) |
| **Yapısal Güvenilirlik** | JSON/format bozulması ve halüsinasyon riski | Kapalı seçenek kümesi nedeniyle yapısal halüsinasyon yok |
| **Karar Yönetimi** | Metin çıktısını regex/parser ile ayıklama | Güven eşiğine göre doğrudan kod dallanması (örn. >%95 otomatik, ~%50 insana yönlendir) |

### 4.4. Kaynakça

1. **TypeSafe AI Resmî Duyuru (Series AI & Fortune 500 Benimsenmesi):** [https://typesafe.ai/blog/series-ai](https://typesafe.ai/blog/series-ai)
2. **Andreessen Horowitz (a16z) Yatırım Yazısı:** [https://a16z.com/announcement/investing-in-typesafe-ai/](https://a16z.com/announcement/investing-in-typesafe-ai/)
3. **TechCrunch — Seri A & Fortune 500 Raporu (9 Ekim 2026):** [https://techcrunch.com/2026/10/09/the-maker-of-non-text-ai-model-jev-valued-at-7-5b-just-weeks-after-launch/](https://techcrunch.com/2026/10/09/the-maker-of-non-text-ai-model-jev-valued-at-7-5b-just-weeks-after-launch/)
4. **TechCrunch — Lansman & Vercel 18x Hız Örneği (18 Eylül 2026):** [https://techcrunch.com/2026/09/18/a-new-kind-of-ai-model-from-a-chatgpt-inventor-is-thrilling-developers/](https://techcrunch.com/2026/09/18/a-new-kind-of-ai-model-from-a-chatgpt-inventor-is-thrilling-developers/)
5. **TypeSafe AI Resmî Vaka Çalışması — Jack & Jill:** [https://typesafe.ai/blog/jack-jill-jev-case-study](https://typesafe.ai/blog/jack-jill-jev-case-study)
