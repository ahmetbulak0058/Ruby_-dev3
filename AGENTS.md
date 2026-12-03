# AGENTS.md — Yazılım Mühendisliği için Yenilik Algoritması (Ruby 3.4)

Bu dosya, proje üzerinde çalışan geliştiriciler ve yapay zekâ kodlama ajanları için mimari kuralları, Ruby disiplinini, çalıştırma ve test komutlarını tanımlar. (`CLAUDE.md` bu dosyaya sembolik bağdır.)

## 1. Proje Özeti
- **Hedef:** Altshuller TRIZ Yenilik Algoritması + System 1 Karar Modelleri (TypeSafe Jev / OpenRouter Jev / Gemini Decision API) birleşimini terminalde çalıştıran 4 adımlı Ruby CLI uygulaması (`yenilik.rb`).
- **Ruby Sürümü:** `3.4` (`.ruby-version`).
- **Bağımlılık Kuralı:** Harici gem kullanılmaz; yalnızca Ruby standart kütüphanesi (`net/http`, `uri`, `json`, `minitest`, `stringio`) kullanılır.

## 2. Ruby & Harness Disiplini (Zorunlu Kurallar)
- **Gizli Anahtar Güvenliği:** API anahtarları kesinlikle koda gömülmez. Yalnızca ortam değişkenlerinden `ENV.fetch(...)` ile okunur:
  - `TYPESAFE_API_KEY` (opsiyonel: `TYPESAFE_MODEL`, varsayılan `jev-latest`)
  - `OPENROUTER_API_KEY` (opsiyonel: `OPENROUTER_MODEL`, varsayılan `typesafe/jev-1.14`)
  - `GEMINI_API_KEY` (opsiyonel: `GEMINI_MODEL`, varsayılan `gemini-2.5-flash`)
- **Sessiz `nil` Tuzaklarına Karşı Koruma:** Hash ve iç içe JSON erişimlerinde `dig`, `fetch` ve güvenli gezinme operatörü (`&.`) kullanılır.
- **Symbol vs. String Anahtar Ayrımı:** JSON/API verileri ve seçenek anahtarları tutarlı biçimde `String` anahtarlarla işlenir (`transform_keys(&:to_s)` + `fetch`).
- **İdiyomatik Enumerable Kullanımı:** Sıralama, en iyi aday seçimi ve filtreleme işlemlerinde `sort_by`, `max_by`, `select`, `each_with_object` gibi Ruby blokları tercih edilir.
- **YASAKLAR:** Monkey patching (çekirdek sınıfları veya mevcut sınıfları dışarıdan açıp değiştirme) ve `method_missing` kullanımı kesinlikle yasaktır. Testlerde bağımlılık enjeksiyonu (`http_requester:`, `client:`, `input:`, `output:`) kullanılır.
- **Doğruluk / Kaynak Kuralı:** `README.md` içindeki araştırma notlarında tahmin yapılmaz; yalnızca doğrulanabilir kaynaklar yazılır.

## 3. Çalıştırma Komutları

### İnteraktif CLI (Çevrimdışı / Yerel System 1 Motoru ile)
```bash
ruby yenilik.rb
```

### Canlı Decision API ile Çalıştırma (Örnekler)
**PowerShell:**
```powershell
$env:TYPESAFE_API_KEY="ts_..."
ruby yenilik.rb
```
veya OpenRouter / Gemini ile:
```powershell
$env:OPENROUTER_API_KEY="sk-or-..."
ruby yenilik.rb
```

**Bash / Zsh:**
```bash
TYPESAFE_API_KEY="ts_..." ruby yenilik.rb
```

Çevrimdışı modu zorlamak için:
```bash
ruby yenilik.rb --mode=local
```

## 4. Test Komutları (Ağsız Minitest Suite)

Tüm birim testleri fake/stub yanıtlarla tamamen ağsız çalışır:

**PowerShell:**
```powershell
ruby -Ilib -Itest -e 'Dir.glob(%q[test/*_test.rb]).sort.each { |f| require File.expand_path(f) }'
```

**Bash / Zsh:**
```bash
ruby -Ilib -Itest -e 'Dir.glob("test/*_test.rb").sort.each { |f| require File.expand_path(f) }'
```

Tek bir test dosyasını çalıştırmak için:
```bash
ruby -Ilib test/scorer_test.rb
```

## 5. Dizin Yapısı
- `.ruby-version` — Ruby 3.4 sürüm tanımı
- `yenilik.rb` — CLI giriş noktası
- `lib/yenilik/catalog.rb` — Problem, çelişki, TRIZ çözüm seçenekleri ve `CONTRADICTION_MATRIX`
- `lib/yenilik/decision_client.rb` — `Net::HTTP` + `JSON` tabanlı System 1 API istemcisi ve yerel yedek motor
- `lib/yenilik/scorer.rb` — Karne ceza puanı, skor, seviye ve rozet motoru
- `lib/yenilik/cli.rb` — 4 adımlı paralel terminal akışı
- `test/` — Ağsız Minitest birim ve entegrasyon testleri
- `README.md` — Fortune 500 + TypeSafe Jev kaynakçalı araştırma ve proje dokümantasyonu
