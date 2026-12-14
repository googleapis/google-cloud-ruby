# -*- ruby -*-
# encoding: utf-8

require File.expand_path("lib/google/cloud/universal_ledger/version", __dir__)

Gem::Specification.new do |gem|
  gem.name          = "google-cloud-universal_ledger"
  gem.version       = Google::Cloud::UniversalLedger::VERSION

  gem.authors       = ["Google LLC"]
  gem.email         = "googleapis-packages@google.com"
  gem.description   = "Universal Ledger API."
  gem.summary       = "Universal Ledger API."
  gem.homepage      = "https://github.com/googleapis/google-cloud-ruby"
  gem.license       = "Apache-2.0"

  gem.platform      = Gem::Platform::RUBY

  gem.files         = `git ls-files -- lib/*`.split("\n") +
                      ["README.md", "AUTHENTICATION.md", "LICENSE.md", ".yardopts"]
  gem.require_paths = ["lib"]

  gem.required_ruby_version = ">= 3.2"

  gem.add_dependency "google-cloud-core", "~> 1.6"
  gem.add_dependency "google-cloud-universal_ledger-v1", ">= 0.0", "< 2.a"
end
