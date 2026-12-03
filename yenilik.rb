#!/usr/bin/env ruby
# frozen_string_literal: true

require_relative "lib/yenilik/cli"

mode = nil
color = nil

ARGV.each do |arg|
  mode = arg.split("=", 2).last if arg.start_with?("--mode=")
  color = false if arg == "--no-color"
  color = true if arg == "--color"
end

client = Yenilik::DecisionClient.new(mode: mode)
Yenilik::CLI.new(client: client, color: color).run
