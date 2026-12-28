# frozen_string_literal: true

require_relative "lib/tonewright/version"

Gem::Specification.new do |spec|
  spec.name = "tonewright"
  spec.version = Tonewright::VERSION
  spec.authors = ["Tonewright contributors"]
  spec.summary = "Analyze chords and scales, name progressions, and export notation."
  spec.description = "Tonewright identifies chords from note sets, labels progressions with " \
                     "roman numerals, detects modulations, suggests voice leading, and exports " \
                     "progressions to MusicXML and MIDI files."
  spec.homepage = "https://github.com/DanielCuevas1208/toybox/tree/main/tonewright"
  spec.license = "MIT"
  spec.required_ruby_version = ">= 3.2"

  spec.metadata["homepage_uri"] = spec.homepage
  spec.metadata["source_code_uri"] = spec.homepage
  spec.metadata["changelog_uri"] = "https://github.com/DanielCuevas1208/toybox/blob/main/tonewright/CHANGELOG.md"
  spec.metadata["documentation_uri"] = "https://github.com/DanielCuevas1208/toybox/blob/main/tonewright/README.md"
  spec.metadata["bug_tracker_uri"] = "https://github.com/DanielCuevas1208/toybox/issues"
  spec.metadata["rubygems_mfa_required"] = "true"

  spec.files = Dir.chdir(__dir__) do
    Dir["lib/**/*.rb", "bin/*", "README.md", "CHANGELOG.md", "LICENSE.txt"]
  end
  spec.bindir = "bin"
  spec.executables = %w[tonewright]
  spec.require_paths = %w[lib]
end
