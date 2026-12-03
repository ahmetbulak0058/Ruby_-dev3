# frozen_string_literal: true

module Yenilik
  Option = Data.define(:key, :label, :description, :triz_hint)

  module Catalog
    IMPROVE_OPTIONS = [
      Option.new(
        key: "latency_throughput",
        label: "Yanıt Süresi ve Verim (Hız / Gecikme)",
        description: "Uygulamanın yavaş çalışması, yüksek yanıt süresi (latency) veya düşük işlem hacmi.",
        triz_hint: "Hız parametresi"
      ),
      Option.new(
        key: "code_review_quality",
        label: "Kod İnceleme ve Teknik Hakimiyet",
        description: "Yüksek hacimli kod veya AI üretimi sonrası code review darboğazı, hata oranı ve bakım zorluğu.",
        triz_hint: "Doğruluk ve kontrol parametresi"
      ),
      Option.new(
        key: "scalability_concurrency",
        label: "Ölçeklenebilirlik ve Eşzamanlılık",
        description: "Artan trafik veya eşzamanlı yük altında sistemin tıkanması ve kaynak kilitlenmesi.",
        triz_hint: "Kapasite ve hacim parametresi"
      ),
      Option.new(
        key: "modularity_coupling",
        label: "Modülerlik ve Bağımlılık Yönetimi",
        description: "Kod tekrarı, sıkı bağlılık (tight coupling) veya kontrolsüz kütüphane bağımlılıkları.",
        triz_hint: "Yapısal uyarlanabilirlik parametresi"
      ),
      Option.new(
        key: "reliability_observability",
        label: "Güvenilirlik ve Gözlemlenebilirlik",
        description: "Üretim ortamında beklenmedik çökmeler, izlenemeyen hatalar ve kırılgan servisler.",
        triz_hint: "Güvenilirlik parametresi"
      ),
      Option.new(
        key: "other",
        label: "Diğer / Hiçbiri (Other/None)",
        description: "Yukarıdaki kategorilerin dışında kalan özel bir yazılım mühendisliği problemi.",
        triz_hint: "Özel kapsam"
      )
    ].freeze

    WORSEN_OPTIONS = [
      Option.new(
        key: "memory_resource",
        label: "Bellek ve Kaynak Tüketimi",
        description: "Hız veya verim artarken RAM, CPU ya da altyapı maliyetinin yükselmesi.",
        triz_hint: "Kaynak/ağırlık artışı"
      ),
      Option.new(
        key: "complexity_maintainability",
        label: "Mimari Karmaşıklık ve Bakım Yükü",
        description: "Kod tabanının karmaşıklaşması, hata ayıklama ve ekip içi hakimiyetin zorlaşması.",
        triz_hint: "Karmaşıklık artışı"
      ),
      Option.new(
        key: "consistency_freshness",
        label: "Veri Tutarlılığı ve Güncellik",
        description: "Önbellek veya asenkron akış nedeniyle bayat veri (stale data) ya da tutarsızlık oluşması.",
        triz_hint: "Doğruluk/tutarlılık kaybı"
      ),
      Option.new(
        key: "delivery_velocity",
        label: "Geliştirme ve Teslimat Hızı",
        description: "Ek denetimler, manuel incelemeler veya katı süreçler yüzünden teslimatın yavaşlaması.",
        triz_hint: "Zaman kaybı"
      ),
      Option.new(
        key: "external_dependency",
        label: "Dışa Bağımlılık ve Operasyonel Risk",
        description: "Yeni kütüphane, servis veya dış araç ekleyince kırılganlık ve bağımlılık riskinin artması.",
        triz_hint: "Dış zararlı etkenler"
      ),
      Option.new(
        key: "other",
        label: "Diğer / Hiçbiri (Other/None)",
        description: "Yukarıdakiler dışında farklı bir yan etki veya mühendislik çelişkisi.",
        triz_hint: "Özel çelişki"
      )
    ].freeze

    SOLUTION_OPTIONS = [
      Option.new(
        key: "caching_precomputation",
        label: "Önbellekleme ve Ön-Hesaplama",
        description: "Sık erişilen veriyi veya pahalı hesaplamaları önbelleğe alıp refleks hızında sunma.",
        triz_hint: "TRIZ #10 Önceden Yapma / #15 Dinamiklik"
      ),
      Option.new(
        key: "parallelism_async_queue",
        label: "Paralelleştirme ve Asenkron Kuyruk",
        description: "Ağır işleri bölüp eşzamanlı işçilere veya arka plan kuyruklarına aktarma.",
        triz_hint: "TRIZ #1 Bölümleme / #21 Hızla Geçme"
      ),
      Option.new(
        key: "tiered_verification_triage",
        label: "Kademeli Doğrulama ve Otomatik Triyaj",
        description: "System 1 hızlı filtreleme ile düşük riskli işleri otomatik geçirip kritik işleri insana/System 2'ye yönlendirme.",
        triz_hint: "TRIZ #3 Yerel Kalite / #24 Aracı Kullanma"
      ),
      Option.new(
        key: "abstraction_decoupling",
        label: "Soyutlama ve Gevşek Bağlılık (Decoupling)",
        description: "Net arayüzler ve modül sınırlarıyla çelişen bileşenleri birbirinden izole etme.",
        triz_hint: "TRIZ #2 Ayırma / #17 Başka Boyuta Geçme"
      ),
      Option.new(
        key: "circuit_breaker_observability",
        label: "Devre Kesici ve Geri Bildirim Döngüsü",
        description: "Hata izolasyonu, zaman aşımı koruması ve gerçek zamanlı gözlemlenebilirlik kurma.",
        triz_hint: "TRIZ #11 Önceden Yastıklama / #23 Geri Besleme"
      ),
      Option.new(
        key: "other",
        label: "Diğer / Hiçbiri (Other/None)",
        description: "Yukarıdaki TRIZ yazılım kalıpları dışında özel bir çözüm yaklaşımı.",
        triz_hint: "Özel çözüm"
      )
    ].freeze

    CONTRADICTION_MATRIX = {
      ["latency_throughput", "memory_resource"] => {
        recommended: ["caching_precomputation", "parallelism_async_queue"],
        triz_principle: "TRIZ #10 (Önceden Yapma) & #1 (Bölümleme)"
      },
      ["latency_throughput", "consistency_freshness"] => {
        recommended: ["caching_precomputation", "circuit_breaker_observability"],
        triz_principle: "TRIZ #15 (Dinamiklik) & #23 (Geri Besleme)"
      },
      ["code_review_quality", "delivery_velocity"] => {
        recommended: ["tiered_verification_triage", "abstraction_decoupling"],
        triz_principle: "TRIZ #3 (Yerel Kalite) & #24 (Aracı Kullanma)"
      },
      ["code_review_quality", "complexity_maintainability"] => {
        recommended: ["tiered_verification_triage", "abstraction_decoupling"],
        triz_principle: "TRIZ #2 (Ayırma) & #3 (Yerel Kalite)"
      },
      ["scalability_concurrency", "complexity_maintainability"] => {
        recommended: ["parallelism_async_queue", "abstraction_decoupling"],
        triz_principle: "TRIZ #1 (Bölümleme) & #21 (Hızla Geçme)"
      },
      ["scalability_concurrency", "consistency_freshness"] => {
        recommended: ["parallelism_async_queue", "circuit_breaker_observability"],
        triz_principle: "TRIZ #1 (Bölümleme) & #23 (Geri Besleme)"
      },
      ["modularity_coupling", "external_dependency"] => {
        recommended: ["abstraction_decoupling", "circuit_breaker_observability"],
        triz_principle: "TRIZ #2 (Ayırma) & #17 (Başka Boyuta Geçme)"
      },
      ["reliability_observability", "complexity_maintainability"] => {
        recommended: ["circuit_breaker_observability", "tiered_verification_triage"],
        triz_principle: "TRIZ #11 (Önceden Yastıklama) & #23 (Geri Besleme)"
      }
    }.freeze

    def self.find_option(options, key)
      key_str = key.to_s
      options.find { |opt| opt.key == key_str }
    end

    def self.strong_options(options)
      options.select { |opt| opt.key != "other" }
    end

    def self.contradiction_entry(improve_key, worsen_key)
      CONTRADICTION_MATRIX.fetch([improve_key.to_s, worsen_key.to_s], nil)
    end

    def self.criteria_hash(options)
      options.each_with_object({}) do |opt, acc|
        acc[opt.key] = "#{opt.label}: #{opt.description}"
      end
    end
  end
end
