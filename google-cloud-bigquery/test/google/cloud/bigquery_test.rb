# Copyright 2016 Google LLC
#
# Licensed under the Apache License, Version 2.0 (the "License");
# you may not use this file except in compliance with the License.
# You may obtain a copy of the License at
#
#     https://www.apache.org/licenses/LICENSE-2.0
#
# Unless required by applicable law or agreed to in writing, software
# distributed under the License is distributed on an "AS IS" BASIS,
# WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
# See the License for the specific language governing permissions and
# limitations under the License.

require "helper"
require "google/cloud/bigquery"

describe Google::Cloud do
  let(:emulator_host) { "http://localhost:9050/" }
  # Stands in for Credentials.default and Credentials.new, and fails the test
  # if the library loads credentials.
  let(:unexpected_credentials) { ->(*, **) { flunk "Credentials must not be loaded" } }

  # Runs the block with all environment variables cleared except
  # BIGQUERY_EMULATOR_HOST, with the project ID that Google Compute Engine
  # provides, and with the given stand-in for Credentials.default.
  def stub_environment default_credentials_stub, emulator_host_env: nil, project_id: "project-id", &block
    env = { "BIGQUERY_EMULATOR_HOST" => emulator_host_env }
    ENV.stub :[], ->(name) { env[name] } do
      Google::Cloud.stub :env, OpenStruct.new(project_id: project_id) do
        Google::Cloud::Bigquery::Credentials.stub :default, default_credentials_stub, &block
      end
    end
  end

  # Runs the block like stub_environment, and fails the test if the library
  # loads any credentials.
  def stub_emulator_environment **options, &block
    stub_environment unexpected_credentials, **options do
      Google::Cloud::Bigquery::Credentials.stub :new, unexpected_credentials, &block
    end
  end

  # Asserts that the project sends its requests to the emulator host, without
  # credentials.
  def assert_emulator_project bigquery
    _(bigquery).must_be_kind_of Google::Cloud::Bigquery::Project
    _(bigquery.project).must_equal "project-id"
    _(bigquery.service.host).must_equal emulator_host
    _(bigquery.service.credentials).must_be :nil?
    _(bigquery.service.service.root_url).must_equal emulator_host
    _(bigquery.service.service.authorization).must_be :nil?
  end

  describe "#bigquery" do
    it "calls out to Google::Cloud.bigquery" do
      gcloud = Google::Cloud.new
      stubbed_bigquery = ->(project, keyfile, scope: nil, retries: nil, timeout: nil, host: nil) {
        _(project).must_be :nil?
        _(keyfile).must_be :nil?
        _(scope).must_be :nil?
        _(retries).must_be :nil?
        _(timeout).must_be :nil?
        _(host).must_be :nil?
        "bigquery-project-object-empty"
      }
      Google::Cloud.stub :bigquery, stubbed_bigquery do
        project = gcloud.bigquery
        _(project).must_equal "bigquery-project-object-empty"
      end
    end

    it "passes project and keyfile to Google::Cloud.bigquery" do
      gcloud = Google::Cloud.new "project-id", "keyfile-path"
      stubbed_bigquery = ->(project, keyfile, scope: nil, retries: nil, timeout: nil, host: nil) {
        _(project).must_equal "project-id"
        _(keyfile).must_equal "keyfile-path"
        _(scope).must_be :nil?
        _(retries).must_be :nil?
        _(timeout).must_be :nil?
        _(host).must_be :nil?
        "bigquery-project-object"
      }
      Google::Cloud.stub :bigquery, stubbed_bigquery do
        project = gcloud.bigquery
        _(project).must_equal "bigquery-project-object"
      end
    end

    it "passes project and keyfile and options to Google::Cloud.bigquery" do
      gcloud = Google::Cloud.new "project-id", "keyfile-path"
      stubbed_bigquery = ->(project, keyfile, scope: nil, retries: nil, timeout: nil, host: nil) {
        _(project).must_equal "project-id"
        _(keyfile).must_equal "keyfile-path"
        _(scope).must_equal "http://example.com/scope"
        _(retries).must_equal 5
        _(timeout).must_equal 60
        _(host).must_be :nil?
        "bigquery-project-object-scoped"
      }
      Google::Cloud.stub :bigquery, stubbed_bigquery do
        project = gcloud.bigquery scope: "http://example.com/scope", retries: 5, timeout: 60
        _(project).must_equal "bigquery-project-object-scoped"
      end
    end
  end

  describe ".bigquery" do
    let(:default_credentials) do
      creds = OpenStruct.new empty: true
      def creds.is_a? target
        target == Google::Auth::Credentials
      end
      creds
    end
    let(:found_credentials) { "{}" }

    it "gets defaults for project_id and keyfile" do
      # Clear all environment variables
      ENV.stub :[], nil do
        # Get project_id from Google Compute Engine
        Google::Cloud.stub :env, OpenStruct.new(project_id: "project-id") do
          Google::Cloud::Bigquery::Credentials.stub :default, default_credentials do
            bigquery = Google::Cloud.bigquery
            _(bigquery).must_be_kind_of Google::Cloud::Bigquery::Project
            _(bigquery.project).must_equal "project-id"
            _(bigquery.service.credentials).must_equal default_credentials
          end
        end
      end
    end

    it "uses provided project_id and keyfile" do
      stubbed_credentials = ->(keyfile, scope: nil) {
        _(keyfile).must_equal "path/to/keyfile.json"
        _(scope).must_be :nil?
        "bigquery-credentials"
      }
      stubbed_service = ->(project, credentials, retries: nil, timeout: nil, host: nil, quota_project: nil, universe_domain: nil) {
        _(project).must_equal "project-id"
        _(credentials).must_equal "bigquery-credentials"
        _(retries).must_be :nil?
        _(timeout).must_be :nil?
        _(host).must_be :nil?
        _(universe_domain).must_be :nil?
        OpenStruct.new project: project
      }

      # Clear all environment variables
      ENV.stub :[], nil do
        File.stub :file?, true, ["path/to/keyfile.json"] do
          File.stub :read, found_credentials, ["path/to/keyfile.json"] do
            Google::Cloud::Bigquery::Credentials.stub :new, stubbed_credentials do
              Google::Cloud::Bigquery::Service.stub :new, stubbed_service do
                bigquery = Google::Cloud.bigquery "project-id", "path/to/keyfile.json"
                _(bigquery).must_be_kind_of Google::Cloud::Bigquery::Project
                _(bigquery.project).must_equal "project-id"
                _(bigquery.service).must_be_kind_of OpenStruct
              end
            end
          end
        end
      end
    end
  end

  describe "Bigquery.new" do
    let(:default_credentials) do
      creds = OpenStruct.new empty: true
      def creds.is_a? target
        target == Google::Auth::Credentials
      end
      creds
    end
    let(:found_credentials) { "{}" }

    it "gets defaults for project_id and keyfile" do
      # Clear all environment variables
      ENV.stub :[], nil do
        # Get project_id from Google Compute Engine
        Google::Cloud.stub :env, OpenStruct.new(project_id: "project-id") do
          Google::Cloud::Bigquery::Credentials.stub :default, default_credentials do
            bigquery = Google::Cloud::Bigquery.new
            _(bigquery).must_be_kind_of Google::Cloud::Bigquery::Project
            _(bigquery.project).must_equal "project-id"
            _(bigquery.service.credentials).must_equal default_credentials
          end
        end
      end
    end

    it "uses provided endpoint and universe domain" do
      stubbed_service = ->(project, credentials, retries: nil, timeout: nil, host: nil, quota_project: nil, universe_domain: nil) {
        _(project).must_equal "project-id"
        _(credentials).must_equal default_credentials
        _(retries).must_be :nil?
        _(timeout).must_be :nil?
        _(host).must_equal "bigquery-endpoint2.example.com"
        _(universe_domain).must_equal "mydomain1.com"
        OpenStruct.new project: project
      }

      # Clear all environment variables
      ENV.stub :[], nil do
        Google::Cloud.stub :env, OpenStruct.new(project_id: "project-id") do
          Google::Cloud::Bigquery::Service.stub :new, stubbed_service do
            bigquery = Google::Cloud::Bigquery.new credentials: default_credentials,
                                                   endpoint: "bigquery-endpoint2.example.com",
                                                   universe_domain: "mydomain1.com"
            _(bigquery).must_be_kind_of Google::Cloud::Bigquery::Project
            _(bigquery.project).must_equal "project-id"
            _(bigquery.service).must_be_kind_of OpenStruct
          end
        end
      end
    end

    it "uses default credentials with provided endpoint" do
      stub_environment default_credentials do
        bigquery = Google::Cloud::Bigquery.new endpoint: "https://bigquery-endpoint2.example.com/"
        _(bigquery).must_be_kind_of Google::Cloud::Bigquery::Project
        _(bigquery.project).must_equal "project-id"
        _(bigquery.service.host).must_equal "https://bigquery-endpoint2.example.com/"
        _(bigquery.service.credentials).must_equal default_credentials
      end
    end

    it "uses BIGQUERY_EMULATOR_HOST environment variable" do
      stub_emulator_environment emulator_host_env: emulator_host do
        assert_emulator_project Google::Cloud::Bigquery.new
      end
    end

    it "ignores an empty BIGQUERY_EMULATOR_HOST environment variable" do
      stub_environment default_credentials, emulator_host_env: "" do
        bigquery = Google::Cloud::Bigquery.new
        _(bigquery).must_be_kind_of Google::Cloud::Bigquery::Project
        _(bigquery.project).must_equal "project-id"
        _(bigquery.service.host).must_be :nil?
        _(bigquery.service.credentials).must_equal default_credentials
        _(bigquery.service.service.root_url).must_equal "https://bigquery.googleapis.com/"
      end
    end

    it "allows emulator_host to be set" do
      stub_emulator_environment do
        assert_emulator_project Google::Cloud::Bigquery.new(emulator_host: emulator_host)
      end
    end

    it "prefers the emulator_host argument over the BIGQUERY_EMULATOR_HOST environment variable" do
      stub_emulator_environment emulator_host_env: "http://localhost:9060/" do
        assert_emulator_project Google::Cloud::Bigquery.new(emulator_host: emulator_host)
      end
    end

    it "ignores an empty emulator_host argument" do
      stub_emulator_environment emulator_host_env: emulator_host do
        assert_emulator_project Google::Cloud::Bigquery.new(emulator_host: "")
      end
    end

    it "prefers emulator_host over provided credentials and endpoint" do
      stub_emulator_environment do
        bigquery = Google::Cloud::Bigquery.new credentials: default_credentials,
                                               endpoint: "https://bigquery-endpoint2.example.com/",
                                               emulator_host: emulator_host
        assert_emulator_project bigquery
      end
    end

    it "does not load a provided keyfile with emulator_host" do
      stub_emulator_environment do
        bigquery = Google::Cloud::Bigquery.new keyfile: "path/to/keyfile.json", emulator_host: emulator_host
        assert_emulator_project bigquery
      end
    end

    it "raises when project_id is missing with emulator_host" do
      stub_emulator_environment project_id: nil do
        err = expect do
          Google::Cloud::Bigquery.new emulator_host: emulator_host
        end.must_raise ArgumentError
        _(err.message).must_equal "project_id is missing"
      end
    end

    it "uses provided project_id and credentials" do
      stubbed_credentials = ->(keyfile, scope: nil) {
        _(keyfile).must_equal "path/to/keyfile.json"
        _(scope).must_be :nil?
        "bigquery-credentials"
      }
      stubbed_service = ->(project, credentials, retries: nil, timeout: nil, host: nil, quota_project: nil, universe_domain: nil) {
        _(project).must_equal "project-id"
        _(credentials).must_equal "bigquery-credentials"
        _(retries).must_be :nil?
        _(timeout).must_be :nil?
        _(host).must_be :nil?
        _(universe_domain).must_be :nil?
        OpenStruct.new project: project
      }

      # Clear all environment variables
      ENV.stub :[], nil do
        File.stub :file?, true, ["path/to/keyfile.json"] do
          File.stub :read, found_credentials, ["path/to/keyfile.json"] do
            Google::Cloud::Bigquery::Credentials.stub :new, stubbed_credentials do
              Google::Cloud::Bigquery::Service.stub :new, stubbed_service do
                bigquery = Google::Cloud::Bigquery.new project_id: "project-id", credentials: "path/to/keyfile.json"
                _(bigquery).must_be_kind_of Google::Cloud::Bigquery::Project
                _(bigquery.project).must_equal "project-id"
                _(bigquery.service).must_be_kind_of OpenStruct
              end
            end
          end
        end
      end
    end

    it "uses provided project and keyfile aliases" do
      stubbed_credentials = ->(keyfile, scope: nil) {
        _(keyfile).must_equal "path/to/keyfile.json"
        _(scope).must_be :nil?
        "bigquery-credentials"
      }
      stubbed_service = ->(project, credentials, retries: nil, timeout: nil, host: nil, quota_project: nil, universe_domain: nil) {
        _(project).must_equal "project-id"
        _(credentials).must_equal "bigquery-credentials"
        _(retries).must_be :nil?
        _(timeout).must_be :nil?
        _(host).must_be :nil?
        _(universe_domain).must_be :nil?
        OpenStruct.new project: project
      }

      # Clear all environment variables
      ENV.stub :[], nil do
        File.stub :file?, true, ["path/to/keyfile.json"] do
          File.stub :read, found_credentials, ["path/to/keyfile.json"] do
            Google::Cloud::Bigquery::Credentials.stub :new, stubbed_credentials do
              Google::Cloud::Bigquery::Service.stub :new, stubbed_service do
                bigquery = Google::Cloud::Bigquery.new project: "project-id", keyfile: "path/to/keyfile.json"
                _(bigquery).must_be_kind_of Google::Cloud::Bigquery::Project
                _(bigquery.project).must_equal "project-id"
                _(bigquery.service).must_be_kind_of OpenStruct
              end
            end
          end
        end
      end
    end

    it "gets project_id from credentials" do
      stubbed_credentials = ->(keyfile, scope: nil) {
        _(keyfile).must_equal "path/to/keyfile.json"
        _(scope).must_be :nil?
        OpenStruct.new project_id: "project-id"
      }
      stubbed_service = ->(project, credentials, retries: nil, timeout: nil, host: nil, quota_project: nil, universe_domain: nil) {
        _(project).must_equal "project-id"
        _(credentials).must_be_kind_of OpenStruct
        _(credentials.project_id).must_equal "project-id"
        _(retries).must_be :nil?
        _(timeout).must_be :nil?
        _(host).must_be :nil?
        _(universe_domain).must_be :nil?
        OpenStruct.new project: project
      }
      empty_env = OpenStruct.new

      # Clear all environment variables
      ENV.stub :[], nil do
        Google::Cloud.stub :env, empty_env do
          File.stub :file?, true, ["path/to/keyfile.json"] do
            File.stub :read, found_credentials, ["path/to/keyfile.json"] do
              Google::Cloud::Bigquery::Credentials.stub :new, stubbed_credentials do
                Google::Cloud::Bigquery::Service.stub :new, stubbed_service do
                  bigquery = Google::Cloud::Bigquery.new credentials: "path/to/keyfile.json"
                  _(bigquery).must_be_kind_of Google::Cloud::Bigquery::Project
                  _(bigquery.project).must_equal "project-id"
                  _(bigquery.service).must_be_kind_of OpenStruct
                end
              end
            end
          end
        end
      end
    end
  end

  describe "Bigquery.configure" do
    let(:found_credentials) { "{}" }

    after do
      Google::Cloud.configure.reset!
    end

    it "uses shared config for project and keyfile" do
      stubbed_credentials = ->(keyfile, scope: nil) {
        _(keyfile).must_equal "path/to/keyfile.json"
        _(scope).must_be :nil?
        "bigquery-credentials"
      }
      stubbed_service = ->(project, credentials, retries: nil, timeout: nil, host: nil, quota_project: nil, universe_domain: nil) {
        _(project).must_equal "project-id"
        _(credentials).must_equal "bigquery-credentials"
        _(retries).must_be :nil?
        _(timeout).must_be :nil?
        _(host).must_be :nil?
        _(universe_domain).must_be :nil?
        OpenStruct.new project: project
      }

      # Clear all environment variables
      ENV.stub :[], nil do
        # Set new configuration
        Google::Cloud.configure do |config|
          config.project = "project-id"
          config.keyfile = "path/to/keyfile.json"
        end

        File.stub :file?, true, ["path/to/keyfile.json"] do
          File.stub :read, found_credentials, ["path/to/keyfile.json"] do
            Google::Cloud::Bigquery::Credentials.stub :new, stubbed_credentials do
              Google::Cloud::Bigquery::Service.stub :new, stubbed_service do
                bigquery = Google::Cloud::Bigquery.new
                _(bigquery).must_be_kind_of Google::Cloud::Bigquery::Project
                _(bigquery.project).must_equal "project-id"
                _(bigquery.service).must_be_kind_of OpenStruct
              end
            end
          end
        end
      end
    end

    it "uses shared config for project_id and credentials" do
      stubbed_credentials = ->(keyfile, scope: nil) {
        _(keyfile).must_equal "path/to/keyfile.json"
        _(scope).must_be :nil?
        "bigquery-credentials"
      }
      stubbed_service = ->(project, credentials, retries: nil, timeout: nil, host: nil, quota_project: nil, universe_domain: nil) {
        _(project).must_equal "project-id"
        _(credentials).must_equal "bigquery-credentials"
        _(retries).must_be :nil?
        _(timeout).must_be :nil?
        _(host).must_be :nil?
        _(universe_domain).must_be :nil?
        OpenStruct.new project: project
      }

      # Clear all environment variables
      ENV.stub :[], nil do
        # Set new configurations
        Google::Cloud.configure do |config|
          config.project_id = "project-id"
          config.credentials = "path/to/keyfile.json"
        end

        File.stub :file?, true, ["path/to/keyfile.json"] do
          File.stub :read, found_credentials, ["path/to/keyfile.json"] do
            Google::Cloud::Bigquery::Credentials.stub :new, stubbed_credentials do
              Google::Cloud::Bigquery::Service.stub :new, stubbed_service do
                bigquery = Google::Cloud::Bigquery.new
                _(bigquery).must_be_kind_of Google::Cloud::Bigquery::Project
                _(bigquery.project).must_equal "project-id"
                _(bigquery.service).must_be_kind_of OpenStruct
              end
            end
          end
        end
      end
    end

    it "uses bigquery config for project and keyfile" do
      stubbed_credentials = ->(keyfile, scope: nil) {
        _(keyfile).must_equal "path/to/keyfile.json"
        _(scope).must_be :nil?
        "bigquery-credentials"
      }
      stubbed_service = ->(project, credentials, retries: nil, timeout: nil, host: nil, quota_project: nil, universe_domain: nil) {
        _(project).must_equal "project-id"
        _(credentials).must_equal "bigquery-credentials"
        _(retries).must_equal 3
        _(timeout).must_equal 42
        _(host).must_be :nil?
        _(universe_domain).must_be :nil?
        OpenStruct.new project: project
      }

      # Clear all environment variables
      ENV.stub :[], nil do
        # Set new configuration
        Google::Cloud::Bigquery.configure do |config|
          config.project = "project-id"
          config.keyfile = "path/to/keyfile.json"
          config.retries = 3
          config.timeout = 42
        end

        File.stub :file?, true, ["path/to/keyfile.json"] do
          File.stub :read, found_credentials, ["path/to/keyfile.json"] do
            Google::Cloud::Bigquery::Credentials.stub :new, stubbed_credentials do
              Google::Cloud::Bigquery::Service.stub :new, stubbed_service do
                bigquery = Google::Cloud::Bigquery.new
                _(bigquery).must_be_kind_of Google::Cloud::Bigquery::Project
                _(bigquery.project).must_equal "project-id"
                _(bigquery.service).must_be_kind_of OpenStruct
              end
            end
          end
        end
      end
    end

    it "uses bigquery config for project_id and credentials" do
      stubbed_credentials = ->(keyfile, scope: nil) {
        _(keyfile).must_equal "path/to/keyfile.json"
        _(scope).must_be :nil?
        "bigquery-credentials"
      }
      stubbed_service = ->(project, credentials, retries: nil, timeout: nil, host: nil, quota_project: nil, universe_domain: nil) {
        _(project).must_equal "project-id"
        _(credentials).must_equal "bigquery-credentials"
        _(retries).must_equal 3
        _(timeout).must_equal 42
        _(host).must_be :nil?
        _(universe_domain).must_be :nil?
        OpenStruct.new project: project
      }

      # Clear all environment variables
      ENV.stub :[], nil do
        # Set new configurations
        Google::Cloud::Bigquery.configure do |config|
          config.project_id = "project-id"
          config.credentials = "path/to/keyfile.json"
          config.retries = 3
          config.timeout = 42
        end

        File.stub :file?, true, ["path/to/keyfile.json"] do
          File.stub :read, found_credentials, ["path/to/keyfile.json"] do
            Google::Cloud::Bigquery::Credentials.stub :new, stubbed_credentials do
              Google::Cloud::Bigquery::Service.stub :new, stubbed_service do
                bigquery = Google::Cloud::Bigquery.new
                _(bigquery).must_be_kind_of Google::Cloud::Bigquery::Project
                _(bigquery.project).must_equal "project-id"
                _(bigquery.service).must_be_kind_of OpenStruct
              end
            end
          end
        end
      end
    end

    it "uses bigquery config for endpoint and universe_domain" do
      stubbed_credentials = ->(keyfile, scope: nil) {
        _(keyfile).must_equal "path/to/keyfile.json"
        _(scope).must_be :nil?
        "bigquery-credentials"
      }
      stubbed_service = ->(project, credentials, retries: nil, timeout: nil, host: nil, quota_project: nil, universe_domain: nil) {
        _(project).must_equal "project-id"
        _(credentials).must_equal "bigquery-credentials"
        _(retries).must_equal 3
        _(timeout).must_equal 42
        _(host).must_equal "bigquery-endpoint2.example.com"
        _(universe_domain).must_equal "mydomain2.com"
        OpenStruct.new project: project
      }

      # Clear all environment variables
      ENV.stub :[], nil do
        # Set new configuration
        Google::Cloud::Bigquery.configure do |config|
          config.project = "project-id"
          config.keyfile = "path/to/keyfile.json"
          config.retries = 3
          config.timeout = 42
          config.endpoint = "bigquery-endpoint2.example.com"
          config.universe_domain = "mydomain2.com"
        end

        File.stub :file?, true, ["path/to/keyfile.json"] do
          File.stub :read, found_credentials, ["path/to/keyfile.json"] do
            Google::Cloud::Bigquery::Credentials.stub :new, stubbed_credentials do
              Google::Cloud::Bigquery::Service.stub :new, stubbed_service do
                bigquery = Google::Cloud::Bigquery.new
                _(bigquery).must_be_kind_of Google::Cloud::Bigquery::Project
                _(bigquery.project).must_equal "project-id"
                _(bigquery.service).must_be_kind_of OpenStruct
              end
            end
          end
        end
      end
    end

    it "uses bigquery config for quota project" do
      stubbed_credentials = ->(keyfile, scope: nil) {
        _(keyfile).must_equal "path/to/keyfile.json"
        _(scope).must_be :nil?
        "bigquery-credentials"
      }
      stubbed_service = ->(project, credentials, retries: nil, timeout: nil, host: nil, quota_project: nil, universe_domain: nil) {
        _(project).must_equal "project-id"
        _(credentials).must_equal "bigquery-credentials"
        _(retries).must_equal 3
        _(timeout).must_equal 42
        _(host).must_be :nil?
        _(universe_domain).must_be :nil?
        _(quota_project).must_equal "project-id-2"
        OpenStruct.new project: project
      }

      # Clear all environment variables
      ENV.stub :[], nil do
        # Set new configuration
        Google::Cloud::Bigquery.configure do |config|
          config.project = "project-id"
          config.keyfile = "path/to/keyfile.json"
          config.retries = 3
          config.timeout = 42
          config.quota_project = "project-id-2"
        end

        File.stub :file?, true, ["path/to/keyfile.json"] do
          File.stub :read, found_credentials, ["path/to/keyfile.json"] do
            Google::Cloud::Bigquery::Credentials.stub :new, stubbed_credentials do
              Google::Cloud::Bigquery::Service.stub :new, stubbed_service do
                bigquery = Google::Cloud::Bigquery.new
                _(bigquery).must_be_kind_of Google::Cloud::Bigquery::Project
                _(bigquery.project).must_equal "project-id"
                _(bigquery.service).must_be_kind_of OpenStruct
              end
            end
          end
        end
      end
    end

    it "uses bigquery config for emulator_host" do
      stub_emulator_environment project_id: nil do
        # Set new configuration
        Google::Cloud::Bigquery.configure do |config|
          config.project_id = "project-id"
          config.credentials = "path/to/keyfile.json"
          config.emulator_host = emulator_host
        end

        assert_emulator_project Google::Cloud::Bigquery.new
      end
    end
  end
end
