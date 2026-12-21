# frozen_string_literal: true

require_relative "development_seeds"

# Load in dependency order: projects rely on the people and places created first.
%w[people places projects].each do |seed|
  load Rails.root.join("db/seeds/development/#{seed}.rb")
end
