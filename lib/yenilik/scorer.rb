# frozen_string_literal: true

module Yenilik
  StepEvaluation = Data.define(
    :step_title,
    :user_choice,
    :user_label,
    :model_top_choice,
    :model_top_label,
    :model_top_prob,
    :model_second_choice,
    :model_second_label,
    :model_second_prob,
    :user_rank,
    :user_prob,
    :penalty,
    :latency_ms,
    :provider,
    :fallback_reason,
    :fail_closed
  )

  ReportCard = Data.define(
    :evaluations,
    :total_penalty,
    :score,
    :badge,
    :level,
    :avg_latency_ms,
    :llm_speedup_factor,
    :fail_closed_steps
  )

  module Scorer
    MAX_SCORE = 100
    FAIL_CLOSED_CONFIDENCE_THRESHOLD = 0.35
    LLM_BASELINE_MIN_MS = 5000.0
    LLM_BASELINE_MAX_MS = 11_000.0
    LLM_BASELINE_MID_MS = 8000.0
    PENALTY_BY_RANK = {
      1 => 0,
      2 => 2,
      3 => 4
    }.freeze
    DEFAULT_PENALTY = 6

    def self.evaluate_step(step_title:, user_choice:, decision_result:, options:)
      user_choice_key = user_choice.to_s
      ranked = decision_result.probabilities.sort_by { |_key, prob| -prob }
      top_key, top_prob = ranked.fetch(0) { [nil, 0.0] }
      second_key, second_prob = ranked.fetch(1) { [nil, 0.0] }

      user_index = ranked.index { |key, _prob| key == user_choice_key }
      user_rank = user_index ? user_index + 1 : ranked.size
      user_prob = decision_result.probabilities.fetch(user_choice_key, 0.0)
      penalty = PENALTY_BY_RANK.fetch(user_rank, DEFAULT_PENALTY)
      fail_closed = (top_key == "other") || (top_prob < FAIL_CLOSED_CONFIDENCE_THRESHOLD)

      StepEvaluation.new(
        step_title: step_title,
        user_choice: user_choice_key,
        user_label: label_for(options, user_choice_key),
        model_top_choice: top_key,
        model_top_label: label_for(options, top_key),
        model_top_prob: top_prob,
        model_second_choice: second_key,
        model_second_label: second_key ? label_for(options, second_key) : "-",
        model_second_prob: second_prob,
        user_rank: user_rank,
        user_prob: user_prob,
        penalty: penalty,
        latency_ms: decision_result.latency_ms,
        provider: decision_result.provider,
        fallback_reason: decision_result.fallback_reason,
        fail_closed: fail_closed
      )
    end

    def self.build_report_card(evaluations)
      total_penalty = evaluations.sum(&:penalty)
      score = [MAX_SCORE - (total_penalty * 5), 0].max
      avg_latency = evaluations.empty? ? 0.0 : (evaluations.sum(&:latency_ms) / evaluations.size.to_f).round(1)
      effective_ms = [avg_latency, 1.0].max
      llm_speedup = (LLM_BASELINE_MID_MS / effective_ms).round(1)
      fail_closed_steps = evaluations.select(&:fail_closed).map(&:step_title)
      level, badge = rank_for_penalty(total_penalty)

      ReportCard.new(
        evaluations: evaluations,
        total_penalty: total_penalty,
        score: score,
        badge: badge,
        level: level,
        avg_latency_ms: avg_latency,
        llm_speedup_factor: llm_speedup,
        fail_closed_steps: fail_closed_steps
      )
    end

    def self.rank_for_penalty(total_penalty)
      case total_penalty
      when 0
        ["Seviye 5 — Altshuller Ustası", "TRIZ Grandmaster"]
      when 1..2
        ["Seviye 4 — Refleks Mimarı", "System 1 Uzmanı"]
      when 3..6
        ["Seviye 3 — Çelişki Avcısı", "Kıdemli Mühendis"]
      when 7..10
        ["Seviye 2 — Gelişen Yenilikçi", "TRIZ Çırağı"]
      else
        ["Seviye 1 — Keşif Aşaması", "Yenilik Yolcusu"]
      end
    end

    def self.label_for(options, key)
      Catalog.find_option(options, key)&.label || key.to_s
    end
  end
end
