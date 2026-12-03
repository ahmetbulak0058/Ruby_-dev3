# frozen_string_literal: true

require_relative "test_helper"

class CatalogAndMatrixTest < Minitest::Test
  def test_each_step_catalog_has_five_strong_options_plus_other
    [
      Yenilik::Catalog::IMPROVE_OPTIONS,
      Yenilik::Catalog::WORSEN_OPTIONS,
      Yenilik::Catalog::SOLUTION_OPTIONS
    ].each do |options|
      assert_equal 6, options.size
      assert_equal 5, Yenilik::Catalog.strong_options(options).size
      assert_equal "other", options.last.key
      assert_equal options.map(&:key).uniq.size, options.size
    end
  end

  def test_contradiction_matrix_maps_speed_vs_memory_to_caching_and_parallelism
    entry = Yenilik::Catalog.contradiction_entry("latency_throughput", "memory_resource")
    refute_nil entry
    assert_includes entry.fetch(:recommended), "caching_precomputation"
    assert_includes entry.fetch(:recommended), "parallelism_async_queue"
    assert_match(/TRIZ/, entry.fetch(:triz_principle))
  end

  def test_contradiction_matrix_maps_code_review_vs_velocity_to_tiered_triage
    entry = Yenilik::Catalog.contradiction_entry("code_review_quality", "delivery_velocity")
    refute_nil entry
    assert_equal "tiered_verification_triage", entry.fetch(:recommended).first
  end

  def test_contradiction_matrix_returns_nil_for_unknown_pair_without_crashing
    assert_nil Yenilik::Catalog.contradiction_entry("unknown_a", "unknown_b")
  end

  def test_criteria_hash_uses_string_keys
    criteria = Yenilik::Catalog.criteria_hash(Yenilik::Catalog::IMPROVE_OPTIONS)
    assert criteria.keys.all?(String)
    assert_equal 6, criteria.size
  end
end
