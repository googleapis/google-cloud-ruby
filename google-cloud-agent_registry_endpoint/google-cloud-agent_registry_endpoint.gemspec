# -*- ruby -*-
# encoding: utf-8

require File.expand_path("lib/google/cloud/agent_registry_endpoint/version", __dir__)

Gem::Specification.new do |gem|
  gem.name          = "google-cloud-agent_registry_endpoint"
  gem.version       = Google::Cloud::AgentRegistryEndpoint::VERSION

  gem.authors       = ["Google LLC"]
  gem.email         = "googleapis-packages@google.com"
  gem.description   = "Agent Registry Endpoint is the localized dataplane API for Agent Registry."
  gem.summary       = "Agent Registry Endpoint is the localized dataplane API for Agent Registry."
  gem.homepage      = "https://github.com/googleapis/google-cloud-ruby"
  gem.license       = "Apache-2.0"

  gem.platform      = Gem::Platform::RUBY

  gem.files         = `git ls-files -- lib/*`.split("\n") +
                      ["README.md", "AUTHENTICATION.md", "LICENSE.md", ".yardopts"]
  gem.require_paths = ["lib"]

  gem.required_ruby_version = ">= 3.2"

  gem.add_dependency "google-cloud-agent_registry_endpoint-v1", ">= 0.0", "< 2.a"
  gem.add_dependency "google-cloud-core", "~> 1.6"
end
