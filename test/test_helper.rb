# frozen_string_literal: true

$LOAD_PATH.unshift(File.expand_path("../lib", __dir__))

require "minitest/autorun"
require "stringio"
require "yenilik/catalog"
require "yenilik/decision_client"
require "yenilik/scorer"
require "yenilik/cli"
