# Copyright 2026 Google LLC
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

describe Google::Cloud::Firestore::Service do
  let(:project) { "test-project" }
  let(:database) { "(default)" }
  let(:credentials) { :this_channel_is_insecure }
  let(:default_universe) { "googleapis.com" }
  let(:custom_universe) { "myuniverse.com" }
  let(:other_universe) { "otheruniverse.com" }
  let(:custom_endpoint) { "custom.example.com" }
  let(:emulator_host) { "localhost:4567" }
  let(:timeout) { 123 }
  let(:lib_name) { "gccl" }
  let(:lib_version) { Google::Cloud::Firestore::VERSION }

  def v1_client_class transport
    if transport == :rest
      Google::Cloud::Firestore::V1::Firestore::Rest::Client
    else
      Google::Cloud::Firestore::V1::Firestore::Client
    end
  end

  def location_client_class transport
    if transport == :rest
      Google::Cloud::Location::Locations::Rest::Client
    else
      Google::Cloud::Location::Locations::Client
    end
  end

  def assert_v1_client service, transport:, expected_universe:, expected_config_endpoint:,
                       expected_stub_endpoint:, expected_config_universe: nil
    client = service.firestore
    _(client).must_be_kind_of v1_client_class(transport)

    config = client.configure
    if expected_config_endpoint.nil?
      _(config.endpoint).must_be :nil?
    else
      _(config.endpoint).must_equal expected_config_endpoint
    end
    if expected_config_universe.nil?
      _(config.universe_domain).must_be :nil?
    else
      _(config.universe_domain).must_equal expected_config_universe
    end
    _(config.lib_name).must_equal lib_name
    _(config.lib_version).must_equal lib_version
    expected_routing = CGI.escapeURIComponent "projects/#{project}/databases/#{database}"
    _(config.metadata).must_equal({ "x-goog-request-params": "database=#{expected_routing}" })

    _(client.universe_domain).must_equal expected_universe
    _(client.firestore_stub.universe_domain).must_equal expected_universe
    _(client.firestore_stub.endpoint).must_equal expected_stub_endpoint

    _(client.location_client).must_be_kind_of location_client_class(transport)
    _(client.location_client.universe_domain).must_equal expected_universe
    _(client.location_client.locations_stub.universe_domain).must_equal expected_universe
    _(client.location_client.locations_stub.endpoint).must_equal expected_stub_endpoint
  end

  def reset_client_configs!
    [
      Google::Cloud::Firestore::V1::Firestore::Client,
      Google::Cloud::Firestore::V1::Firestore::Rest::Client
    ].each do |klass|
      klass.configure.endpoint = nil
      klass.configure.universe_domain = nil
    end
  end

  before do
    @original_env_universe = ENV["GOOGLE_CLOUD_UNIVERSE_DOMAIN"]
    @original_env_emulator = ENV["FIRESTORE_EMULATOR_HOST"]
    ENV.delete "GOOGLE_CLOUD_UNIVERSE_DOMAIN"
    ENV.delete "FIRESTORE_EMULATOR_HOST"
    Google::Cloud.configure.reset!
    reset_client_configs!
  end

  after do
    if @original_env_universe.nil?
      ENV.delete "GOOGLE_CLOUD_UNIVERSE_DOMAIN"
    else
      ENV["GOOGLE_CLOUD_UNIVERSE_DOMAIN"] = @original_env_universe
    end
    if @original_env_emulator.nil?
      ENV.delete "FIRESTORE_EMULATOR_HOST"
    else
      ENV["FIRESTORE_EMULATOR_HOST"] = @original_env_emulator
    end
    Google::Cloud.configure.reset!
    reset_client_configs!
  end

  [:grpc, :rest].each do |transport|
    describe "transport #{transport}" do
      it "configures V1 client with default universe_domain and nil endpoint" do
        service = Google::Cloud::Firestore::Service.new(
          project, credentials, timeout: timeout, database: database, transport: transport
        )

        _(service.project).must_equal project
        _(service.host).must_be :nil?
        _(service.universe_domain).must_equal default_universe
        _(service.timeout).must_equal timeout

        assert_v1_client service,
                         transport: transport,
                         expected_universe: default_universe,
                         expected_config_endpoint: nil,
                         expected_config_universe: nil,
                         expected_stub_endpoint: "firestore.googleapis.com"
        _(service.firestore.configure.timeout).must_equal timeout
      end

      it "configures V1 client with universe_domain argument" do
        service = Google::Cloud::Firestore::Service.new(
          project, credentials, database: database, transport: transport, universe_domain: custom_universe
        )

        _(service.host).must_be :nil?
        _(service.universe_domain).must_equal custom_universe

        assert_v1_client service,
                         transport: transport,
                         expected_universe: custom_universe,
                         expected_config_endpoint: nil,
                         expected_config_universe: custom_universe,
                         expected_stub_endpoint: "firestore.#{custom_universe}"
      end

      it "configures V1 client with Firestore.configure.universe_domain" do
        Google::Cloud::Firestore.configure.universe_domain = custom_universe
        custom_creds = FirestoreTestHelpers.build_sa_credentials project_id: project, universe_domain: custom_universe

        firestore = Google::Cloud::Firestore.new(
          project_id: project, credentials: custom_creds, database_id: database, transport: transport
        )
        service = firestore.service

        _(service.host).must_be :nil?
        _(service.universe_domain).must_equal custom_universe

        assert_v1_client service,
                         transport: transport,
                         expected_universe: custom_universe,
                         expected_config_endpoint: nil,
                         expected_config_universe: custom_universe,
                         expected_stub_endpoint: "firestore.#{custom_universe}"
      end

      it "configures V1 client with ENV['GOOGLE_CLOUD_UNIVERSE_DOMAIN']" do
        ENV["GOOGLE_CLOUD_UNIVERSE_DOMAIN"] = custom_universe

        service = Google::Cloud::Firestore::Service.new(
          project, credentials, database: database, transport: transport
        )

        _(service.host).must_be :nil?
        _(service.universe_domain).must_equal custom_universe

        assert_v1_client service,
                         transport: transport,
                         expected_universe: custom_universe,
                         expected_config_endpoint: nil,
                         expected_config_universe: nil,
                         expected_stub_endpoint: "firestore.#{custom_universe}"
      end

      it "gives Firestore.configure.universe_domain precedence over ENV['GOOGLE_CLOUD_UNIVERSE_DOMAIN']" do
        ENV["GOOGLE_CLOUD_UNIVERSE_DOMAIN"] = other_universe
        Google::Cloud::Firestore.configure.universe_domain = custom_universe
        custom_creds = FirestoreTestHelpers.build_sa_credentials project_id: project, universe_domain: custom_universe

        firestore = Google::Cloud::Firestore.new(
          project_id: project, credentials: custom_creds, database_id: database, transport: transport
        )
        _(firestore.universe_domain).must_equal custom_universe
        assert_v1_client firestore.service,
                         transport: transport,
                         expected_universe: custom_universe,
                         expected_config_endpoint: nil,
                         expected_config_universe: custom_universe,
                         expected_stub_endpoint: "firestore.#{custom_universe}"
      end

      it "gives explicit universe_domain argument precedence over Firestore.configure and ENV" do
        ENV["GOOGLE_CLOUD_UNIVERSE_DOMAIN"] = other_universe
        Google::Cloud::Firestore.configure.universe_domain = custom_universe
        arg_universe = "arg.example.com"
        arg_creds = FirestoreTestHelpers.build_sa_credentials project_id: project, universe_domain: arg_universe

        firestore = Google::Cloud::Firestore.new(
          project_id: project,
          credentials: arg_creds,
          database_id: database,
          transport: transport,
          universe_domain: arg_universe
        )
        _(firestore.universe_domain).must_equal arg_universe
        assert_v1_client firestore.service,
                         transport: transport,
                         expected_universe: arg_universe,
                         expected_config_endpoint: nil,
                         expected_config_universe: arg_universe,
                         expected_stub_endpoint: "firestore.#{arg_universe}"
      end

      it "reads V1 client configure.universe_domain when Service universe_domain is unset" do
        v1_client_class(transport).configure.universe_domain = custom_universe
        service = Google::Cloud::Firestore::Service.new(
          project, credentials, database: database, transport: transport
        )
        client = Google::Cloud::Firestore::Client.new service

        _(service.universe_domain).must_equal custom_universe
        _(client.universe_domain).must_equal custom_universe

        assert_v1_client service,
                         transport: transport,
                         expected_universe: custom_universe,
                         expected_config_endpoint: nil,
                         expected_config_universe: custom_universe,
                         expected_stub_endpoint: "firestore.#{custom_universe}"
        _(service.universe_domain).must_equal custom_universe
        _(client.universe_domain).must_equal custom_universe
      end

      it "keeps universe_domain consistent with memoized V1 client when config or ENV changes" do
        service = Google::Cloud::Firestore::Service.new(
          project, credentials, database: database, transport: transport
        )
        client = Google::Cloud::Firestore::Client.new service
        v1_client = service.firestore
        _(v1_client.universe_domain).must_equal default_universe

        Google::Cloud::Firestore.configure.universe_domain = custom_universe
        v1_client_class(transport).configure.universe_domain = other_universe
        ENV["GOOGLE_CLOUD_UNIVERSE_DOMAIN"] = "env.example.com"

        _(service.universe_domain).must_equal v1_client.universe_domain
        _(client.universe_domain).must_equal v1_client.universe_domain
      end

      it "propagates Firestore.configure.universe_domain even if V1 client was configured before Firestore" do
        v1_config = v1_client_class(transport).configure
        original_parent = v1_config.instance_variable_get :@parent_config
        v1_config.instance_variable_set :@parent_config, Google::Cloud.configure

        service = Google::Cloud::Firestore::Service.new(
          project, credentials, database: database, transport: transport
        )
        Google::Cloud::Firestore.configure.universe_domain = custom_universe

        _(service.universe_domain).must_equal custom_universe
        assert_v1_client service,
                         transport: transport,
                         expected_universe: custom_universe,
                         expected_config_endpoint: nil,
                         expected_config_universe: custom_universe,
                         expected_stub_endpoint: "firestore.#{custom_universe}"
      ensure
        v1_config.instance_variable_set :@parent_config, original_parent
      end

      it "uses host as endpoint without inferring universe_domain" do
        service = Google::Cloud::Firestore::Service.new(
          project, credentials, host: custom_endpoint, database: database, transport: transport
        )

        _(service.host).must_equal custom_endpoint
        _(service.universe_domain).must_equal default_universe
        assert_v1_client service,
                         transport: transport,
                         expected_universe: default_universe,
                         expected_config_endpoint: custom_endpoint,
                         expected_config_universe: nil,
                         expected_stub_endpoint: custom_endpoint
      end

      it "enforces default universe_domain credential check even when host is overridden" do
        custom_creds = FirestoreTestHelpers.build_sa_credentials project_id: project, universe_domain: custom_universe
        service = Google::Cloud::Firestore::Service.new(
          project, custom_creds, host: custom_endpoint, database: database, transport: transport
        )

        expect do
          service.firestore
        end.must_raise Gapic::UniverseDomainMismatch
      end

      it "uses host as endpoint while keeping custom universe_domain" do
        matching_creds = FirestoreTestHelpers.build_sa_credentials project_id: project, universe_domain: custom_universe
        service = Google::Cloud::Firestore::Service.new(
          project, matching_creds,
          host: custom_endpoint,
          database: database,
          transport: transport,
          universe_domain: custom_universe
        )

        _(service.host).must_equal custom_endpoint
        _(service.universe_domain).must_equal custom_universe
        assert_v1_client service,
                         transport: transport,
                         expected_universe: custom_universe,
                         expected_config_endpoint: custom_endpoint,
                         expected_config_universe: custom_universe,
                         expected_stub_endpoint: custom_endpoint
      end

      it "enforces custom universe_domain credential check when host is also set" do
        mismatched_creds = FirestoreTestHelpers.build_sa_credentials project_id: project, universe_domain: other_universe
        service = Google::Cloud::Firestore::Service.new(
          project, mismatched_creds,
          host: custom_endpoint,
          database: database,
          transport: transport,
          universe_domain: custom_universe
        )

        expect do
          service.firestore
        end.must_raise Gapic::UniverseDomainMismatch
      end

      it "accepts matching ServiceAccountCredentials and Firestore::Credentials through Service and Firestore.new" do
        custom_creds = FirestoreTestHelpers.build_sa_credentials project_id: project, universe_domain: custom_universe

        service = Google::Cloud::Firestore::Service.new(
          project, custom_creds, database: database, transport: transport, universe_domain: custom_universe
        )
        _(service.universe_domain).must_equal custom_universe
        _(service.firestore.universe_domain).must_equal custom_universe
        _(service.firestore.location_client.universe_domain).must_equal custom_universe

        wrapped_creds = FirestoreTestHelpers.build_firestore_credentials project_id: project, universe_domain: custom_universe
        firestore = Google::Cloud::Firestore.new(
          project_id: project,
          credentials: wrapped_creds,
          database_id: database,
          transport: transport,
          universe_domain: custom_universe
        )
        _(firestore.universe_domain).must_equal custom_universe
        _(firestore.service.firestore.universe_domain).must_equal custom_universe
        _(firestore.service.firestore.location_client.universe_domain).must_equal custom_universe
      end

      it "raises Gapic::UniverseDomainMismatch lazily when ServiceAccountCredentials or Firestore::Credentials mismatch" do
        custom_creds = FirestoreTestHelpers.build_sa_credentials project_id: project, universe_domain: custom_universe

        service = Google::Cloud::Firestore::Service.new(
          project, custom_creds, database: database, transport: transport, universe_domain: other_universe
        )
        expect do
          service.firestore
        end.must_raise Gapic::UniverseDomainMismatch

        wrapped_creds = FirestoreTestHelpers.build_firestore_credentials project_id: project, universe_domain: custom_universe
        firestore = Google::Cloud::Firestore.new(
          project_id: project,
          credentials: wrapped_creds,
          database_id: database,
          transport: transport,
          universe_domain: other_universe
        )
        _(firestore).must_be_kind_of Google::Cloud::Firestore::Client
        expect do
          firestore.service.firestore
        end.must_raise Gapic::UniverseDomainMismatch
      end

      it "raises Gapic::UniverseDomainMismatch when ENV['GOOGLE_CLOUD_UNIVERSE_DOMAIN'] mismatches default SA credentials" do
        ENV["GOOGLE_CLOUD_UNIVERSE_DOMAIN"] = custom_universe
        default_creds = FirestoreTestHelpers.build_sa_credentials project_id: project, universe_domain: default_universe

        firestore = Google::Cloud::Firestore.new(
          project_id: project, credentials: default_creds, database_id: database, transport: transport
        )
        _(firestore).must_be_kind_of Google::Cloud::Firestore::Client
        expect do
          firestore.service.firestore
        end.must_raise Gapic::UniverseDomainMismatch
      end

      it "accepts matching GCECredentials when disable_universe_domain_check is false" do
        overrides = Google::Cloud::Env::ComputeMetadata::Overrides.new
        overrides.add "instance/service-accounts/default/token",
                      JSON.generate("access_token" => "test-token", "token_type" => "Bearer", "expires_in" => 3600),
                      headers: { "content-type" => "application/json" }
        overrides.add "universe/universe-domain", custom_universe

        Google::Cloud.env.compute_metadata.with_overrides overrides do
          direct_creds = Google::Auth::GCECredentials.new
          direct_creds.disable_universe_domain_check = false
          service = Google::Cloud::Firestore::Service.new(
            project, direct_creds, database: database, transport: transport, universe_domain: custom_universe
          )
          _(service.firestore.universe_domain).must_equal custom_universe

          wrapped_base = Google::Auth::GCECredentials.new
          wrapped_base.disable_universe_domain_check = false
          wrapped_creds = Google::Cloud::Firestore::Credentials.new wrapped_base, project_id: project
          firestore = Google::Cloud::Firestore.new(
            project_id: project,
            credentials: wrapped_creds,
            database_id: database,
            transport: transport,
            universe_domain: custom_universe
          )
          _(firestore.service.firestore.universe_domain).must_equal custom_universe
        end
      end

      it "raises Gapic::UniverseDomainMismatch for mismatched GCECredentials when disable_universe_domain_check is false" do
        overrides = Google::Cloud::Env::ComputeMetadata::Overrides.new
        overrides.add "instance/service-accounts/default/token",
                      JSON.generate("access_token" => "test-token", "token_type" => "Bearer", "expires_in" => 3600),
                      headers: { "content-type" => "application/json" }
        overrides.add "universe/universe-domain", custom_universe

        Google::Cloud.env.compute_metadata.with_overrides overrides do
          direct_creds = Google::Auth::GCECredentials.new
          direct_creds.disable_universe_domain_check = false
          service = Google::Cloud::Firestore::Service.new(
            project, direct_creds, database: database, transport: transport, universe_domain: other_universe
          )
          expect do
            service.firestore
          end.must_raise Gapic::UniverseDomainMismatch

          wrapped_base = Google::Auth::GCECredentials.new
          wrapped_base.disable_universe_domain_check = false
          wrapped_creds = Google::Cloud::Firestore::Credentials.new wrapped_base, project_id: project
          firestore = Google::Cloud::Firestore.new(
            project_id: project,
            credentials: wrapped_creds,
            database_id: database,
            transport: transport,
            universe_domain: other_universe
          )
          expect do
            firestore.service.firestore
          end.must_raise Gapic::UniverseDomainMismatch
        end
      end

      it "allows GCECredentials with custom universe_domain when disable_universe_domain_check is true" do
        gce_creds = Google::Auth::GCECredentials.new
        gce_creds.disable_universe_domain_check = true
        service = Google::Cloud::Firestore::Service.new(
          project, gce_creds, database: database, transport: transport, universe_domain: custom_universe
        )
        _(service.firestore.universe_domain).must_equal custom_universe

        wrapped_base = Google::Auth::GCECredentials.new
        wrapped_base.disable_universe_domain_check = true
        wrapped_creds = Google::Cloud::Firestore::Credentials.new wrapped_base, project_id: project
        firestore = Google::Cloud::Firestore.new(
          project_id: project,
          credentials: wrapped_creds,
          database_id: database,
          transport: transport,
          universe_domain: custom_universe
        )
        _(firestore.service.firestore.universe_domain).must_equal custom_universe
      end

      it "supports emulator_host and FIRESTORE_EMULATOR_HOST under ENV['GOOGLE_CLOUD_UNIVERSE_DOMAIN']" do
        ENV["GOOGLE_CLOUD_UNIVERSE_DOMAIN"] = custom_universe

        firestore_arg = Google::Cloud::Firestore.new(
          project_id: project, emulator_host: emulator_host, database_id: database, transport: transport
        )
        _(firestore_arg.service.credentials).must_equal :this_channel_is_insecure
        _(firestore_arg.service.host).must_equal emulator_host
        assert_v1_client firestore_arg.service,
                         transport: transport,
                         expected_universe: custom_universe,
                         expected_config_endpoint: emulator_host,
                         expected_config_universe: nil,
                         expected_stub_endpoint: emulator_host

        ENV["FIRESTORE_EMULATOR_HOST"] = emulator_host
        firestore_env = Google::Cloud::Firestore.new(
          project_id: project, database_id: database, transport: transport
        )
        _(firestore_env.service.credentials).must_equal :this_channel_is_insecure
        _(firestore_env.service.host).must_equal emulator_host
        assert_v1_client firestore_env.service,
                         transport: transport,
                         expected_universe: custom_universe,
                         expected_config_endpoint: emulator_host,
                         expected_config_universe: nil,
                         expected_stub_endpoint: emulator_host
      end

      it "safely falls back when Google::Cloud lacks configure or firestore subconfig" do
        service = Google::Cloud::Firestore::Service.new(
          project, credentials, database: database, transport: transport
        )
        empty_config = Google::Cloud::Config.new
        original_stderr = $stderr
        captured_stderr = StringIO.new
        $stderr = captured_stderr

        Google::Cloud.stub :configure, empty_config do
          _(service.universe_domain).must_equal default_universe
          ENV["GOOGLE_CLOUD_UNIVERSE_DOMAIN"] = custom_universe
          _(service.universe_domain).must_equal custom_universe
          assert_v1_client service,
                           transport: transport,
                           expected_universe: custom_universe,
                           expected_config_endpoint: nil,
                           expected_config_universe: nil,
                           expected_stub_endpoint: "firestore.#{custom_universe}"
        end

        ENV.delete "GOOGLE_CLOUD_UNIVERSE_DOMAIN"
        fresh_service = Google::Cloud::Firestore::Service.new(
          project, credentials, database: database, transport: transport
        )
        orig_respond_to = Google::Cloud.method :respond_to?
        stub_respond_to = ->(name, *args) { name == :configure ? false : orig_respond_to.call(name, *args) }
        Google::Cloud.stub :respond_to?, stub_respond_to do
          _(fresh_service.universe_domain).must_equal default_universe
          assert_v1_client fresh_service,
                           transport: transport,
                           expected_universe: default_universe,
                           expected_config_endpoint: nil,
                           expected_config_universe: nil,
                           expected_stub_endpoint: "firestore.#{default_universe}"
        end

        _(captured_stderr.string).must_be_empty
      ensure
        $stderr = original_stderr
      end
    end
  end

  # Guards against Google::Cloud::Firestore.configure.endpoint polluting V1 @parent_config.
  it "resolves direct V1 gRPC and REST clients endpoints under ENV['GOOGLE_CLOUD_UNIVERSE_DOMAIN']" do
    ENV["GOOGLE_CLOUD_UNIVERSE_DOMAIN"] = custom_universe

    [
      [Google::Cloud::Firestore::V1::Firestore::Client, Google::Cloud::Location::Locations::Client],
      [Google::Cloud::Firestore::V1::Firestore::Rest::Client, Google::Cloud::Location::Locations::Rest::Client]
    ].each do |klass, loc_klass|
      client = klass.new do |config|
        config.credentials = credentials
      end
      _(client.configure.endpoint).must_be :nil?
      _(client.universe_domain).must_equal custom_universe
      _(client.firestore_stub.endpoint).must_equal "firestore.#{custom_universe}"
      _(client.location_client).must_be_kind_of loc_klass
      _(client.location_client.universe_domain).must_equal custom_universe
      _(client.location_client.locations_stub.endpoint).must_equal "firestore.#{custom_universe}"
    end
  end

  it "safely handles mocked @firestore in universe_domain without calling it twice" do
    service = Google::Cloud::Firestore::Service.new project, credentials, database: database

    unexpecting_mock = Minitest::Mock.new
    service.instance_variable_set :@firestore, unexpecting_mock
    _(service.universe_domain).must_equal default_universe
    unexpecting_mock.verify

    string_mock = Minitest::Mock.new
    string_mock.expect :universe_domain, custom_universe
    service.instance_variable_set :@firestore, string_mock
    _(service.universe_domain).must_equal custom_universe
    string_mock.verify

    nil_mock = Minitest::Mock.new
    nil_mock.expect :universe_domain, nil
    service_with_fallback = Google::Cloud::Firestore::Service.new(
      project, credentials, database: database, universe_domain: other_universe
    )
    service_with_fallback.instance_variable_set :@firestore, nil_mock
    _(service_with_fallback.universe_domain).must_equal other_universe
    nil_mock.verify
  end
end
