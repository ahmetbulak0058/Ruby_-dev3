# frozen_string_literal: true

require_relative "test_helper"

class CLITest < Minitest::Test
  class StubClient
    def provider_label
      "Stub System 1 Karar Modeli"
    end

    def decide(step:, state:, instructions:, options:)
      _ = [state, instructions, options]
      probs =
        case step
        when :improve
          { "latency_throughput" => 0.85, "scalability_concurrency" => 0.15 }
        when :worsen
          { "memory_resource" => 0.75, "consistency_freshness" => 0.25 }
        else
          { "caching_precomputation" => 0.80, "parallelism_async_queue" => 0.15, "other" => 0.05 }
        end

      sorted = probs.sort_by { |_k, v| -v }.to_h
      top_k, top_v = sorted.max_by { |_k, v| v }

      Yenilik::DecisionResult.new(
        step: step,
        provider: :stub,
        model: "jev-stub",
        choice: top_k,
        probabilities: sorted,
        confidence: top_v,
        latency_ms: 95.0,
        fallback_reason: nil
      )
    end
  end

  def test_full_four_step_cli_flow_renders_report_card
    input = StringIO.new("Uygulamam cok yavas\n1\n1\n2\nh\n")
    output = StringIO.new

    cli = Yenilik::CLI.new(input: input, output: output, client: StubClient.new, color: false)
    report = cli.run

    refute_nil report
    assert_equal 2, report.total_penalty
    assert_equal 90, report.score
    assert_equal "System 1 Uzmanı", report.badge

    rendered = output.string
    assert_includes rendered, "ADIM 1 — Niyet / Problem Girişi"
    assert_includes rendered, "ADIM 2 — İyileştirilecek Problemi Seçme"
    assert_includes rendered, "ADIM 3A — Bozulan Problemi (TRIZ Çelişkisini) Seçme"
    assert_includes rendered, "ADIM 3B — TRIZ Çözüm Adayını Seçme"
    assert_includes rendered, "ADIM 4 — OYUNLAŞTIRMA VE TRIZ KARAR KARNESİ"
    assert_includes rendered, "Model %80 Önbellekleme ve Ön-Hesaplama dedi (2. güçlü: %15 Paralelleştirme ve Asenkron Kuyruk)."
    assert_includes rendered, "2 ceza puanı"
    assert_includes rendered, "SYSTEM 1 vs. SYSTEM 2 LLM KIYASLAMASI"
    assert_includes rendered, "┌──────────────────────────"
  end

  def test_multi_round_session_and_fail_closed_warning
    input = StringIO.new("Ofiste kahve makinesi bozuldu\n6\n6\n6\ne\nUygulamam cok yavas\n1\n1\n1\nh\n")
    output = StringIO.new

    client = Yenilik::DecisionClient.new(env: {}, mode: "local")
    cli = Yenilik::CLI.new(input: input, output: output, client: client, color: false)
    last_report = cli.run

    refute_nil last_report
    rendered = output.string
    assert_includes rendered, "FAIL-CLOSED UYARISI"
    assert_includes rendered, ">>> TUR 2 <<<"
    assert_includes rendered, "ÇOKLU TUR OTURUM ÖZETİ (2 Tur Tamamlandı)"
  end
end
