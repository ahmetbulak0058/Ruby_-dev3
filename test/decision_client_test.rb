# frozen_string_literal: true

require_relative "test_helper"

class DecisionClientTest < Minitest::Test
  def test_typesafe_api_parsing_with_stubbed_http_requester
    captured_request = nil
    fake_requester = lambda do |url, payload, headers|
      captured_request = { url: url, payload: payload, headers: headers }
      {
        "model" => "jev-1.14.0",
        "answers" => {
          "solution" => {
            "type" => "choice",
            "choice" => "caching_precomputation",
            "probabilities" => {
              "caching_precomputation" => 0.80,
              "parallelism_async_queue" => 0.15,
              "tiered_verification_triage" => 0.02,
              "abstraction_decoupling" => 0.01,
              "circuit_breaker_observability" => 0.01,
              "other" => 0.01
            }
          }
        }
      }
    end

    client = Yenilik::DecisionClient.new(
      env: { "TYPESAFE_API_KEY" => "fake-key-for-test" },
      http_requester: fake_requester
    )

    result = client.decide(
      step: :solution,
      state: "Uygulamam çok yavaş",
      instructions: "En uygun TRIZ çözümünü seç.",
      options: Yenilik::Catalog::SOLUTION_OPTIONS
    )

    assert_equal :typesafe, result.provider
    assert_equal "caching_precomputation", result.choice
    assert_in_delta 0.80, result.confidence, 0.001
    assert_in_delta 1.0, result.probabilities.values.sum, 0.001
    assert_nil result.fallback_reason
    assert_equal Yenilik::DecisionClient::TYPESAFE_URL, captured_request.fetch(:url)
    assert_equal "Bearer fake-key-for-test", captured_request.dig(:headers, "Authorization")
  end

  def test_openrouter_api_parsing_with_stubbed_http_requester
    fake_requester = lambda do |_url, _payload, _headers|
      {
        "decisions" => {
          "improve" => {
            "probabilities" => {
              "code_review_quality" => 0.90,
              "latency_throughput" => 0.10
            }
          }
        }
      }
    end

    client = Yenilik::DecisionClient.new(
      env: { "OPENROUTER_API_KEY" => "fake-or-key" },
      http_requester: fake_requester
    )

    result = client.decide(
      step: :improve,
      state: "Code review darboğaz oldu",
      instructions: "İyileştirilecek problemi seç.",
      options: Yenilik::Catalog::IMPROVE_OPTIONS
    )

    assert_equal :openrouter, result.provider
    assert_equal "code_review_quality", result.choice
    assert_in_delta 0.90, result.confidence, 0.001
    assert_in_delta 1.0, result.probabilities.values.sum, 0.001
  end

  def test_falls_back_gracefully_when_http_requester_fails
    failing_requester = ->(_url, _payload, _headers) { raise "Simulated network failure" }

    client = Yenilik::DecisionClient.new(
      env: { "TYPESAFE_API_KEY" => "fake-key" },
      http_requester: failing_requester
    )

    result = client.decide(
      step: :improve,
      state: "Uygulamam çok yavaş",
      instructions: "İyileştirilecek problemi seç.",
      options: Yenilik::Catalog::IMPROVE_OPTIONS
    )

    assert_equal :local_fallback, result.provider
    assert_equal "latency_throughput", result.choice
    assert_match(/Simulated network failure/, result.fallback_reason)
    assert_in_delta 1.0, result.probabilities.values.sum, 0.001
  end

  def test_local_engine_returns_calibrated_probabilities_for_code_review_bottleneck
    client = Yenilik::DecisionClient.new(env: {}, mode: "local")

    result = client.decide(
      step: :solution,
      state: "Niyet: AI ile günde 10.000 satır kod üretiyoruz, code review darboğaz oldu | İyileştirilen: code_review_quality | Bozulan: delivery_velocity",
      instructions: "TRIZ çözümü seç",
      options: Yenilik::Catalog::SOLUTION_OPTIONS
    )

    assert_equal :local, result.provider
    assert_equal "tiered_verification_triage", result.choice
    assert_in_delta 1.0, result.probabilities.values.sum, 0.001
  end

  def test_local_engine_fails_closed_to_other_on_out_of_domain_intent
    client = Yenilik::DecisionClient.new(env: {}, mode: "local")

    result = client.decide(
      step: :improve,
      state: "Ofisteki kahve makinesi bozuldu, filtre kahve akmıyor.",
      instructions: "İyileştirilecek yazılım problemini seç.",
      options: Yenilik::Catalog::IMPROVE_OPTIONS
    )

    assert_equal "other", result.choice
    assert_operator result.confidence, :>, 0.50
    assert_in_delta 1.0, result.probabilities.values.sum, 0.001
  end
end
