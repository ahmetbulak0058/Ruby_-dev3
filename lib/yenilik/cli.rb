# frozen_string_literal: true

require_relative "catalog"
require_relative "decision_client"
require_relative "scorer"

module Yenilik
  class CLI
    DIVIDER = "=" * 78
    SUB_DIVIDER = "-" * 78

    ANSI = {
      reset: "\e[0m",
      bold: "\e[1m",
      dim: "\e[2m",
      cyan: "\e[36m",
      green: "\e[32m",
      yellow: "\e[33m",
      red: "\e[31m",
      magenta: "\e[35m"
    }.freeze

    def initialize(input: $stdin, output: $stdout, client: DecisionClient.new, color: nil)
      @input = input
      @output = output
      @client = client
      @color = color.nil? ? default_color_enabled? : color
    end

    def run
      print_header
      reports = []
      round_number = 1

      loop do
        @output.puts colorize("  >>> TUR #{round_number} <<<", :bold, :magenta) if round_number > 1
        report = run_single_round
        break if report.nil?

        reports << report
        break unless play_again?

        round_number += 1
        @output.puts
      end

      print_session_summary(reports) if reports.size > 1
      reports.last
    end

    private

    def default_color_enabled?
      return false unless ENV.fetch("NO_COLOR", "").empty?

      @output.respond_to?(:tty?) && @output.tty?
    end

    def colorize(text, *styles)
      return text unless @color

      prefix = styles.map { |s| ANSI.fetch(s, "") }.join
      "#{prefix}#{text}#{ANSI.fetch(:reset)}"
    end

    def run_single_round
      intent = step_1_intent
      return nil if intent.nil?

      improve_choice, improve_decision = run_parallel_step(
        step_number: "ADIM 2 — İyileştirilecek Problemi Seçme",
        prompt_text: "Niyetine göre öncelikle hangi yazılım mühendisliği problemini iyileştirmeliyiz?",
        options: Catalog::IMPROVE_OPTIONS,
        decision_step: :improve,
        state: "Niyet/problem: #{intent}",
        instructions: "Yazılım mühendisliği probleminde öncelikli olarak iyileştirilmesi gereken ana hedefi seç. Uygun seçenek yoksa 'other' seç."
      )

      worsen_choice, worsen_decision = run_parallel_step(
        step_number: "ADIM 3A — Bozulan Problemi (TRIZ Çelişkisini) Seçme",
        prompt_text: "Bu problemi çözerken en çok hangi parametre bozulur / negatif etkilenir?",
        options: Catalog::WORSEN_OPTIONS,
        decision_step: :worsen,
        state: "Niyet: #{intent} | İyileştirilen hedef: #{improve_choice}",
        instructions: "Verilen yazılım mühendisliği problemini iyileştirirken TRIZ çelişkisi olarak en olası bozulan parametreyi seç. Uygun seçenek yoksa 'other' seç."
      )

      solution_choice, solution_decision = run_parallel_step(
        step_number: "ADIM 3B — TRIZ Çözüm Adayını Seçme",
        prompt_text: "Bu çelişkiyi aşmak için hangi TRIZ / yazılım mühendisliği çözüm kalıbı en uygundur?",
        options: Catalog::SOLUTION_OPTIONS,
        decision_step: :solution,
        state: "Niyet: #{intent} | İyileştirilen: #{improve_choice} | Bozulan çelişki: #{worsen_choice}",
        instructions: "İyileştirilen hedef ile bozulan çelişki arasındaki gerilimi çözmek için en uygun TRIZ çözümünü seç. Uygun seçenek yoksa 'other' seç."
      )

      evaluations = [
        Scorer.evaluate_step(
          step_title: "Adım 2 (İyileştirilecek Problem)",
          user_choice: improve_choice,
          decision_result: improve_decision,
          options: Catalog::IMPROVE_OPTIONS
        ),
        Scorer.evaluate_step(
          step_title: "Adım 3A (Bozulan Çelişki)",
          user_choice: worsen_choice,
          decision_result: worsen_decision,
          options: Catalog::WORSEN_OPTIONS
        ),
        Scorer.evaluate_step(
          step_title: "Adım 3B (TRIZ Çözümü)",
          user_choice: solution_choice,
          decision_result: solution_decision,
          options: Catalog::SOLUTION_OPTIONS
        )
      ]

      report = Scorer.build_report_card(evaluations)
      print_report_card(intent: intent, report: report)
      report
    end

    def print_header
      @output.puts colorize(DIVIDER, :cyan)
      @output.puts colorize("  YAZILIM MÜHENDİSLİĞİ İÇİN YENİLİK ALGORİTMASI (TRIZ + System 1)", :bold, :cyan)
      @output.puts "  Karar Motoru: #{colorize(@client.provider_label, :yellow)}"
      @output.puts colorize(DIVIDER, :cyan)
      @output.puts
    end

    def step_1_intent
      @output.puts colorize("[ADIM 1 — Niyet / Problem Girişi]", :bold, :cyan)
      @output.puts "Yaşadığın yazılım mühendisliği problemini veya niyetini tek cümleyle yaz."
      @output.puts colorize('Örnek: "AI ile günde 10.000 satır kod üretiyoruz, code review darboğaz oldu."', :dim)
      @output.puts

      loop do
        @output.print "Niyetin > "
        @output.flush
        line = @input.gets
        return nil if line.nil?

        text = line.strip
        return text unless text.empty?

        @output.puts colorize("Lütfen boş bırakmadan kısa bir problem veya niyet yaz.", :yellow)
      end
    end

    def run_parallel_step(step_number:, prompt_text:, options:, decision_step:, state:, instructions:)
      @output.puts
      @output.puts colorize(SUB_DIVIDER, :dim)
      @output.puts colorize("[#{step_number}]", :bold, :cyan)
      @output.puts prompt_text
      @output.puts colorize("(Karar modeli paralelde kalibreli olasılıklarını hesaplıyor — sonuçlar Adım 4'te açılacak.)", :dim)
      @output.puts

      # Karar modelini kullanıcı düşünürken PARALELDE başlat
      model_thread = Thread.new do
        @client.decide(
          step: decision_step,
          state: state,
          instructions: instructions,
          options: options
        )
      end

      options.each_with_index do |opt, idx|
        @output.puts "  #{colorize("#{idx + 1})", :bold, :cyan)} #{opt.label}"
        @output.puts "     #{colorize("#{opt.description} [#{opt.triz_hint}]", :dim)}"
      end
      @output.puts

      chosen_key = prompt_option(options)
      decision_result = model_thread.value
      [chosen_key, decision_result]
    end

    def prompt_option(options)
      loop do
        @output.print "Seçimin (1-#{options.size}) > "
        @output.flush
        raw = @input.gets
        return options.last.key if raw.nil?

        num = raw.strip.to_i
        if num.between?(1, options.size)
          chosen = options.fetch(num - 1)
          @output.puts colorize("→ Seçimin kaydedildi: #{chosen.label}", :green)
          return chosen.key
        end

        @output.puts colorize("Geçersiz seçim. Lütfen 1 ile #{options.size} arasında bir sayı gir.", :red)
      end
    end

    def print_report_card(intent:, report:)
      @output.puts
      @output.puts colorize(DIVIDER, :cyan)
      @output.puts colorize("  ADIM 4 — OYUNLAŞTIRMA VE TRIZ KARAR KARNESİ", :bold, :cyan)
      @output.puts colorize(DIVIDER, :cyan)
      @output.puts "Niyet: \"#{intent}\""
      @output.puts

      print_summary_table(report.evaluations)
      @output.puts

      report.evaluations.each do |ev|
        top_pct = (ev.model_top_prob * 100).round
        sec_pct = (ev.model_second_prob * 100).round
        user_pct = (ev.user_prob * 100).round

        verdict =
          if ev.penalty.zero?
            colorize("TAM İSABET → 0 ceza puanı", :bold, :green)
          elsif ev.penalty <= 2
            colorize("#{ev.penalty} ceza puanı", :bold, :yellow)
          else
            colorize("#{ev.penalty} ceza puanı", :bold, :red)
          end

        @output.puts colorize("#{ev.step_title}:", :bold)
        @output.puts "  Model %#{top_pct} #{ev.model_top_label} dedi (2. güçlü: %#{sec_pct} #{ev.model_second_label})."
        @output.puts "  Sen #{ev.user_label} dedin (model olasılığı: %#{user_pct}, sıra: #{ev.user_rank}.) → #{verdict}."
        @output.puts colorize("  [Refleks süresi: #{ev.latency_ms} ms | Motor: #{ev.provider}]", :dim)

        if ev.fail_closed
          @output.puts colorize(
            "  [FAIL-CLOSED UYARISI] Sabit seçenek kümesinde yüksek güvenli eşleşme yok (other/none veya <%#{(Scorer::FAIL_CLOSED_CONFIDENCE_THRESHOLD * 100).round} güven) → Otomatik karar yerine insan incelemesi önerilir.",
            :bold,
            :red
          )
        end

        @output.puts colorize("  [Yedek Motor Notu: #{ev.fallback_reason}]", :yellow) if ev.fallback_reason
        @output.puts
      end

      @output.puts colorize(SUB_DIVIDER, :dim)
      @output.puts "  Toplam Ceza Puanı : #{report.total_penalty}"
      @output.puts "  Yenilik Skoru     : #{colorize("#{report.score} / #{Scorer::MAX_SCORE}", :bold, score_color(report.score))}"
      @output.puts "  Seviye            : #{colorize(report.level, :bold, :cyan)}"
      @output.puts "  Kazanılan Rozet   : #{colorize("[#{report.badge}]", :bold, :magenta)}"
      @output.puts
      @output.puts colorize("  [HIZ ÖLÇÜMÜ & SYSTEM 1 vs. SYSTEM 2 LLM KIYASLAMASI]", :bold, :cyan)
      @output.puts "  Ortalama Karar Süresi : #{report.avg_latency_ms} ms (System 1 refleks hızı)"
      @output.puts "  Generative LLM (Sys 2): #{Scorer::LLM_BASELINE_MIN_MS.to_i}–#{Scorer::LLM_BASELINE_MAX_MS.to_i} ms (ort. ~#{Scorer::LLM_BASELINE_MID_MS.to_i} ms)"
      @output.puts "  Hız Kazancı           : #{colorize("~#{report.llm_speedup_factor}x daha hızlı", :bold, :green)} (serbest metin üretmeden kalibreli olasılık)"

      unless report.fail_closed_steps.empty?
        @output.puts colorize(
          "  Fail-Closed Tetiklenen Adımlar: #{report.fail_closed_steps.join(", ")}",
          :bold,
          :red
        )
      end

      @output.puts colorize(DIVIDER, :cyan)
    end

    def print_summary_table(evaluations)
      top_border = "┌──────────────────────────┬────────────────────────┬────────────────────────┬──────┬──────────┐"
      mid_border = "├──────────────────────────┼────────────────────────┼────────────────────────┼──────┼──────────┤"
      bot_border = "└──────────────────────────┴────────────────────────┴────────────────────────┴──────┴──────────┘"

      @output.puts colorize(top_border, :dim)
      @output.puts format(
        "│ %-24s │ %-22s │ %-22s │ %4s │ %8s │",
        "Adım", "Model 1. (%)", "Senin Seçimin", "Ceza", "Süre"
      )
      @output.puts colorize(mid_border, :dim)

      evaluations.each do |ev|
        model_cell = truncate("%#{(ev.model_top_prob * 100).round} #{ev.model_top_label}", 22)
        user_cell = truncate(ev.user_label, 22)
        step_cell = truncate(ev.step_title, 24)
        latency_cell = "#{ev.latency_ms}ms"

        @output.puts format(
          "│ %-24s │ %-22s │ %-22s │ %4d │ %8s │",
          step_cell, model_cell, user_cell, ev.penalty, latency_cell
        )
      end

      @output.puts colorize(bot_border, :dim)
    end

    def play_again?
      @output.print "\nYeni bir senaryo ile bir tur daha oynamak ister misin? (e/h) > "
      @output.flush
      answer = @input.gets
      return false if answer.nil?

      %w[e evet y yes].include?(answer.strip.downcase)
    end

    def print_session_summary(reports)
      avg_score = (reports.sum(&:score) / reports.size.to_f).round(1)
      best_score = reports.map(&:score).max
      total_penalties = reports.sum(&:total_penalty)

      @output.puts
      @output.puts colorize(DIVIDER, :magenta)
      @output.puts colorize("  ÇOKLU TUR OTURUM ÖZETİ (#{reports.size} Tur Tamamlandı)", :bold, :magenta)
      @output.puts "  Ortalama Yenilik Skoru : #{avg_score} / #{Scorer::MAX_SCORE}"
      @output.puts "  En İyi Tur Skoru       : #{best_score} / #{Scorer::MAX_SCORE}"
      @output.puts "  Toplam Ceza Puanı      : #{total_penalties}"
      @output.puts colorize(DIVIDER, :magenta)
    end

    def score_color(score)
      return :green if score >= 90
      return :yellow if score >= 70

      :red
    end

    def truncate(text, max_len)
      return text if text.length <= max_len

      "#{text[0, max_len - 1]}…"
    end
  end
end
