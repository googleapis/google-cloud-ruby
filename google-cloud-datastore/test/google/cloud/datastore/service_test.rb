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

describe Google::Cloud::Datastore::Service do
  let(:project) { "test-project" }
  let(:database) { "test-db" }
  let(:credentials) { :this_channel_is_insecure }
  let(:default_universe) { "googleapis.com" }
  let(:custom_universe) { "myuniverse.com" }
  let(:other_universe) { "otheruniverse.com" }
  let(:custom_endpoint) { "custom.example.com" }
  let(:emulator_host) { "localhost:4567" }
  let(:timeout) { 123 }
  let(:lib_name) { "gccl" }
  let(:lib_version) { Google::Cloud::Datastore::VERSION }
  let(:expected_metadata) { { "google-cloud-resource-prefix": "projects/#{project}/databases/#{database}" } }

  def assert_v1_client service, expected_universe:, expected_config_endpoint:,
                       expected_stub_endpoint:, expected_config_universe: nil,
                       expected_metadata: self.expected_metadata
    client = service.service
    _(client).must_be_kind_of Google::Cloud::Datastore::V1::Datastore::Client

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
    _(config.metadata).must_equal expected_metadata

    _(client.universe_domain).must_equal expected_universe
    _(client.datastore_stub.universe_domain).must_equal expected_universe
    _(client.datastore_stub.endpoint).must_equal expected_stub_endpoint
  end

  def reset_client_configs!
    [
      Google::Cloud::Datastore::V1::Datastore::Client,
      Google::Cloud::Datastore::V1::Datastore::Rest::Client
    ].each do |klass|
      klass.configure.endpoint = nil
      klass.configure.universe_domain = nil
    end
  end

  before do
    @original_env_universe = ENV["GOOGLE_CLOUD_UNIVERSE_DOMAIN"]
    @original_env_emulator = ENV["DATASTORE_EMULATOR_HOST"]
    ENV.delete "GOOGLE_CLOUD_UNIVERSE_DOMAIN"
    ENV.delete "DATASTORE_EMULATOR_HOST"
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
      ENV.delete "DATASTORE_EMULATOR_HOST"
    else
      ENV["DATASTORE_EMULATOR_HOST"] = @original_env_emulator
    end
    Google::Cloud.configure.reset!
    reset_client_configs!
  end

  it "configures V1 client with default universe_domain and nil endpoint" do
    service = Google::Cloud::Datastore::Service.new project, credentials, database, timeout: timeout

    _(service.project).must_equal project
    _(service.database).must_equal database
    _(service.host).must_be :nil?
    _(service.universe_domain).must_equal default_universe
    _(service.timeout).must_equal timeout

    assert_v1_client service,
                     expected_universe: default_universe,
                     expected_config_endpoint: nil,
                     expected_config_universe: nil,
                     expected_stub_endpoint: "datastore.googleapis.com"
    _(service.service.configure.timeout).must_equal timeout
  end

  it "configures V1 client with universe_domain argument" do
    service = Google::Cloud::Datastore::Service.new project, credentials, database, universe_domain: custom_universe

    _(service.host).must_be :nil?
    _(service.universe_domain).must_equal custom_universe

    assert_v1_client service,
                     expected_universe: custom_universe,
                     expected_config_endpoint: nil,
                     expected_config_universe: custom_universe,
                     expected_stub_endpoint: "datastore.#{custom_universe}"
  end

  it "configures V1 client with Datastore.configure.universe_domain" do
    Google::Cloud::Datastore.configure.universe_domain = custom_universe
    custom_creds = DatastoreTestHelpers.build_sa_credentials project_id: project, universe_domain: custom_universe

    datastore = Google::Cloud::Datastore.new project_id: project, credentials: custom_creds, database_id: database
    service = datastore.service

    _(service.host).must_be :nil?
    _(service.universe_domain).must_equal custom_universe

    assert_v1_client service,
                     expected_universe: custom_universe,
                     expected_config_endpoint: nil,
                     expected_config_universe: custom_universe,
                     expected_stub_endpoint: "datastore.#{custom_universe}"
  end

  it "configures V1 client with ENV['GOOGLE_CLOUD_UNIVERSE_DOMAIN']" do
    ENV["GOOGLE_CLOUD_UNIVERSE_DOMAIN"] = custom_universe

    service = Google::Cloud::Datastore::Service.new project, credentials, database

    _(service.host).must_be :nil?
    _(service.universe_domain).must_equal custom_universe

    assert_v1_client service,
                     expected_universe: custom_universe,
                     expected_config_endpoint: nil,
                     expected_config_universe: nil,
                     expected_stub_endpoint: "datastore.#{custom_universe}"
  end

  it "gives Datastore.configure.universe_domain precedence over ENV['GOOGLE_CLOUD_UNIVERSE_DOMAIN']" do
    ENV["GOOGLE_CLOUD_UNIVERSE_DOMAIN"] = other_universe
    Google::Cloud::Datastore.configure.universe_domain = custom_universe
    custom_creds = DatastoreTestHelpers.build_sa_credentials project_id: project, universe_domain: custom_universe

    datastore = Google::Cloud::Datastore.new project_id: project, credentials: custom_creds, database_id: database
    _(datastore.universe_domain).must_equal custom_universe
    _(datastore.service.service.universe_domain).must_equal custom_universe
    _(datastore.service.service.datastore_stub.endpoint).must_equal "datastore.#{custom_universe}"
  end

  it "gives explicit universe_domain argument precedence over Datastore.configure and ENV" do
    ENV["GOOGLE_CLOUD_UNIVERSE_DOMAIN"] = other_universe
    Google::Cloud::Datastore.configure.universe_domain = custom_universe
    arg_universe = "arg.example.com"
    arg_creds = DatastoreTestHelpers.build_sa_credentials project_id: project, universe_domain: arg_universe

    datastore = Google::Cloud::Datastore.new project_id: project,
                                             credentials: arg_creds,
                                             database_id: database,
                                             universe_domain: arg_universe
    _(datastore.universe_domain).must_equal arg_universe
    _(datastore.service.service.universe_domain).must_equal arg_universe
    _(datastore.service.service.datastore_stub.endpoint).must_equal "datastore.#{arg_universe}"
  end

  it "reads V1::Datastore::Client.configure.universe_domain when Service universe_domain is unset" do
    Google::Cloud::Datastore::V1::Datastore::Client.configure.universe_domain = custom_universe
    service = Google::Cloud::Datastore::Service.new project, credentials, database
    dataset = Google::Cloud::Datastore::Dataset.new service

    _(service.universe_domain).must_equal custom_universe
    _(dataset.universe_domain).must_equal custom_universe

    _(service.service.universe_domain).must_equal custom_universe
    _(service.service.datastore_stub.endpoint).must_equal "datastore.#{custom_universe}"
    _(service.universe_domain).must_equal custom_universe
    _(dataset.universe_domain).must_equal custom_universe
  end

  it "keeps universe_domain consistent with memoized service when config or ENV changes" do
    service = Google::Cloud::Datastore::Service.new project, credentials, database
    dataset = Google::Cloud::Datastore::Dataset.new service
    v1_client = service.service
    _(v1_client.universe_domain).must_equal default_universe

    Google::Cloud::Datastore.configure.universe_domain = custom_universe
    Google::Cloud::Datastore::V1::Datastore::Client.configure.universe_domain = other_universe
    ENV["GOOGLE_CLOUD_UNIVERSE_DOMAIN"] = "env.example.com"

    _(service.universe_domain).must_equal v1_client.universe_domain
    _(dataset.universe_domain).must_equal v1_client.universe_domain
  end

  it "propagates Datastore.configure.universe_domain even if V1 client was configured before Datastore" do
    v1_config = Google::Cloud::Datastore::V1::Datastore::Client.configure
    original_parent = v1_config.instance_variable_get :@parent_config
    v1_config.instance_variable_set :@parent_config, Google::Cloud.configure

    service = Google::Cloud::Datastore::Service.new project, credentials, database
    Google::Cloud::Datastore.configure.universe_domain = custom_universe

    _(service.universe_domain).must_equal custom_universe
    _(service.service.universe_domain).must_equal custom_universe
    _(service.service.datastore_stub.endpoint).must_equal "datastore.#{custom_universe}"
  ensure
    v1_config.instance_variable_set :@parent_config, original_parent
  end

  it "handles mocked_service with and without respond_to?(:universe_domain)" do
    service = Google::Cloud::Datastore::Service.new project, credentials, database

    # Minitest::Mock expecting :universe_domain once with non-nil return
    mock_with_value = Minitest::Mock.new
    mock_with_value.expect :universe_domain, custom_universe
    service.mocked_service = mock_with_value
    _(service.universe_domain).must_equal custom_universe
    mock_with_value.verify

    # OpenStruct responding to :universe_domain with non-nil value
    service.mocked_service = OpenStruct.new universe_domain: other_universe
    _(service.universe_domain).must_equal other_universe

    # OpenStruct responding to :universe_domain with nil falls back to resolved/ENV/default
    service.mocked_service = OpenStruct.new universe_domain: nil
    _(service.universe_domain).must_equal default_universe
    ENV["GOOGLE_CLOUD_UNIVERSE_DOMAIN"] = custom_universe
    _(service.universe_domain).must_equal custom_universe

    # Minitest::Mock expecting :universe_domain once returning nil falls back without calling twice
    mock_with_nil = Minitest::Mock.new
    mock_with_nil.expect :universe_domain, nil
    service.mocked_service = mock_with_nil
    _(service.universe_domain).must_equal custom_universe
    mock_with_nil.verify

    # Minitest::Mock without :universe_domain expectation does not raise
    mock_without_method = Minitest::Mock.new
    service.mocked_service = mock_without_method
    _(service.universe_domain).must_equal custom_universe
    mock_without_method.verify

    # Plain Object without :universe_domain method falls back
    service.mocked_service = Object.new
    _(service.universe_domain).must_equal custom_universe
    ENV.delete "GOOGLE_CLOUD_UNIVERSE_DOMAIN"
    _(service.universe_domain).must_equal default_universe
  end

  # Guards against Google::Cloud::Datastore.configure.endpoint polluting V1 @parent_config.
  it "resolves direct V1 gRPC and REST clients endpoints under ENV['GOOGLE_CLOUD_UNIVERSE_DOMAIN']" do
    ENV["GOOGLE_CLOUD_UNIVERSE_DOMAIN"] = custom_universe

    [
      Google::Cloud::Datastore::V1::Datastore::Client,
      Google::Cloud::Datastore::V1::Datastore::Rest::Client
    ].each do |klass|
      client = klass.new do |config|
        config.credentials = credentials
      end
      _(client.configure.endpoint).must_be :nil?
      _(client.universe_domain).must_equal custom_universe
      _(client.datastore_stub.endpoint).must_equal "datastore.#{custom_universe}"
    end
  end

  it "uses host as endpoint without inferring universe_domain" do
    service = Google::Cloud::Datastore::Service.new project, credentials, database, host: custom_endpoint

    _(service.host).must_equal custom_endpoint
    _(service.universe_domain).must_equal default_universe
    assert_v1_client service,
                     expected_universe: default_universe,
                     expected_config_endpoint: custom_endpoint,
                     expected_config_universe: nil,
                     expected_stub_endpoint: custom_endpoint
  end

  it "enforces default universe_domain credential check even when host is overridden" do
    custom_creds = DatastoreTestHelpers.build_sa_credentials project_id: project, universe_domain: custom_universe
    service = Google::Cloud::Datastore::Service.new project, custom_creds, database, host: custom_endpoint

    expect do
      service.service
    end.must_raise Gapic::UniverseDomainMismatch
  end

  it "uses host as endpoint while keeping custom universe_domain" do
    matching_creds = DatastoreTestHelpers.build_sa_credentials project_id: project, universe_domain: custom_universe
    service = Google::Cloud::Datastore::Service.new project, matching_creds, database,
                                                    host: custom_endpoint,
                                                    universe_domain: custom_universe

    _(service.host).must_equal custom_endpoint
    _(service.universe_domain).must_equal custom_universe
    assert_v1_client service,
                     expected_universe: custom_universe,
                     expected_config_endpoint: custom_endpoint,
                     expected_config_universe: custom_universe,
                     expected_stub_endpoint: custom_endpoint
  end

  it "enforces custom universe_domain credential check when host is also set" do
    mismatched_creds = DatastoreTestHelpers.build_sa_credentials project_id: project, universe_domain: other_universe
    service = Google::Cloud::Datastore::Service.new project, mismatched_creds, database,
                                                    host: custom_endpoint,
                                                    universe_domain: custom_universe

    expect do
      service.service
    end.must_raise Gapic::UniverseDomainMismatch
  end

  it "accepts matching ServiceAccountCredentials and Datastore::Credentials through Service and Datastore.new" do
    custom_creds = DatastoreTestHelpers.build_sa_credentials project_id: project, universe_domain: custom_universe

    service = Google::Cloud::Datastore::Service.new project, custom_creds, database, universe_domain: custom_universe
    _(service.universe_domain).must_equal custom_universe
    _(service.service.universe_domain).must_equal custom_universe

    wrapped_creds = DatastoreTestHelpers.build_datastore_credentials project_id: project,
                                                                     universe_domain: custom_universe
    datastore = Google::Cloud::Datastore.new project_id: project,
                                             credentials: wrapped_creds,
                                             database_id: database,
                                             universe_domain: custom_universe
    _(datastore.universe_domain).must_equal custom_universe
    _(datastore.service.service.universe_domain).must_equal custom_universe
  end

  it "lazily raises Gapic::UniverseDomainMismatch when ServiceAccountCredentials or Datastore::Credentials mismatch" do
    custom_creds = DatastoreTestHelpers.build_sa_credentials project_id: project, universe_domain: custom_universe

    service = Google::Cloud::Datastore::Service.new project, custom_creds, database, universe_domain: other_universe
    expect do
      service.service
    end.must_raise Gapic::UniverseDomainMismatch

    wrapped_creds = DatastoreTestHelpers.build_datastore_credentials project_id: project,
                                                                     universe_domain: custom_universe
    datastore = Google::Cloud::Datastore.new project_id: project,
                                             credentials: wrapped_creds,
                                             database_id: database,
                                             universe_domain: other_universe
    _(datastore).must_be_kind_of Google::Cloud::Datastore::Dataset
    expect do
      datastore.service.service
    end.must_raise Gapic::UniverseDomainMismatch
  end

  it "raises Gapic::UniverseDomainMismatch when ENV['GOOGLE_CLOUD_UNIVERSE_DOMAIN'] mismatches default SA credentials" do
    ENV["GOOGLE_CLOUD_UNIVERSE_DOMAIN"] = custom_universe
    default_creds = DatastoreTestHelpers.build_sa_credentials project_id: project, universe_domain: default_universe

    datastore = Google::Cloud::Datastore.new project_id: project, credentials: default_creds, database_id: database
    _(datastore).must_be_kind_of Google::Cloud::Datastore::Dataset
    expect do
      datastore.service.service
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
      service = Google::Cloud::Datastore::Service.new project, direct_creds, database, universe_domain: custom_universe
      _(service.service.universe_domain).must_equal custom_universe

      wrapped_base = Google::Auth::GCECredentials.new
      wrapped_base.disable_universe_domain_check = false
      wrapped_creds = Google::Cloud::Datastore::Credentials.new wrapped_base, project_id: project
      datastore = Google::Cloud::Datastore.new project_id: project,
                                               credentials: wrapped_creds,
                                               database_id: database,
                                               universe_domain: custom_universe
      _(datastore.service.service.universe_domain).must_equal custom_universe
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
      service = Google::Cloud::Datastore::Service.new project, direct_creds, database, universe_domain: other_universe
      expect do
        service.service
      end.must_raise Gapic::UniverseDomainMismatch

      wrapped_base = Google::Auth::GCECredentials.new
      wrapped_base.disable_universe_domain_check = false
      wrapped_creds = Google::Cloud::Datastore::Credentials.new wrapped_base, project_id: project
      datastore = Google::Cloud::Datastore.new project_id: project,
                                               credentials: wrapped_creds,
                                               database_id: database,
                                               universe_domain: other_universe
      expect do
        datastore.service.service
      end.must_raise Gapic::UniverseDomainMismatch
    end
  end

  it "allows GCECredentials with custom universe_domain when disable_universe_domain_check is true" do
    gce_creds = Google::Auth::GCECredentials.new
    gce_creds.disable_universe_domain_check = true
    service = Google::Cloud::Datastore::Service.new project, gce_creds, database, universe_domain: custom_universe
    _(service.service.universe_domain).must_equal custom_universe

    wrapped_base = Google::Auth::GCECredentials.new
    wrapped_base.disable_universe_domain_check = true
    wrapped_creds = Google::Cloud::Datastore::Credentials.new wrapped_base, project_id: project
    datastore = Google::Cloud::Datastore.new project_id: project,
                                             credentials: wrapped_creds,
                                             database_id: database,
                                             universe_domain: custom_universe
    _(datastore.service.service.universe_domain).must_equal custom_universe
  end

  it "succeeds in emulator mode with emulator_host argument under ENV['GOOGLE_CLOUD_UNIVERSE_DOMAIN']" do
    ENV["GOOGLE_CLOUD_UNIVERSE_DOMAIN"] = custom_universe

    datastore = Google::Cloud::Datastore.new project_id: project,
                                             database_id: database,
                                             emulator_host: emulator_host
    _(datastore.service.credentials).must_equal :this_channel_is_insecure
    _(datastore.service.host).must_equal emulator_host
    _(datastore.universe_domain).must_equal custom_universe

    assert_v1_client datastore.service,
                     expected_universe: custom_universe,
                     expected_config_endpoint: emulator_host,
                     expected_config_universe: nil,
                     expected_stub_endpoint: emulator_host
  end

  it "succeeds in emulator mode with ENV['DATASTORE_EMULATOR_HOST'] under ENV['GOOGLE_CLOUD_UNIVERSE_DOMAIN']" do
    ENV["GOOGLE_CLOUD_UNIVERSE_DOMAIN"] = custom_universe
    ENV["DATASTORE_EMULATOR_HOST"] = emulator_host

    datastore = Google::Cloud::Datastore.new project_id: project, database_id: database
    _(datastore.service.credentials).must_equal :this_channel_is_insecure
    _(datastore.service.host).must_equal emulator_host
    _(datastore.universe_domain).must_equal custom_universe

    assert_v1_client datastore.service,
                     expected_universe: custom_universe,
                     expected_config_endpoint: emulator_host,
                     expected_config_universe: nil,
                     expected_stub_endpoint: emulator_host
  end

  it "safely falls back when Google::Cloud lacks configure or datastore subconfig" do
    service = Google::Cloud::Datastore::Service.new project, credentials, database
    empty_config = Google::Cloud::Config.new
    original_stderr = $stderr
    captured_stderr = StringIO.new
    $stderr = captured_stderr

    Google::Cloud.stub :configure, empty_config do
      _(service.universe_domain).must_equal default_universe
      ENV["GOOGLE_CLOUD_UNIVERSE_DOMAIN"] = custom_universe
      _(service.universe_domain).must_equal custom_universe
      _(service.service.universe_domain).must_equal custom_universe
      _(service.service.datastore_stub.endpoint).must_equal "datastore.#{custom_universe}"
      _(service.service.configure.endpoint).must_be :nil?
    end

    ENV.delete "GOOGLE_CLOUD_UNIVERSE_DOMAIN"
    fresh_service = Google::Cloud::Datastore::Service.new project, credentials, database
    orig_respond_to = Google::Cloud.method :respond_to?
    Google::Cloud.stub :respond_to?, ->(name, *args) { name == :configure ? false : orig_respond_to.call(name, *args) } do
      _(fresh_service.universe_domain).must_equal default_universe
      _(fresh_service.service.universe_domain).must_equal default_universe
      _(fresh_service.service.datastore_stub.endpoint).must_equal "datastore.#{default_universe}"
      _(fresh_service.service.configure.endpoint).must_be :nil?
    end

    _(captured_stderr.string).must_be_empty
  ensure
    $stderr = original_stderr
  end
end

describe Google::Cloud::Datastore::Service, :mock_datastore do
  let(:rpc_names) { Google::Cloud::Datastore::V1::Datastore::Client.configure.rpcs.methods - Object.methods }

  it "applies the timeout to the client and every RPC config" do
    service = Google::Cloud::Datastore::Service.new project, :this_channel_is_insecure, default_database, timeout: 5
    config = service.service.configure

    _(config.timeout).must_equal 5
    _(rpc_names).wont_be :empty?
    rpc_names.each do |rpc_name|
      rpc = config.rpcs.send rpc_name
      next unless rpc.respond_to? :timeout=
      _(rpc.timeout).must_equal 5, "expected #{rpc_name} timeout to be 5"
    end
  end

  it "keeps the RPC default timeouts when no timeout is given" do
    service = Google::Cloud::Datastore::Service.new project, :this_channel_is_insecure, default_database
    config = service.service.configure
    defaults = Google::Cloud::Datastore::V1::Datastore::Client.configure

    _(config.rpcs.commit.timeout).must_equal defaults.rpcs.commit.timeout
    _(config.rpcs.lookup.timeout).must_equal defaults.rpcs.lookup.timeout
  end
end
