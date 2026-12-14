require_relative "lib/cambrixapi/podcast_data/version"

Gem::Specification.new do |spec|
  spec.name = "cambrixapi-podcast-data"
  spec.version = CambrixAPI::PodcastData::VERSION
  spec.summary = "Official PodcastDataAPI client for Ruby"
  spec.description = "Podcast and episode metadata from publishers' RSS feeds, transcripts and full-text search."
  spec.authors = ["CambrixAPI"]
  spec.email = ["contact@cambrixapi.com"]
  spec.homepage = "https://podcastdataapi.com"
  spec.license = "MIT"
  spec.required_ruby_version = ">= 3.0"
  spec.files = Dir["lib/**/*.rb", "README.md", "CHANGELOG.md", "LICENSE"]
  spec.require_paths = ["lib"]
  spec.metadata = {
    "homepage_uri" => "https://podcastdataapi.com",
    "documentation_uri" => "https://podcastdataapi.com/documentation",
    "source_code_uri" => "https://github.com/cambrixapi/podcast-data-ruby",
    "changelog_uri" => "https://github.com/cambrixapi/podcast-data-ruby/blob/main/CHANGELOG.md",
    "bug_tracker_uri" => "https://github.com/cambrixapi/podcast-data-ruby/issues",
    "rubygems_mfa_required" => "true",
  }
end
