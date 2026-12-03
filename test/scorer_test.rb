# frozen_string_literal: true

require_relative "test_helper"

class ScorerTest < Minitest::Test
  def build_fake_decision(probabilities, latency_ms: 120.0)
    sorted = probabilities.sort_by { |_k, v| -v }.to_h
    top_choice, top_prob = sorted.max_by { |_k, v| v }

    Yenilik::DecisionResult.new(
      step: :solution,
      provider: :typesafe,
      model: "jev-latest",
      choice: top_choice,
      probabilities: sorted,
      confidence: top_prob,
      latency_ms: latency_ms,
      fallback_reason: nil
    )
  end

  def test_exact_match_gives_zero_penalty
    decision = build_fake_decision({
      "caching_precomputation" => 0.80,
      "parallelism_async_queue" => 0.15,
      "tiered_verification_triage" => 0.03,
      "abstraction_decoupling" => 0.01,
      "circuit_breaker_observability" => 0.005,
      "other" => 0.005
    })

    ev = Yenilik::Scorer.evaluate_step(
      step_title: "Adım 3B (TRIZ Çözümü)",
      user_choice: "caching_precomputation",
      decision_result: decision,
      options: Yenilik::Catalog::SOLUTION_OPTIONS
    )

    assert_equal 0, ev.penalty
    assert_equal 1, ev.user_rank
    assert_equal "caching_precomputation", ev.model_top_choice
    assert_in_delta 0.80, ev.model_top_prob, 0.001
  end

  def test_second_best_choice_gives_two_penalty_points
    decision = build_fake_decision({
      "caching_precomputation" => 0.80,
      "parallelism_async_queue" => 0.15,
      "tiered_verification_triage" => 0.03,
      "abstraction_decoupling" => 0.01,
      "circuit_breaker_observability" => 0.005,
      "other" => 0.005
    })

    ev = Yenilik::Scorer.evaluate_step(
      step_title: "Adım 3B (TRIZ Çözümü)",
      user_choice: "parallelism_async_queue",
      decision_result: decision,
      options: Yenilik::Catalog::SOLUTION_OPTIONS
    )

    assert_equal 2, ev.penalty
    assert_equal 2, ev.user_rank
    assert_equal "parallelism_async_queue", ev.model_second_choice
    assert_in_delta 0.15, ev.model_second_prob, 0.001
  end

  def test_third_and_lower_rank_penalties
    decision = build_fake_decision({
      "caching_precomputation" => 0.60,
      "parallelism_async_queue" => 0.20,
      "tiered_verification_triage" => 0.10,
      "abstraction_decoupling" => 0.05,
      "circuit_breaker_observability" => 0.03,
      "other" => 0.02
    })

    ev_third = Yenilik::Scorer.evaluate_step(
      step_title: "Adım 3B",
      user_choice: "tiered_verification_triage",
      decision_result: decision,
      options: Yenilik::Catalog::SOLUTION_OPTIONS
    )
    ev_fourth = Yenilik::Scorer.evaluate_step(
      step_title: "Adım 3B",
      user_choice: "abstraction_decoupling",
      decision_result: decision,
      options: Yenilik::Catalog::SOLUTION_OPTIONS
    )

    assert_equal 4, ev_third.penalty
    assert_equal 6, ev_fourth.penalty
  end

  def test_report_card_aggregates_penalties_score_badge_and_latency
    decision_a = build_fake_decision(
      { "latency_throughput" => 0.85, "scalability_concurrency" => 0.15 },
      latency_ms: 110.0
    )
    decision_b = build_fake_decision(
      { "memory_resource" => 0.75, "consistency_freshness" => 0.25 },
      latency_ms: 130.0
    )
    decision_c = build_fake_decision(
      { "caching_precomputation" => 0.80, "parallelism_async_queue" => 0.20 },
      latency_ms: 150.0
    )

    evals = [
      Yenilik::Scorer.evaluate_step(
        step_title: "Adım 2",
        user_choice: "latency_throughput",
        decision_result: decision_a,
        options: Yenilik::Catalog::IMPROVE_OPTIONS
      ),
      Yenilik::Scorer.evaluate_step(
        step_title: "Adım 3A",
        user_choice: "memory_resource",
        decision_result: decision_b,
        options: Yenilik::Catalog::WORSEN_OPTIONS
      ),
      Yenilik::Scorer.evaluate_step(
        step_title: "Adım 3B",
        user_choice: "parallelism_async_queue",
        decision_result: decision_c,
        options: Yenilik::Catalog::SOLUTION_OPTIONS
      )
    ]

    report = Yenilik::Scorer.build_report_card(evals)
    assert_equal 2, report.total_penalty
    assert_equal 90, report.score
    assert_equal "System 1 Uzmanı", report.badge
    assert_in_delta 130.0, report.avg_latency_ms, 0.1
    assert_operator report.llm_speedup_factor, :>, 50.0
    assert_empty report.fail_closed_steps
  end

  def test_fail_closed_triggers_when_other_wins_or_confidence_is_low
    other_decision = build_fake_decision({
      "other" => 0.72,
      "latency_throughput" => 0.28
    })

    ev = Yenilik::Scorer.evaluate_step(
      step_title: "Adım 2 (İyileştirilecek Problem)",
      user_choice: "other",
      decision_result: other_decision,
      options: Yenilik::Catalog::IMPROVE_OPTIONS
    )

    assert ev.fail_closed
    assert_equal 0, ev.penalty

    report = Yenilik::Scorer.build_report_card([ev])
    assert_equal ["Adım 2 (İyileştirilecek Problem)"], report.fail_closed_steps
  end
end
