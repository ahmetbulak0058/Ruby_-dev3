# frozen_string_literal: true

require "net/http"
require "uri"
require "json"

module Yenilik
  DecisionResult = Data.define(
    :step,
    :provider,
    :model,
    :choice,
    :probabilities,
    :confidence,
    :latency_ms,
    :fallback_reason
  )

  class DecisionClient
    TYPESAFE_URL = "https://api.typesafe.ai/v1/systemone"
    OPENROUTER_URL = "https://openrouter.ai/api/alpha/decisions"
    GEMINI_BASE_URL = "https://generativelanguage.googleapis.com/v1beta/models"

    attr_reader :provider, :model

    def initialize(env: ENV, mode: nil, timeout: 10, http_requester: nil)
      @env = env
      @timeout = timeout
      @http_requester = http_requester || method(:default_post_json)
      @provider, @model = resolve_provider(mode)
    end

    def decide(step:, state:, instructions:, options:)
      started = Process.clock_gettime(Process::CLOCK_MONOTONIC)

      raw_probs =
        case @provider
        when :typesafe
          call_typesafe_api(step: step, state: state, instructions: instructions, options: options)
        when :openrouter
          call_openrouter_api(step: step, state: state, instructions: instructions, options: options)
        when :gemini
          call_gemini_api(state: state, instructions: instructions, options: options)
        else
          local_calibrated_probabilities(step: step, state: state, options: options)
        end

      build_result(
        step: step,
        provider: @provider,
        model: @model,
        probabilities: raw_probs,
        options: options,
        started: started,
        fallback_reason: nil
      )
    rescue StandardError => e
      fallback_probs = local_calibrated_probabilities(step: step, state: state, options: options)
      build_result(
        step: step,
        provider: :local_fallback,
        model: "triz-system1-local",
        probabilities: fallback_probs,
        options: options,
        started: started,
        fallback_reason: "#{@provider} API hatası (#{e.class}: #{e.message})"
      )
    end

    def provider_label
      case @provider
      when :typesafe then "TypeSafe Jev API (#{@model})"
      when :openrouter then "OpenRouter Jev Decisions API (#{@model})"
      when :gemini then "Gemini Decision API (#{@model})"
      else "Yerel System 1 Kalibreli Karar Motoru (Çevrimdışı Mod)"
      end
    end

    private

    def resolve_provider(mode)
      forced = mode&.to_s&.downcase
      return [:local, "triz-system1-local"] if forced == "local" || forced == "offline"

      if (forced.nil? || forced == "typesafe") && present?(@env.fetch("TYPESAFE_API_KEY", nil))
        return [:typesafe, @env.fetch("TYPESAFE_MODEL", "jev-latest")]
      end

      if (forced.nil? || forced == "openrouter") && present?(@env.fetch("OPENROUTER_API_KEY", nil))
        return [:openrouter, @env.fetch("OPENROUTER_MODEL", "typesafe/jev-1.14")]
      end

      if (forced.nil? || forced == "gemini") && present?(@env.fetch("GEMINI_API_KEY", nil))
        return [:gemini, @env.fetch("GEMINI_MODEL", "gemini-2.5-flash")]
      end

      [:local, "triz-system1-local"]
    end

    def present?(value)
      !value.nil? && !value.strip.empty?
    end

    def call_typesafe_api(step:, state:, instructions:, options:)
      payload = {
        model: @model,
        state: state,
        questions: {
          step.to_s => {
            type: "choice",
            instructions: instructions,
            criteria: Catalog.criteria_hash(options)
          }
        }
      }

      headers = {
        "Authorization" => "Bearer #{@env.fetch("TYPESAFE_API_KEY")}",
        "Content-Type" => "application/json"
      }

      body = @http_requester.call(TYPESAFE_URL, payload, headers)
      extract_choice_probabilities(body, step.to_s)
    end

    def call_openrouter_api(step:, state:, instructions:, options:)
      payload = {
        model: @model,
        state: state,
        questions: {
          step.to_s => {
            type: "choice",
            instructions: instructions,
            criteria: Catalog.criteria_hash(options)
          }
        }
      }

      headers = {
        "Authorization" => "Bearer #{@env.fetch("OPENROUTER_API_KEY")}",
        "Content-Type" => "application/json",
        "X-Title" => "Ruby TRIZ Yenilik Algoritmasi"
      }

      body = @http_requester.call(OPENROUTER_URL, payload, headers)
      extract_choice_probabilities(body, step.to_s)
    end

    def call_gemini_api(state:, instructions:, options:)
      api_key = @env.fetch("GEMINI_API_KEY")
      url = "#{GEMINI_BASE_URL}/#{@model}:generateContent?key=#{URI.encode_www_form_component(api_key)}"
      keys = options.map(&:key)
      criteria_text = options.map { |o| "- #{o.key}: #{o.label} (#{o.description})" }.join("\n")

      prompt = <<~PROMPT
        Sen bir System 1 Karar Modelisin. Serbest metin üretme.
        Aşağıdaki yazılım mühendisliği durumu ve talimat için verilen seçeneklerin her birine toplamı 1.0 olacak şekilde kalibreli olasılık (0.0 ile 1.0 arası sayı) ata.
        Talimat: #{instructions}
        Durum: #{state}
        Seçenekler:
        #{criteria_text}
        Yalnızca {"probabilities": { "#{keys.first}": 0.0, ... }} biçiminde geçerli JSON döndür.
      PROMPT

      payload = {
        contents: [{ parts: [{ text: prompt }] }],
        generationConfig: {
          temperature: 0.1,
          responseMimeType: "application/json"
        }
      }

      body = @http_requester.call(url, payload, { "Content-Type" => "application/json" })
      text = body.dig("candidates", 0, "content", "parts", 0, "text")
      raise "Gemini yanıtında JSON metni bulunamadı" unless text

      parsed = JSON.parse(text)
      probs = parsed.fetch("probabilities", parsed)
      raise "Gemini olasılık haritası döndürmedi" unless probs.is_a?(Hash)

      probs
    end

    def default_post_json(url_string, payload, headers)
      uri = URI.parse(url_string)
      http = Net::HTTP.new(uri.host, uri.port)
      http.use_ssl = (uri.scheme == "https")
      http.open_timeout = @timeout
      http.read_timeout = @timeout

      request = Net::HTTP::Post.new(uri.request_uri, headers)
      request.body = JSON.generate(payload)

      response = http.request(request)
      unless response.is_a?(Net::HTTPSuccess)
        raise "HTTP #{response.code}: #{response.body.to_s[0, 200]}"
      end

      JSON.parse(response.body)
    end

    def extract_choice_probabilities(body, question_key)
      answer = body.dig("answers", question_key) ||
               body.dig("decisions", question_key) ||
               body.dig("results", question_key)
      probs = answer.is_a?(Hash) ? (answer.fetch("probabilities", nil) || answer.fetch("scores", nil)) : nil
      raise "API yanıtında probabilities alanı bulunamadı" unless probs.is_a?(Hash) && !probs.empty?

      probs
    end

    def build_result(step:, provider:, model:, probabilities:, options:, started:, fallback_reason:)
      normalized = normalize_probabilities(probabilities, options)
      top_choice, top_prob = normalized.max_by { |_key, prob| prob }
      elapsed_ms = ((Process.clock_gettime(Process::CLOCK_MONOTONIC) - started) * 1000.0).round(1)

      DecisionResult.new(
        step: step,
        provider: provider,
        model: model,
        choice: top_choice,
        probabilities: normalized,
        confidence: top_prob,
        latency_ms: elapsed_ms,
        fallback_reason: fallback_reason
      )
    end

    def normalize_probabilities(raw_probs, options)
      string_keyed = raw_probs.transform_keys(&:to_s)
      allowed_keys = options.map(&:key)
      filtered = allowed_keys.each_with_object({}) do |key, acc|
        val = string_keyed.fetch(key, 0.0)
        acc[key] = [val.to_f, 0.0].max
      end

      total = filtered.values.sum
      if total <= 0.0
        uniform = 1.0 / allowed_keys.size
        filtered = allowed_keys.to_h { |k| [k, uniform] }
      else
        filtered = filtered.transform_values { |v| v / total }
      end

      filtered.sort_by { |_k, v| -v }.to_h
    end

    # Çevrimdışı / yedek System 1 karar motoru:
    # Metin sinyalleri + TRIZ çelişki matrisi ağırlıkları ile softmax kalibreli olasılık üretir.
    # Hiçbir yazılım mühendisliği sinyali eşleşmezse fail-closed olarak "other" seçeneğini öne çıkarır.
    def local_calibrated_probabilities(step:, state:, options:)
      text = normalize_turkish(state.to_s)
      logits = options.to_h { |opt| [opt.key, 0.15] }
      logits["other"] = -0.35 if logits.key?("other")

      matched_signals = 0
      case step.to_sym
      when :improve
        matched_signals += apply_keyword_weights(logits, text, IMPROVE_SIGNALS)
      when :worsen
        matched_signals += apply_keyword_weights(logits, text, WORSEN_SIGNALS)
        matched_signals += apply_context_priors(logits, text, IMPROVE_TO_WORSEN_PRIORS)
      when :solution
        matched_signals += apply_keyword_weights(logits, text, SOLUTION_SIGNALS)
        matched_signals += apply_context_priors(logits, text, CONTRADICTION_TO_SOLUTION_PRIORS)
      end

      if matched_signals.zero? && logits.key?("other")
        logits["other"] = 2.6
      end

      softmax(logits, temperature: 0.85)
    end

    def apply_keyword_weights(logits, text, signal_map)
      hits = 0
      signal_map.each do |key, rules|
        next unless logits.key?(key)

        rules.each do |pattern, weight|
          next unless text.match?(pattern)

          logits[key] += weight
          hits += 1
        end
      end
      hits
    end

    def apply_context_priors(logits, text, priors_map)
      hits = 0
      priors_map.each do |trigger, boosts|
        next unless text.include?(trigger)

        boosts.each do |key, weight|
          next unless logits.key?(key)

          logits[key] += weight
          hits += 1
        end
      end
      hits
    end

    def softmax(logits, temperature: 1.0)
      scaled = logits.transform_values { |v| v / temperature }
      max_v = scaled.values.max
      exps = scaled.transform_values { |v| Math.exp(v - max_v) }
      sum = exps.values.sum
      exps.transform_values { |v| v / sum }
    end

    def normalize_turkish(str)
      str
        .downcase
        .tr("çğıöşüİ", "cgiosui")
    end

    IMPROVE_SIGNALS = {
      "latency_throughput" => [
        [/yavas|gecikme|latency|hiz|slow|performans|sure|bekliyor|saniye|ms\b/, 2.4],
        [/sorgu|veritabani|db|api|sayfa acilmiyor|render/, 1.1]
      ],
      "code_review_quality" => [
        [/review|inceleme|satir kod|ai ile|llm|hakimiyet|bug|hata orani|pr\b|pull request/, 2.6],
        [/kalite|test|teknik borc|bakim/, 1.2]
      ],
      "scalability_concurrency" => [
        [/olcek|trafik|binlerce kullanici|eszamanli|concurren|yuk altinda|darbogaz|kilit|lock|queue/, 2.2],
        [/sunucu|pod|worker|kapasite/, 1.1]
      ],
      "modularity_coupling" => [
        [/tekrar|kutuphane|bagimlilik|modul|spagetti|coupling|mimari|monolit/, 2.4],
        [/refactor|soyutlama|degisiklik/, 1.1]
      ],
      "reliability_observability" => [
        [/cokuyor|crash|kesinti|downtime|izle|log|alert|guvenilir|500|timeout/, 2.4],
        [/uretim|prod|hata ayikla/, 1.0]
      ]
    }.freeze

    WORSEN_SIGNALS = {
      "memory_resource" => [
        [/bellek|ram|cpu|maliyet|donanim|cache|onbellek|yavas|hiz/, 1.5]
      ],
      "complexity_maintainability" => [
        [/karmasik|bakim|paralel|dagitik|mikroservis|soyutlama|mimari/, 1.6]
      ],
      "consistency_freshness" => [
        [/tutarli|guncel|bayat|stale|cache|onbellek|asenkron|kuyruk|veri/, 1.5]
      ],
      "delivery_velocity" => [
        [/review|inceleme|ai|teslimat|surec|onay|hizli uret|darbogaz/, 1.8]
      ],
      "external_dependency" => [
        [/kutuphane|dis|bagimlilik|vendor|api|servis|paket|gem/, 2.0]
      ]
    }.freeze

    IMPROVE_TO_WORSEN_PRIORS = {
      "latency_throughput" => { "memory_resource" => 1.5, "consistency_freshness" => 0.9, "complexity_maintainability" => 0.7 },
      "code_review_quality" => { "delivery_velocity" => 1.7, "complexity_maintainability" => 1.0 },
      "scalability_concurrency" => { "complexity_maintainability" => 1.5, "consistency_freshness" => 1.0, "memory_resource" => 0.8 },
      "modularity_coupling" => { "external_dependency" => 1.5, "complexity_maintainability" => 1.1, "delivery_velocity" => 0.6 },
      "reliability_observability" => { "memory_resource" => 1.0, "complexity_maintainability" => 1.2, "delivery_velocity" => 0.7 }
    }.freeze

    SOLUTION_SIGNALS = {
      "caching_precomputation" => [
        [/yavas|gecikme|latency|sorgu|okuma|tekrarli|hiz/, 1.6]
      ],
      "parallelism_async_queue" => [
        [/trafik|yuk|eszamanli|toplu|batch|kuyruk|arka plan|olcek|yavas/, 1.4]
      ],
      "tiered_verification_triage" => [
        [/review|inceleme|ai|satir kod|pr\b|darbogaz|filtre|triyaj|risk|teslimat/, 2.2]
      ],
      "abstraction_decoupling" => [
        [/bagimlilik|kutuphane|karmasik|tekrar|modul|monolit|coupling/, 2.0]
      ],
      "circuit_breaker_observability" => [
        [/cokuyor|crash|kesinti|timeout|500|izle|log|guvenilir|servis/, 2.1]
      ]
    }.freeze

    CONTRADICTION_TO_SOLUTION_PRIORS = {
      "latency_throughput" => { "caching_precomputation" => 1.8, "parallelism_async_queue" => 1.1 },
      "memory_resource" => { "caching_precomputation" => 0.9, "parallelism_async_queue" => 0.7 },
      "code_review_quality" => { "tiered_verification_triage" => 2.2, "abstraction_decoupling" => 0.8 },
      "delivery_velocity" => { "tiered_verification_triage" => 1.4, "parallelism_async_queue" => 0.7 },
      "scalability_concurrency" => { "parallelism_async_queue" => 1.9, "caching_precomputation" => 0.9 },
      "consistency_freshness" => { "caching_precomputation" => 0.7, "circuit_breaker_observability" => 0.8, "abstraction_decoupling" => 0.9 },
      "modularity_coupling" => { "abstraction_decoupling" => 2.0, "tiered_verification_triage" => 0.5 },
      "external_dependency" => { "abstraction_decoupling" => 1.5, "circuit_breaker_observability" => 1.1 },
      "reliability_observability" => { "circuit_breaker_observability" => 2.1, "tiered_verification_triage" => 0.8 }
    }.freeze
  end
end
