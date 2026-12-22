# Copyright 2014 Google LLC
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
require "json"

describe Google::Cloud::Storage::Project, :mock_storage do
  let(:email) { "my_service_account@gs-project-accounts.iam.gserviceaccount.com" }
  let(:service_account_resp) { OpenStruct.new email_address: email }
  let(:bucket_name) { "new-bucket-#{Time.now.to_i}" }
  let(:bucket_url_root) { "https://www.googleapis.com/storage/v1" }
  let(:bucket_url) { "#{bucket_url_root}/b/#{bucket_name}" }
  let(:bucket_location) { "EU" }
  let(:bucket_location_type) { "multi-region" }
  let(:bucket_storage_class) { "DURABLE_REDUCED_AVAILABILITY" }
  let(:bucket_logging_bucket) { "bucket-name-logging" }
  let(:bucket_logging_prefix) { "AccessLog" }
  let(:bucket_website_main) { "index.html" }
  let(:bucket_website_404) { "404.html" }
  let(:bucket_autoclass_enabled) { true }
  let(:bucket_requester_pays) { true }
  let(:bucket_enable_object_retention) { true }
  let(:bucket_cors) { [{ max_age_seconds: 300,
                         origin: ["http://example.org", "https://example.org"],
                         http_method: ["*"],
                         response_header: ["X-My-Custom-Header"] }] }
  let(:bucket_cors_gapi) { bucket_cors.map { |c| Google::Apis::StorageV1::Bucket::CorsConfiguration.new **c } }
  let(:kms_key) { "path/to/encryption_key_name" }
  let(:bucket_retention_period) { 86400 }
  let(:metageneration) { 6 }
  let(:default_credentials) do
    creds = OpenStruct.new empty: true
    def creds.is_a? target
      target == Google::Auth::Credentials
    end
    creds
  end
  let(:default_universe_credentials) do
    client = OpenStruct.new universe_domain: "googleapis.com"
    creds = OpenStruct.new empty: true, client: client
    def creds.is_a? target
      target == Google::Auth::Credentials
    end
    creds
  end

  after do
    Google::Cloud.configure.reset!
  end

  it "defaults to the correct endpoint and universe domain" do
    service = Google::Cloud::Storage::Service.new "my-project", default_credentials
    _(service.universe_domain).must_equal "googleapis.com"
    _(service.service.root_url).must_equal "https://storage.googleapis.com/"
    project = Google::Cloud::Storage::Project.new service
    _(project.universe_domain).must_equal "googleapis.com"
  end

  it "does not set Accept-Encoding gzip header by default" do
    service = Google::Cloud::Storage::Service.new "my-project", default_credentials
    _(service.service.request_options.header["Accept-Encoding"]).must_be :nil?
  end
  
  it "uses the google-apis-core default http adapter by default" do
    service = Google::Cloud::Storage::Service.new "my-project", default_credentials
    if service.service.client_options.respond_to? :adapter
      default_adapter = Google::Apis::ClientOptions.default.adapter
      assert_equal [default_adapter], [service.service.client_options.adapter]
    end
  end

  it "sets http_adapter on one client only" do
    skip "google-apis-core has no adapter option" unless Google::Apis::ClientOptions.method_defined? :adapter

    default_adapter = Google::Apis::ClientOptions.default.adapter
    service = Google::Cloud::Storage::Service.new "my-project", default_credentials, http_adapter: :test
    other = Google::Cloud::Storage::Service.new "my-project", default_credentials

    _(service.service.client_options.adapter).must_equal :test
    assert_equal [default_adapter], [other.service.client_options.adapter]
    assert_equal [default_adapter], [Google::Apis::ClientOptions.default.adapter]
  end

  it "accepts http_adapter in Storage.new, Storage.anonymous, and the configuration" do
    skip "google-apis-core has no adapter option" unless Google::Apis::ClientOptions.method_defined? :adapter

    adapter_of = ->(storage) { storage.service.service.client_options.adapter }

    storage = Google::Cloud::Storage.new project_id: "my-project", credentials: default_credentials,
                                         http_adapter: :test
    _(adapter_of.call(storage)).must_equal :test
    _(adapter_of.call(Google::Cloud::Storage.anonymous(http_adapter: :test))).must_equal :test

    Google::Cloud::Storage.configure { |config| config.http_adapter = :test }
    storage = Google::Cloud::Storage.new project_id: "my-project", credentials: default_credentials
    _(adapter_of.call(storage)).must_equal :test
  end

  it "raises if http_adapter is set and google-apis-core has no adapter option" do
    old_options = Struct.new(*(Google::Apis::ClientOptions.members - [:adapter])).new
    api_service = Google::Cloud::Storage::Service::API::StorageService.new
    api_service.client_options = old_options

    Google::Cloud::Storage::Service::API::StorageService.stub :new, api_service do
      Google::Cloud::Storage::Service.new "my-project", default_credentials
      error = expect do
        Google::Cloud::Storage::Service.new "my-project", default_credentials, http_adapter: :test
      end.must_raise ArgumentError
      _(error.message).must_match(/google-apis-core/)
    end
  end

  it "supports setting a universe domain argument" do
    service = Google::Cloud::Storage::Service.new "my-project", default_credentials, universe_domain: "mydomain1.com"
    _(service.universe_domain).must_equal "mydomain1.com"
    _(service.service.root_url).must_equal "https://storage.mydomain1.com/"
    project = Google::Cloud::Storage::Project.new service
    _(project.universe_domain).must_equal "mydomain1.com"
  end

  it "supports setting a universe domain via environment variable" do
    ENV["GOOGLE_CLOUD_UNIVERSE_DOMAIN"] = "mydomain2.com"
    service = Google::Cloud::Storage::Service.new "my-project", default_credentials
    _(service.universe_domain).must_equal "mydomain2.com"
    _(service.service.root_url).must_equal "https://storage.mydomain2.com/"
    project = Google::Cloud::Storage::Project.new service
    _(project.universe_domain).must_equal "mydomain2.com"
  ensure
    ENV["GOOGLE_CLOUD_UNIVERSE_DOMAIN"] = nil
  end

  it "overrides universe domain with endpoint" do
    service = Google::Cloud::Storage::Service.new "my-project", default_credentials,
                                                  host: "https://storage.example.com/",
                                                  universe_domain: "mydomain3.com"
    _(service.universe_domain).must_equal "mydomain3.com"
    _(service.service.root_url).must_equal "https://storage.example.com/"
    project = Google::Cloud::Storage::Project.new service
    _(project.universe_domain).must_equal "mydomain3.com"
  end

  it "allows credentials with matching universe domain" do
    Google::Cloud::Storage::Service.new "my-project", default_universe_credentials
  end

  it "errors on credentials with non-matching universe domain" do
    expect do
      Google::Cloud::Storage::Service.new "my-project", default_universe_credentials, universe_domain: "wrongdomain.com"
    end.must_raise Google::Cloud::Error
  end

  it "supports setting a universe domain via configuration" do
    Google::Cloud::Storage.configure do |config|
      config.universe_domain = "mydomain4.com"
    end
    service = Google::Cloud::Storage::Service.new "my-project", default_credentials
    _(service.universe_domain).must_equal "mydomain4.com"
    _(service.service.root_url).must_equal "https://storage.mydomain4.com/"
  end

  it "supports setting an endpoint via configuration" do
    Google::Cloud::Storage.configure do |config|
      config.endpoint = "https://storage.mydomain5.com/"
    end
    service = Google::Cloud::Storage::Service.new "my-project", default_credentials
    _(service.universe_domain).must_equal "googleapis.com"
    _(service.service.root_url).must_equal "https://storage.mydomain5.com/"
  end

  describe "Service#root_url" do
    it "returns the default root_url" do
      service = Google::Cloud::Storage::Service.new "my-project", default_credentials
      _(service.root_url).must_equal "https://storage.googleapis.com/"
    end

    it "returns root_url derived from custom universe_domain" do
      service = Google::Cloud::Storage::Service.new "my-project", default_credentials,
                                                    universe_domain: "mydomain1.com"
      _(service.root_url).must_equal "https://storage.mydomain1.com/"
    end

    it "returns custom host over universe_domain" do
      service = Google::Cloud::Storage::Service.new "my-project", default_credentials,
                                                    host: "https://storage.example.com/",
                                                    universe_domain: "mydomain1.com"
      _(service.root_url).must_equal "https://storage.example.com/"
    end
  end

  describe "Service#validated_endpoint" do
    it "lowercases the scheme and host" do
      service = Google::Cloud::Storage::Service.new "my-project", default_credentials, host: "HTTPS://Storage.Example.COM:8443/Prefix/"
      _(service.validated_endpoint).must_equal ["https://storage.example.com:8443/Prefix", "storage.example.com:8443"]
    end

    it "rejects an endpoint with a path when allow_path is false" do
      service = Google::Cloud::Storage::Service.new "my-project", default_credentials, host: "https://proxy.example.com/prefix/"
      _(service.validated_endpoint).must_equal ["https://proxy.example.com/prefix", "proxy.example.com"]
      error = expect { service.validated_endpoint allow_path: false }.must_raise ArgumentError
      _(error.message).must_include "path"
    end

    it "accepts an endpoint without a path when allow_path is false" do
      service = Google::Cloud::Storage::Service.new "my-project", default_credentials, host: "https://storage.example.com///"
      _(service.validated_endpoint(allow_path: false)).must_equal ["https://storage.example.com", "storage.example.com"]
    end

    it "returns base URL without trailing slash and host for HTTP and HTTPS endpoints" do
      {
        "https://storage.example.com/" => ["https://storage.example.com", "storage.example.com"],
        "https://storage.example.com" => ["https://storage.example.com", "storage.example.com"],
        "http://storage.example.com/" => ["http://storage.example.com", "storage.example.com"]
      }.each do |endpoint, expected|
        service = Google::Cloud::Storage::Service.new "my-project", default_credentials, host: endpoint
        _(service.validated_endpoint).must_equal expected
      end
    end

    it "strips multiple trailing slashes" do
      {
        "https://storage.example.com///" => ["https://storage.example.com", "storage.example.com"],
        "https://proxy.example.com:8443/prefix///" => ["https://proxy.example.com:8443/prefix", "proxy.example.com:8443"]
      }.each do |endpoint, expected|
        service = Google::Cloud::Storage::Service.new "my-project", default_credentials, host: endpoint
        _(service.validated_endpoint).must_equal expected
      end
    end

    it "keeps non-default ports in the returned host" do
      {
        "http://localhost:9000/" => ["http://localhost:9000", "localhost:9000"],
        "https://proxy.example.com:8443/prefix/" => ["https://proxy.example.com:8443/prefix", "proxy.example.com:8443"]
      }.each do |endpoint, expected|
        service = Google::Cloud::Storage::Service.new "my-project", default_credentials, host: endpoint
        _(service.validated_endpoint).must_equal expected
      end
    end

    it "omits default ports :80 and :443 from the returned URL and host" do
      {
        "http://localhost:80/" => ["http://localhost", "localhost"],
        "https://storage.example.com:443/" => ["https://storage.example.com", "storage.example.com"]
      }.each do |endpoint, expected|
        service = Google::Cloud::Storage::Service.new "my-project", default_credentials, host: endpoint
        _(service.validated_endpoint).must_equal expected
      end
    end

    it "normalizes empty and leading-zero ports" do
      {
        "https://storage.example.com:/" => ["https://storage.example.com", "storage.example.com"],
        "http://localhost:09000/" => ["http://localhost:9000", "localhost:9000"]
      }.each do |endpoint, expected|
        service = Google::Cloud::Storage::Service.new "my-project", default_credentials, host: endpoint
        _(service.validated_endpoint).must_equal expected
      end
    end

    it "handles Addressable::URI root_url values" do
      service = Google::Cloud::Storage::Service.new "my-project", default_credentials
      service.service.root_url = Addressable::URI.parse "https://storage.example.com:8443/"
      _(service.validated_endpoint).must_equal ["https://storage.example.com:8443", "storage.example.com:8443"]
    end

    [
      "",
      "storage.example.com/",
      "localhost:9000",
      "ftp://example.com/",
      "https://bad host/",
      "https:foo",
      "https://",
      "mailto:foo",
      "https://user:pass@storage.example.com/",
      "https://user@storage.example.com/",
      "https://@storage.example.com/",
      "https://storage.example.com:0/",
      "https://storage.example.com:65536/",
      "https://storage.example.com/?foo=bar",
      "https://storage.example.com/?",
      "https://storage.example.com/#frag",
      "https://storage.example.com/#"
    ].each do |bad_endpoint|
      it "rejects invalid endpoint #{bad_endpoint.inspect}" do
        service = Google::Cloud::Storage::Service.new "my-project", default_credentials, host: bad_endpoint
        error = expect { service.validated_endpoint }.must_raise ArgumentError
        _(error.message).must_include "no userinfo, query, or fragment"
        _(error.message).must_include "https://storage.example.com/"
      end
    end

    it "does not echo sensitive endpoint components in error messages" do
      service = Google::Cloud::Storage::Service.new(
        "my-project",
        default_credentials,
        host: "https://alice:s3cret@storage.example.com/?token=abc123#xyz789"
      )
      error = expect { service.validated_endpoint }.must_raise ArgumentError
      %w[alice s3cret token abc123 xyz789].each do |sensitive|
        _(error.message).wont_include sensitive
      end

      path_service = Google::Cloud::Storage::Service.new(
        "my-project",
        default_credentials,
        host: "https://proxy.example.com/secret-prefix/"
      )
      path_error = expect { path_service.validated_endpoint allow_path: false }.must_raise ArgumentError
      _(path_error.message).wont_include "secret-prefix"
    end
  end

  it "adds custom headers to the request options" do
    headers = {
      "x-goog-1" => 1,
      "x-goog-2" => ["x-goog-", 2]
    }

    storage.add_custom_header "x-goog-3" , "x-goog-3, x-goog-3"
    storage.add_custom_header "x-goog-4" , ["x-goog-4", "x-goog-4"]
    storage.add_custom_headers headers

    headers["x-goog-3"] = "x-goog-3, x-goog-3"
    headers["x-goog-4"] = ["x-goog-4", "x-goog-4"]
    headers.each do |key, value|
      _(storage.service.service.request_options.header[key]).must_equal value
    end
  end

  it "gets and memoizes its service_account_email" do
    mock = Minitest::Mock.new
    mock.expect :get_project_service_account, service_account_resp, [project]
    storage.service.mocked_service = mock

    _(storage.service_account_email).must_equal email
    _(storage.service_account_email).must_equal email # memoized, no request

    mock.verify
  end

  it "creates a bucket" do
    mock = Minitest::Mock.new
    created_bucket = create_bucket_gapi bucket_name
    resp_bucket = bucket_with_location created_bucket
    mock.expect :insert_bucket, resp_bucket, [project, created_bucket], predefined_acl: nil, predefined_default_object_acl: nil, user_project: nil, enable_object_retention: nil, projection: nil, options: {}
    storage.service.mocked_service = mock

    bucket = storage.create_bucket bucket_name

    mock.verify

    _(bucket).must_be_kind_of Google::Cloud::Storage::Bucket
    _(bucket.name).must_equal bucket_name
    _(bucket.location_type).must_equal bucket_location_type
  end

  it "creates a bucket with location" do
    mock = Minitest::Mock.new
    created_bucket = create_bucket_gapi bucket_name, location: bucket_location
    resp_bucket = bucket_with_location created_bucket
    mock.expect :insert_bucket, resp_bucket, [project, created_bucket], predefined_acl: nil, predefined_default_object_acl: nil, user_project: nil, enable_object_retention: nil, projection: nil, options: {}
    storage.service.mocked_service = mock

    bucket = storage.create_bucket bucket_name, location: bucket_location

    mock.verify

    _(bucket).must_be_kind_of Google::Cloud::Storage::Bucket
    _(bucket.name).must_equal bucket_name
    _(bucket.location).must_equal bucket_location
    _(bucket.location_type).must_equal bucket_location_type
  end

  it "creates a bucket with autoclass config" do
    mock = Minitest::Mock.new
    created_bucket = create_bucket_gapi bucket_name, autoclass_enabled: bucket_autoclass_enabled
    resp_bucket = bucket_with_location created_bucket
    mock.expect :insert_bucket, resp_bucket, [project, created_bucket], predefined_acl: nil, predefined_default_object_acl: nil, user_project: nil, enable_object_retention: nil, projection: nil, options: {}
    storage.service.mocked_service = mock

    bucket = storage.create_bucket bucket_name, autoclass_enabled: bucket_autoclass_enabled

    mock.verify

    _(bucket).must_be_kind_of Google::Cloud::Storage::Bucket
    _(bucket.name).must_equal bucket_name
    _(bucket.autoclass_enabled).must_equal bucket_autoclass_enabled
  end

  it "creates a bucket with storage_class" do
    mock = Minitest::Mock.new
    created_bucket = create_bucket_gapi bucket_name, storage_class: bucket_storage_class
    resp_bucket = bucket_with_location created_bucket
    mock.expect :insert_bucket, resp_bucket, [project, created_bucket], predefined_acl: nil, predefined_default_object_acl: nil, user_project: nil, enable_object_retention: nil, projection: nil, options: {}
    storage.service.mocked_service = mock

    bucket = storage.create_bucket bucket_name, storage_class: bucket_storage_class

    mock.verify

    _(bucket).must_be_kind_of Google::Cloud::Storage::Bucket
    _(bucket.name).must_equal bucket_name
    _(bucket.storage_class).must_equal bucket_storage_class
  end

  it "creates a bucket with versioning" do
    mock = Minitest::Mock.new
    created_bucket = create_bucket_gapi bucket_name, versioning: Google::Apis::StorageV1::Bucket::Versioning.new(enabled: true)
    resp_bucket = bucket_with_location created_bucket
    mock.expect :insert_bucket, resp_bucket, [project, created_bucket], predefined_acl: nil, predefined_default_object_acl: nil, user_project: nil, enable_object_retention: nil, projection: nil, options: {}
    storage.service.mocked_service = mock

    bucket = storage.create_bucket bucket_name, versioning: true

    mock.verify

    _(bucket).must_be_kind_of Google::Cloud::Storage::Bucket
    _(bucket.name).must_equal bucket_name
    _(bucket.versioning?).must_equal true
  end

  it "creates a bucket with logging bucket and prefix" do
    mock = Minitest::Mock.new
    created_bucket = create_bucket_gapi bucket_name, logging: Google::Apis::StorageV1::Bucket::Logging.new(log_bucket: bucket_logging_bucket, log_object_prefix: bucket_logging_prefix)
    resp_bucket = bucket_with_location created_bucket
    mock.expect :insert_bucket, resp_bucket, [project, created_bucket], predefined_acl: nil, predefined_default_object_acl: nil, user_project: nil, enable_object_retention: nil, projection: nil, options: {}
    storage.service.mocked_service = mock

    bucket = storage.create_bucket bucket_name, logging_bucket: bucket_logging_bucket, logging_prefix: bucket_logging_prefix

    mock.verify

    _(bucket).must_be_kind_of Google::Cloud::Storage::Bucket
    _(bucket.name).must_equal bucket_name
    _(bucket.logging_bucket).must_equal bucket_logging_bucket
    _(bucket.logging_prefix).must_equal bucket_logging_prefix
  end

  it "creates a bucket with website main and 404" do
    mock = Minitest::Mock.new
    created_bucket = create_bucket_gapi bucket_name, website: Google::Apis::StorageV1::Bucket::Website.new(main_page_suffix: bucket_website_main, not_found_page: bucket_website_404)
    resp_bucket = bucket_with_location created_bucket
    mock.expect :insert_bucket, resp_bucket, [project, created_bucket], predefined_acl: nil, predefined_default_object_acl: nil, user_project: nil, enable_object_retention: nil, projection: nil, options: {}
    storage.service.mocked_service = mock

    bucket = storage.create_bucket bucket_name, website_main: bucket_website_main, website_404: bucket_website_404

    mock.verify

    _(bucket).must_be_kind_of Google::Cloud::Storage::Bucket
    _(bucket.name).must_equal bucket_name
    _(bucket.website_main).must_equal bucket_website_main
    _(bucket.website_404).must_equal bucket_website_404
  end

  it "creates a bucket with requester pays" do
    mock = Minitest::Mock.new
    created_bucket = create_bucket_gapi bucket_name, billing: Google::Apis::StorageV1::Bucket::Billing.new(requester_pays: bucket_requester_pays)
    resp_bucket = bucket_with_location created_bucket
    mock.expect :insert_bucket, resp_bucket, [project, created_bucket], predefined_acl: nil, predefined_default_object_acl: nil, user_project: nil, enable_object_retention: nil, projection: nil, options: {}
    storage.service.mocked_service = mock

    bucket = storage.create_bucket bucket_name do |b|
      b.requester_pays = bucket_requester_pays
    end

    mock.verify

    _(bucket).must_be_kind_of Google::Cloud::Storage::Bucket
    _(bucket.name).must_equal bucket_name
    _(bucket.requester_pays).must_equal bucket_requester_pays
  end

  it "creates a bucket with requester pays and user_project set to true" do
    mock = Minitest::Mock.new
    created_bucket = create_bucket_gapi bucket_name, billing: Google::Apis::StorageV1::Bucket::Billing.new(requester_pays: bucket_requester_pays)
    resp_bucket = bucket_with_location created_bucket
    mock.expect :insert_bucket, resp_bucket, [project, created_bucket], predefined_acl: nil, predefined_default_object_acl: nil, user_project: "test", enable_object_retention: nil, projection: nil, options: {}
    storage.service.mocked_service = mock

    bucket = storage.create_bucket bucket_name, user_project: true do |b|
      b.requester_pays = bucket_requester_pays
    end

    mock.verify

    _(bucket).must_be_kind_of Google::Cloud::Storage::Bucket
    _(bucket.name).must_equal bucket_name
    _(bucket.requester_pays).must_equal bucket_requester_pays
    _(bucket.user_project).must_equal true
  end

  it "creates a bucket with requester pays and user_project set to another project ID" do
    mock = Minitest::Mock.new
    created_bucket = create_bucket_gapi bucket_name, billing: Google::Apis::StorageV1::Bucket::Billing.new(requester_pays: bucket_requester_pays)
    resp_bucket = bucket_with_location created_bucket
    mock.expect :insert_bucket, resp_bucket, [project, created_bucket], predefined_acl: nil, predefined_default_object_acl: nil, user_project: "my-other-project", enable_object_retention: nil, projection: nil, options: {}
    storage.service.mocked_service = mock

    bucket = storage.create_bucket bucket_name, user_project: "my-other-project" do |b|
      b.requester_pays = bucket_requester_pays
    end

    mock.verify

    _(bucket).must_be_kind_of Google::Cloud::Storage::Bucket
    _(bucket.name).must_equal bucket_name
    _(bucket.requester_pays).must_equal bucket_requester_pays
    _(bucket.user_project).must_equal "my-other-project"
  end

  it "creates a bucket with block CORS" do
    mock = Minitest::Mock.new
    created_bucket = create_bucket_gapi bucket_name, cors: bucket_cors_gapi
    resp_bucket = bucket_with_location created_bucket
    mock.expect :insert_bucket, resp_bucket, [project, created_bucket], predefined_acl: nil, predefined_default_object_acl: nil, user_project: nil, enable_object_retention: nil, projection: nil, options: {}

    storage.service.mocked_service = mock

    bucket = storage.create_bucket bucket_name do |b|
      b.cors.add_rule ["http://example.org", "https://example.org"],
                       "*",
                       headers: "X-My-Custom-Header",
                       max_age: 300
    end

    mock.verify

    _(bucket).must_be_kind_of Google::Cloud::Storage::Bucket
    _(bucket.name).must_equal bucket_name
    _(bucket.cors.class).must_equal Google::Cloud::Storage::Bucket::Cors
  end

  it "creates a bucket with block lifecycle (Object Lifecycle Management)" do
    mock = Minitest::Mock.new
    created_bucket = create_bucket_gapi bucket_name, lifecycle: lifecycle_gapi(lifecycle_rule_gapi("SetStorageClass", storage_class: "NEARLINE", age: 32))
    resp_bucket = bucket_with_location created_bucket
    mock.expect :insert_bucket, resp_bucket, [project, created_bucket], predefined_acl: nil, predefined_default_object_acl: nil, user_project: nil, enable_object_retention: nil, projection: nil, options: {}

    storage.service.mocked_service = mock

    bucket = storage.create_bucket bucket_name do |b|
      b.lifecycle.add_set_storage_class_rule "NEARLINE", age: 32
    end

    mock.verify

    _(bucket).must_be_kind_of Google::Cloud::Storage::Bucket
    _(bucket.name).must_equal bucket_name
    _(bucket.lifecycle.class).must_equal Google::Cloud::Storage::Bucket::Lifecycle
  end

  it "creates a bucket with block labels" do
    mock = Minitest::Mock.new
    created_bucket = create_bucket_gapi bucket_name
    created_bucket.labels = { "env" => "production", "foo" => "bar" }
    resp_bucket = bucket_with_location created_bucket
    mock.expect :insert_bucket, resp_bucket, [project, created_bucket], predefined_acl: nil, predefined_default_object_acl: nil, user_project: nil, enable_object_retention: nil, projection: nil, options: {}

    storage.service.mocked_service = mock

    bucket = storage.create_bucket bucket_name do |b|
      _(b.labels).must_equal Hash.new
      b.labels = { "env" => "production" }
      b.labels["foo"] = "bar"
    end

    mock.verify

    _(bucket).must_be_kind_of Google::Cloud::Storage::Bucket
    _(bucket.name).must_equal bucket_name
    _(bucket.cors.class).must_equal Google::Cloud::Storage::Bucket::Cors
  end

  it "creates a bucket with block encryption" do
    mock = Minitest::Mock.new
    created_bucket = create_bucket_gapi bucket_name
    created_bucket.encryption = encryption_gapi(key_name: kms_key)
    resp_bucket = bucket_with_location created_bucket
    mock.expect :insert_bucket, resp_bucket, [project, created_bucket], predefined_acl: nil, predefined_default_object_acl: nil, user_project: nil, enable_object_retention: nil, projection: nil, options: {}

    storage.service.mocked_service = mock

    bucket = storage.create_bucket bucket_name do |b|
      b.default_kms_key = kms_key
    end

    mock.verify

    _(bucket).must_be_kind_of Google::Cloud::Storage::Bucket
    _(bucket.default_kms_key).wont_be :nil?
    _(bucket.default_kms_key).must_be_kind_of String
    _(bucket.default_kms_key).must_equal kms_key
  end

  it "creates a bucket with predefined acl" do
    mock = Minitest::Mock.new
    created_bucket = create_bucket_gapi bucket_name
    resp_bucket = bucket_with_location created_bucket
    mock.expect :insert_bucket, resp_bucket, [project, created_bucket], predefined_acl: "private", predefined_default_object_acl: nil, user_project: nil, enable_object_retention: nil, projection: nil, options: {}
    storage.service.mocked_service = mock

    bucket = storage.create_bucket bucket_name, acl: "private"

    mock.verify

    _(bucket).must_be_kind_of Google::Cloud::Storage::Bucket
    _(bucket.name).must_equal bucket_name
  end

  it "creates a bucket with predefined acl alias" do
    mock = Minitest::Mock.new
    created_bucket = create_bucket_gapi bucket_name
    resp_bucket = bucket_with_location created_bucket
    mock.expect :insert_bucket, resp_bucket, [project, created_bucket], predefined_acl: "publicRead", predefined_default_object_acl: nil, user_project: nil, enable_object_retention: nil, projection: nil, options: {}
    storage.service.mocked_service = mock

    bucket = storage.create_bucket bucket_name, acl: :public

    mock.verify

    _(bucket).must_be_kind_of Google::Cloud::Storage::Bucket
    _(bucket.name).must_equal bucket_name
  end

  it "creates a bucket with predefined default acl" do
    mock = Minitest::Mock.new
    created_bucket = create_bucket_gapi bucket_name
    resp_bucket = bucket_with_location created_bucket
    mock.expect :insert_bucket, resp_bucket, [project, created_bucket], predefined_acl: nil, predefined_default_object_acl: "private", user_project: nil, enable_object_retention: nil, projection: nil, options: {}
    storage.service.mocked_service = mock

    bucket = storage.create_bucket bucket_name, default_acl: :private

    mock.verify

    _(bucket).must_be_kind_of Google::Cloud::Storage::Bucket
    _(bucket.name).must_equal bucket_name
  end

  it "creates a bucket with predefined default acl alias" do
    mock = Minitest::Mock.new
    created_bucket = create_bucket_gapi bucket_name
    resp_bucket = bucket_with_location created_bucket
    mock.expect :insert_bucket, resp_bucket, [project, created_bucket], predefined_acl: nil, predefined_default_object_acl: "publicRead", user_project: nil, enable_object_retention: nil, projection: nil, options: {}
    storage.service.mocked_service = mock

    bucket = storage.create_bucket bucket_name, default_acl: "public"

    mock.verify

    _(bucket).must_be_kind_of Google::Cloud::Storage::Bucket
    _(bucket.name).must_equal bucket_name
  end

  it "creates a bucket with predefined default acl owner alias" do
    mock = Minitest::Mock.new
    created_bucket = create_bucket_gapi bucket_name
    resp_bucket = bucket_with_location created_bucket
    mock.expect :insert_bucket, resp_bucket, [project, created_bucket], predefined_acl: nil, predefined_default_object_acl: "bucketOwnerFullControl", user_project: nil, enable_object_retention: nil, projection: nil, options: {}
    storage.service.mocked_service = mock

    bucket = storage.create_bucket bucket_name, default_acl: :owner_full

    mock.verify

    _(bucket).must_be_kind_of Google::Cloud::Storage::Bucket
    _(bucket.name).must_equal bucket_name
  end

  it "creates a bucket with retention_period" do
    mock = Minitest::Mock.new

    created_bucket = create_bucket_gapi bucket_name
    created_bucket.retention_policy = Google::Apis::StorageV1::Bucket::RetentionPolicy.new(
      retention_period: bucket_retention_period
    )
    resp_bucket = bucket_with_location created_bucket
    bucket_retention_effective_at = Time.now
    resp_bucket.retention_policy = Google::Apis::StorageV1::Bucket::RetentionPolicy.new(
        retention_period: bucket_retention_period,
        effective_time: bucket_retention_effective_at
    )
    mock.expect :insert_bucket, resp_bucket, [project, created_bucket], predefined_acl: nil, predefined_default_object_acl: nil, user_project: nil, enable_object_retention: nil, projection: nil, options: {}

    storage.service.mocked_service = mock

    bucket = storage.create_bucket bucket_name do |b|
      b.retention_period = bucket_retention_period
    end

    mock.verify

    _(bucket.retention_period).must_equal bucket_retention_period
    _(bucket.retention_effective_at).must_be_within_delta bucket_retention_effective_at
    _(bucket.retention_policy_locked?).must_equal false
    _(bucket.default_event_based_hold?).must_equal false
  end

  it "creates a bucket with object retention enabled" do
    mock = Minitest::Mock.new

    created_bucket = create_bucket_gapi bucket_name
    resp_bucket = bucket_with_location created_bucket
    resp_bucket.object_retention = object_retention_param bucket_enable_object_retention

    mock.expect :insert_bucket, resp_bucket, [project, created_bucket], predefined_acl: nil,
                  predefined_default_object_acl: nil, user_project: nil,
                  enable_object_retention: bucket_enable_object_retention,
                  projection: nil, options: {}

    storage.service.mocked_service = mock

    bucket = storage.create_bucket bucket_name, enable_object_retention: bucket_enable_object_retention

    mock.verify

    _(bucket.object_retention).must_be_kind_of Google::Apis::StorageV1::Bucket::ObjectRetention
    _(bucket.object_retention.mode).must_equal "Enabled"
  end

  it "creates a bucket with default_event_based_hold" do
    mock = Minitest::Mock.new
    created_bucket = create_bucket_gapi bucket_name
    created_bucket.default_event_based_hold = true
    resp_bucket = bucket_with_location created_bucket
    mock.expect :insert_bucket, resp_bucket, [project, created_bucket], predefined_acl: nil, predefined_default_object_acl: nil, user_project: nil, enable_object_retention: nil, projection: nil, options: {}

    storage.service.mocked_service = mock

    bucket = storage.create_bucket bucket_name do |b|
      b.default_event_based_hold = true
    end

    mock.verify

    _(bucket.retention_period).must_be :nil?
    _(bucket.retention_effective_at).must_be :nil?
    _(bucket.retention_policy_locked?).must_equal false
    _(bucket.default_event_based_hold?).must_equal true
  end

  it "creates a bucket with rpo" do
    mock = Minitest::Mock.new
    created_bucket = create_bucket_gapi bucket_name
    created_bucket.rpo = "ASYNC_TURBO"
    resp_bucket = bucket_with_location created_bucket, location_type: "dual-region"

    mock.expect :insert_bucket, resp_bucket, [project, created_bucket], predefined_acl: nil, predefined_default_object_acl: nil, user_project: nil, enable_object_retention: nil, projection: nil, options: {}
    storage.service.mocked_service = mock

    bucket = storage.create_bucket bucket_name do |b|
      b.rpo= :ASYNC_TURBO
    end

    mock.verify

    _(bucket).must_be_kind_of Google::Cloud::Storage::Bucket
    _(bucket.rpo).wont_be :nil?
    _(bucket.rpo).must_be_kind_of String
    _(bucket.rpo).must_equal "ASYNC_TURBO"
  end

  it "created a bucket with HNS enabled" do
    mock = Minitest::Mock.new
    created_bucket = create_bucket_gapi bucket_name
    created_bucket.hierarchical_namespace = hierarchical_namespace_object
    resp_bucket = bucket_with_location created_bucket

    mock.expect :insert_bucket, resp_bucket, [project, created_bucket], predefined_acl: nil, predefined_default_object_acl: nil, user_project: nil, enable_object_retention: nil, projection: nil, options: {}
    storage.service.mocked_service = mock

    bucket = storage.create_bucket bucket_name do |b|
      b.hierarchical_namespace = { enabled: true }
    end

    mock.verify

    _(bucket).must_be_kind_of Google::Cloud::Storage::Bucket
    _(bucket.hierarchical_namespace).wont_be_nil
    _(bucket.hierarchical_namespace.enabled).must_equal true
  end

  it "creates a bucket with HNS disabled" do
    mock = Minitest::Mock.new
    created_bucket = create_bucket_gapi bucket_name
    created_bucket.hierarchical_namespace = { enabled: false }
    resp_bucket = bucket_with_location created_bucket

    mock.expect :insert_bucket, resp_bucket, [project, created_bucket], predefined_acl: nil, predefined_default_object_acl: nil, user_project: nil, enable_object_retention: nil, projection: nil, options: {}
    storage.service.mocked_service = mock

    bucket = storage.create_bucket bucket_name, hierarchical_namespace: { enabled: false }
    mock.verify

    _(bucket).must_be_kind_of Google::Cloud::Storage::Bucket
    _(bucket.hierarchical_namespace).wont_be_nil
    _(bucket.hierarchical_namespace[:enabled]).must_equal false
  end

  it "creates a bucket with ip_filter" do
    mock = Minitest::Mock.new
    created_bucket = create_bucket_gapi bucket_name
    ip_filter_hash = {
      "mode" => "Disabled",
      "publicNetworkSource" => {
        "allowedIpCidrRanges" => ["0.0.0.0/0", "::/0"]
      }
    }
    ip_filter_gapi = Google::Apis::StorageV1::Bucket::IpFilter.from_json ip_filter_hash.to_json
    created_bucket.ip_filter = ip_filter_gapi
    resp_bucket = bucket_with_location created_bucket

    mock.expect :insert_bucket, resp_bucket, [project, created_bucket], predefined_acl: nil, predefined_default_object_acl: nil, user_project: nil, enable_object_retention: nil, projection: nil, options: {}
    storage.service.mocked_service = mock

    bucket = storage.create_bucket bucket_name, ip_filter: {
      mode: "Disabled",
      public_network_source: {
        allowed_ip_cidr_ranges: ["0.0.0.0/0", "::/0"]
      }
    }
    mock.verify

    _(bucket).must_be_kind_of Google::Cloud::Storage::Bucket
    _(bucket.ip_filter).wont_be_nil
    _(bucket.ip_filter.mode).must_equal "Disabled"
    _(bucket.ip_filter.public_network_source.allowed_ip_cidr_ranges).must_equal ["0.0.0.0/0", "::/0"]
  end

  it "creates a bucket with block ip_filter" do
    mock = Minitest::Mock.new
    created_bucket = create_bucket_gapi bucket_name
    ip_filter_hash = {
      "mode" => "Disabled",
      "publicNetworkSource" => {
        "allowedIpCidrRanges" => ["0.0.0.0/0", "::/0"]
      }
    }
    ip_filter_gapi = Google::Apis::StorageV1::Bucket::IpFilter.from_json ip_filter_hash.to_json
    created_bucket.ip_filter = ip_filter_gapi
    resp_bucket = bucket_with_location created_bucket

    mock.expect :insert_bucket, resp_bucket, [project, created_bucket], predefined_acl: nil, predefined_default_object_acl: nil, user_project: nil, enable_object_retention: nil, projection: nil, options: {}
    storage.service.mocked_service = mock

    bucket = storage.create_bucket bucket_name do |b|
      b.ip_filter = {
        mode: "Disabled",
        public_network_source: {
          allowed_ip_cidr_ranges: ["0.0.0.0/0", "::/0"]
        }
      }
    end
    mock.verify

    _(bucket).must_be_kind_of Google::Cloud::Storage::Bucket
    _(bucket.ip_filter).wont_be_nil
    _(bucket.ip_filter.mode).must_equal "Disabled"
    _(bucket.ip_filter.public_network_source.allowed_ip_cidr_ranges).must_equal ["0.0.0.0/0", "::/0"]
  end

  it "raises when creating a bucket with a blank name" do
    bucket_name = ""

    stub = Object.new
    def stub.insert_bucket *args
      raise Google::Apis::ClientError.new("invalid argument", status_code: 400)
    end
    storage.service.mocked_service = stub

    assert_raises Google::Cloud::InvalidArgumentError do
      storage.create_bucket bucket_name
    end
  end

  it "lists buckets" do
    num_buckets = 3

    mock = Minitest::Mock.new
    mock.expect :list_buckets, list_buckets_gapi(num_buckets), [project], prefix: nil, page_token: nil, max_results: nil, user_project: nil, soft_deleted: nil, return_partial_success: nil, projection: nil, options: {}

    storage.service.mocked_service = mock

    buckets = storage.buckets

    mock.verify

    _(buckets.size).must_equal num_buckets
    bucket = buckets.first
    _(bucket).must_be_kind_of Google::Cloud::Storage::Bucket
    _(bucket.location_type).must_equal "multi-region"
  end

  it "lists buckets with find_buckets alias" do
    num_buckets = 3

    mock = Minitest::Mock.new
    mock.expect :list_buckets, list_buckets_gapi(num_buckets), [project], prefix: nil, page_token: nil, max_results: nil, user_project: nil, soft_deleted: nil,return_partial_success: nil, projection: nil, options: {}

    storage.service.mocked_service = mock

    buckets = storage.find_buckets

    mock.verify

    _(buckets.size).must_equal num_buckets
  end

  it "lists deleted buckets" do
    num_buckets = 3
    soft_deleted= true

    mock = Minitest::Mock.new
    mock.expect :list_buckets, list_buckets_gapi(num_buckets,"next_page_token",soft_deleted), [project], prefix: nil, page_token: nil,
    max_results: nil, user_project: nil, soft_deleted: true,
    return_partial_success: nil, projection: nil, options: {}

    storage.service.mocked_service = mock
    buckets = storage.buckets soft_deleted: true

    mock.verify

    _(buckets.size).must_equal num_buckets
    bucket = buckets.first
    _(bucket).must_be_kind_of Google::Cloud::Storage::Bucket
    _(bucket.generation).wont_be_nil
    _(bucket.hard_delete_time).wont_be_nil
    _(bucket.soft_delete_time).wont_be_nil
  end

  it "paginates buckets" do
    mock = Minitest::Mock.new
    mock.expect :list_buckets, list_buckets_gapi(3, "next_page_token"), [project], prefix: nil, page_token: nil, max_results: nil, user_project: nil, soft_deleted: nil, return_partial_success: nil, projection: nil, options: {}
    mock.expect :list_buckets, list_buckets_gapi(2), [project], prefix: nil, page_token: "next_page_token", max_results: nil, user_project: nil, soft_deleted: nil, return_partial_success: nil, projection: nil, options: {}

    storage.service.mocked_service = mock

    first_buckets = storage.buckets
    second_buckets = storage.buckets token: first_buckets.token

    mock.verify

    _(first_buckets.count).must_equal 3
    _(first_buckets.token).wont_be :nil?
    _(first_buckets.token).must_equal "next_page_token"

    _(second_buckets.count).must_equal 2
    _(second_buckets.token).must_be :nil?
  end

  it "paginates buckets with max set" do
    mock = Minitest::Mock.new
    mock.expect :list_buckets, list_buckets_gapi(3, "next_page_token"), [project], prefix: nil, page_token: nil, max_results: 3, user_project: nil, soft_deleted: nil,return_partial_success: nil, projection: nil, options: {}
    mock.expect :list_buckets, list_buckets_gapi(2), [project], prefix: nil, page_token: "next_page_token", max_results: 3, user_project: nil, soft_deleted: nil,return_partial_success: nil, projection: nil, options: {}

    storage.service.mocked_service = mock

    first_buckets = storage.buckets max: 3
    second_buckets = storage.buckets token: first_buckets.token,  max: 3

    mock.verify

    _(first_buckets.count).must_equal 3
    _(first_buckets.token).wont_be :nil?
    _(first_buckets.token).must_equal "next_page_token"

    _(second_buckets.count).must_equal 2
    _(second_buckets.token).must_be :nil?
  end

  it "paginates buckets without max set" do
    num_buckets = 3

    mock = Minitest::Mock.new
    mock.expect :list_buckets, list_buckets_gapi(3, "next_page_token"), [project], prefix: nil, page_token: nil, max_results: nil, user_project: nil, soft_deleted: nil, return_partial_success: nil, projection: nil, options: {}

    storage.service.mocked_service = mock

    buckets = storage.buckets

    mock.verify

    _(buckets.size).must_equal num_buckets

    _(buckets.count).must_equal 3
    _(buckets.token).wont_be :nil?
    _(buckets.token).must_equal "next_page_token"
  end

  it "paginates buckets with next? and next" do
    mock = Minitest::Mock.new
    mock.expect :list_buckets, list_buckets_gapi(3, "next_page_token"), [project], prefix: nil, page_token: nil, max_results: nil, user_project: nil, soft_deleted: nil, return_partial_success: nil, projection: nil, options: {}
    mock.expect :list_buckets, list_buckets_gapi(2), [project], prefix: nil, page_token: "next_page_token", max_results: nil, user_project: nil, soft_deleted: nil, return_partial_success: nil, projection: nil, options: {}

    storage.service.mocked_service = mock

    first_buckets = storage.buckets
    second_buckets = first_buckets.next

    mock.verify

    _(first_buckets.count).must_equal 3
    _(first_buckets.next?).must_equal true

    _(second_buckets.count).must_equal 2
    _(second_buckets.next?).must_equal false
  end

  it "paginates buckets with next? and next and max set" do
    mock = Minitest::Mock.new
    mock.expect :list_buckets, list_buckets_gapi(3, "next_page_token"), [project], prefix: nil, page_token: nil, max_results: 3, user_project: nil, soft_deleted: nil, return_partial_success: nil, projection: nil, options: {}
    mock.expect :list_buckets, list_buckets_gapi(2), [project], prefix: nil, page_token: "next_page_token", max_results: 3, user_project: nil, soft_deleted: nil, return_partial_success: nil, projection: nil, options: {}

    storage.service.mocked_service = mock

    first_buckets = storage.buckets max: 3
    second_buckets = first_buckets.next

    mock.verify

    _(first_buckets.count).must_equal 3
    _(first_buckets.next?).must_equal true

    _(second_buckets.count).must_equal 2
    _(second_buckets.next?).must_equal false
  end

  it "paginates buckets with all" do
    mock = Minitest::Mock.new
    mock.expect :list_buckets, list_buckets_gapi(3, "next_page_token"), [project], prefix: nil, page_token: nil, max_results: nil, user_project: nil, soft_deleted: nil, return_partial_success: nil, projection: nil, options: {}
    mock.expect :list_buckets, list_buckets_gapi(2), [project], prefix: nil, page_token: "next_page_token", max_results: nil, user_project: nil, soft_deleted: nil, return_partial_success: nil, projection: nil, options: {}

    storage.service.mocked_service = mock

    buckets = storage.buckets.all.to_a

    mock.verify

    _(buckets.count).must_equal 5
  end

  it "paginates buckets with all and max set" do
    mock = Minitest::Mock.new
    mock.expect :list_buckets, list_buckets_gapi(3, "next_page_token"), [project], prefix: nil, page_token: nil, max_results: 3, user_project: nil, soft_deleted: nil, return_partial_success: nil, projection: nil, options: {}
    mock.expect :list_buckets, list_buckets_gapi(2), [project], prefix: nil, page_token: "next_page_token", max_results: 3, user_project: nil, soft_deleted: nil, return_partial_success: nil, projection: nil, options: {}

    storage.service.mocked_service = mock

    buckets = storage.buckets(max: 3).all.to_a

    mock.verify

    _(buckets.count).must_equal 5
  end

  it "iterates buckets with all using Enumerator" do
    mock = Minitest::Mock.new
    mock.expect :list_buckets, list_buckets_gapi(3, "next_page_token"), [project], prefix: nil, page_token: nil, max_results: nil, user_project: nil, soft_deleted: nil, return_partial_success: nil, projection: nil, options: {}
    mock.expect :list_buckets, list_buckets_gapi(3, "second_page_token"), [project], prefix: nil, page_token: "next_page_token", max_results: nil, user_project: nil, soft_deleted: nil, return_partial_success: nil, projection: nil, options: {}

    storage.service.mocked_service = mock

    buckets = storage.buckets.all.take(5)

    mock.verify

    _(buckets.count).must_equal 5
  end

  it "iterates buckets with all and request_limit set" do
    mock = Minitest::Mock.new
    mock.expect :list_buckets, list_buckets_gapi(3, "next_page_token"), [project], prefix: nil, page_token: nil, max_results: nil, user_project: nil, soft_deleted: nil, return_partial_success: nil, projection: nil, options: {}
    mock.expect :list_buckets, list_buckets_gapi(3, "second_page_token"), [project], prefix: nil, page_token: "next_page_token", max_results: nil, user_project: nil,soft_deleted: nil, return_partial_success: nil, projection: nil, options: {}

    storage.service.mocked_service = mock

    buckets = storage.buckets.all(request_limit: 1).to_a

    mock.verify

    _(buckets.count).must_equal 6
  end

  it "iterates buckets with all and user_project set to true" do
    mock = Minitest::Mock.new
    mock.expect :list_buckets, list_buckets_gapi(3, "next_page_token"), [project], prefix: nil, page_token: nil, max_results: nil, user_project: "test", soft_deleted: nil, return_partial_success: nil, projection: nil, options: {}
    mock.expect :list_buckets, list_buckets_gapi(3, "second_page_token"), [project], prefix: nil, page_token: "next_page_token", max_results: nil, user_project: "test", soft_deleted: nil, return_partial_success: nil, projection: nil, options: {}

    storage.service.mocked_service = mock

    buckets = storage.buckets(user_project: true).all(request_limit: 1).to_a

    mock.verify

    _(buckets.count).must_equal 6
    _(buckets.first.user_project).must_equal true
  end

  it "iterates buckets with all and user_project set to another project ID" do
    mock = Minitest::Mock.new
    mock.expect :list_buckets, list_buckets_gapi(3, "next_page_token"), [project], prefix: nil, page_token: nil, max_results: nil, user_project: "my-other-project", soft_deleted: nil, return_partial_success: nil, projection: nil, options: {}
    mock.expect :list_buckets, list_buckets_gapi(3, "second_page_token"), [project], prefix: nil, page_token: "next_page_token", max_results: nil, user_project: "my-other-project", soft_deleted: nil, return_partial_success: nil, projection: nil, options: {}

    storage.service.mocked_service = mock

    buckets = storage.buckets(user_project: "my-other-project").all(request_limit: 1).to_a

    mock.verify

    _(buckets.count).must_equal 6
    _(buckets.first.user_project).must_equal "my-other-project"
  end

  it "finds a bucket" do
    bucket_name = "found-bucket"

    mock = Minitest::Mock.new
    mock.expect :get_bucket, find_bucket_gapi(bucket_name), [bucket_name], **get_bucket_args

    storage.service.mocked_service = mock

    bucket = storage.bucket bucket_name

    mock.verify

    _(bucket.name).must_equal bucket_name
    _(bucket).wont_be :lazy?
  end

  it "finds a deleted bucket" do
    bucket_name = "found-bucket"
    generation = 1_733_393_981_548_601_746
    soft_deleted= true

    mock = Minitest::Mock.new
    mock.expect :get_bucket, find_bucket_gapi(bucket_name, soft_deleted),
                [bucket_name], **get_bucket_args(soft_deleted: soft_deleted, generation: generation)

    storage.service.mocked_service = mock
    bucket = storage.bucket bucket_name, soft_deleted: soft_deleted, generation: generation

    mock.verify

    _(bucket.name).must_equal bucket_name
    _(bucket.generation).must_equal generation
    _(bucket.soft_delete_time).wont_be_nil
    _(bucket.hard_delete_time).wont_be_nil

    _(bucket).wont_be :lazy?
  end

  it "restores a deleted bucket" do
    bucket_name = "found-bucket"
    generation = 1_733_393_981_548_601_746

    mock = Minitest::Mock.new
    mock.expect :restore_bucket, restored_bucket_gapi(bucket_name),
                [bucket_name, generation], options: {}

    storage.service.mocked_service = mock
    bucket = storage.restore_bucket bucket_name, generation
    mock.verify
    _(bucket.name).must_equal bucket_name
    _(bucket.generation).must_equal generation
  end

  it "finds a bucket with find_bucket alias" do
    bucket_name = "found-bucket"

    mock = Minitest::Mock.new
    mock.expect :get_bucket, find_bucket_gapi(bucket_name), [bucket_name], **get_bucket_args

    storage.service.mocked_service = mock

    bucket = storage.find_bucket bucket_name

    mock.verify

    _(bucket.name).must_equal bucket_name
    _(bucket).wont_be :lazy?
  end

  it "finds a bucket with if_metageneration_match set to a metageneration" do
    bucket_name = "found-bucket"

    mock = Minitest::Mock.new
    mock.expect :get_bucket, find_bucket_gapi(bucket_name), [bucket_name], **get_bucket_args(if_metageneration_match: metageneration)

    storage.service.mocked_service = mock

    bucket = storage.bucket bucket_name, if_metageneration_match: metageneration

    mock.verify

    _(bucket.name).must_equal bucket_name
    _(bucket).wont_be :lazy?
  end

  it "finds a bucket with if_metageneration_not_match set to a metageneration" do
    bucket_name = "found-bucket"

    mock = Minitest::Mock.new
    mock.expect :get_bucket, find_bucket_gapi(bucket_name), [bucket_name], **get_bucket_args(if_metageneration_not_match: metageneration)

    storage.service.mocked_service = mock

    bucket = storage.bucket bucket_name, if_metageneration_not_match: metageneration

    mock.verify

    _(bucket.name).must_equal bucket_name
    _(bucket).wont_be :lazy?
  end

  it "finds a bucket with user_project set to true" do
    bucket_name = "found-bucket"

    mock = Minitest::Mock.new
    mock.expect :get_bucket, find_bucket_gapi(bucket_name), [bucket_name], **get_bucket_args(user_project: "test")

    storage.service.mocked_service = mock

    bucket = storage.bucket bucket_name, user_project: true

    mock.verify

    _(bucket.name).must_equal bucket_name
    _(bucket).wont_be :lazy?
  end

  it "finds a bucket with user_project set to another project ID" do
    bucket_name = "found-bucket"

    mock = Minitest::Mock.new
    mock.expect :get_bucket, find_bucket_gapi(bucket_name), [bucket_name], **get_bucket_args(user_project: "my-other-project")

    storage.service.mocked_service = mock

    bucket = storage.bucket bucket_name, user_project: "my-other-project"

    mock.verify

    _(bucket.name).must_equal bucket_name
    _(bucket).wont_be :lazy?
  end

  it "returns a lazy bucket" do
    bucket_name = "found-bucket"

    mock = Minitest::Mock.new

    storage.service.mocked_service = mock

    bucket = storage.bucket bucket_name, skip_lookup: true

    mock.verify

    _(bucket.name).must_equal bucket_name
    _(bucket).must_be :lazy?
  end

  it "returns a lazy bucket with find_bucket alias" do
    bucket_name = "found-bucket"

    mock = Minitest::Mock.new

    storage.service.mocked_service = mock

    bucket = storage.find_bucket bucket_name, skip_lookup: true

    mock.verify

    _(bucket.name).must_equal bucket_name
    _(bucket).must_be :lazy?
  end

  it "returns a lazy bucket with user_project set to true" do
    bucket_name = "found-bucket"

    mock = Minitest::Mock.new

    storage.service.mocked_service = mock

    bucket = storage.bucket bucket_name, skip_lookup: true, user_project: true

    mock.verify

    _(bucket.name).must_equal bucket_name
    _(bucket).must_be :lazy?
  end

  it "returns a lazy bucket with user_project set to another project ID" do
    bucket_name = "found-bucket"

    mock = Minitest::Mock.new

    storage.service.mocked_service = mock

    bucket = storage.bucket bucket_name, skip_lookup: true, user_project: "my-other-project"

    mock.verify

    _(bucket.name).must_equal bucket_name
    _(bucket).must_be :lazy?
  end

  it "Lists the unreachable buckets if return_partial_success is true" do
    unreachable_buckets = ["projects/_/buckets/bucket1",
    "projects/_/buckets/bucket2",
    "projects/_/buckets/bucket3"]

    mock = Minitest::Mock.new
  
    mock.expect :list_buckets, list_unreachable_buckets_gapi(2,nil,nil,unreachable_buckets), [project], prefix: nil, page_token: nil, max_results: nil, user_project: nil, soft_deleted: nil,return_partial_success: true, projection: nil, options: {}

    storage.service.mocked_service = mock

    buckets = storage.buckets(return_partial_success: true)

    mock.verify

    _(buckets.unreachable).must_equal unreachable_buckets
  end

  it "returns empty array for unreachable buckets if return_partial_success is true and unreachable bucket list is empty" do
    unreachable_buckets = []

    mock = Minitest::Mock.new
  
    mock.expect :list_buckets, list_unreachable_buckets_gapi(2,nil,nil,unreachable_buckets), [project], prefix: nil, page_token: nil, max_results: nil, user_project: nil, soft_deleted: nil,return_partial_success: true, projection: nil, options: {}

    storage.service.mocked_service = mock

    buckets = storage.buckets(return_partial_success: true)

    mock.verify

    _(buckets.unreachable).must_equal unreachable_buckets
  end

  it "returns nil array for unreachable buckets if return_partial_success is passed as false" do

    mock = Minitest::Mock.new
    mock.expect :list_buckets, list_buckets_gapi(2), [project], prefix: nil, page_token: nil, max_results: nil, user_project: nil, soft_deleted: nil, return_partial_success: false, projection: nil, options: {}

    storage.service.mocked_service = mock

    buckets = storage.buckets(return_partial_success: false)

    mock.verify

    _(buckets.unreachable).must_be :nil?
  end

  def bucket_with_location created_bucket,
                           location_type: bucket_location_type
    resp_bucket = created_bucket.dup
    resp_bucket.location_type = location_type
    resp_bucket
  end

  def create_bucket_gapi name = nil,
                         location: nil,
                         storage_class: nil,
                         versioning: nil,
                         logging: nil,
                         website: nil,
                         cors: nil,
                         billing: nil,
                         lifecycle: nil,
                         autoclass_enabled: false,
                         enable_object_retention: nil
    options = {
      name: name, location: location, storage_class: storage_class,
      versioning: versioning, logging: logging, website: website,
      cors_configurations: cors, billing: billing, lifecycle: lifecycle,
      autoclass: Google::Apis::StorageV1::Bucket::Autoclass.new( enabled: autoclass_enabled ),
      object_retention: object_retention_param(enable_object_retention)
    }.delete_if { |_, v| v.nil? }
    Google::Apis::StorageV1::Bucket.new **options
  end


  def find_bucket_gapi name = nil, soft_deleted= nil
    Google::Apis::StorageV1::Bucket.from_json random_bucket_hash(name: name, soft_deleted: soft_deleted).to_json
  end

  def list_buckets_gapi count = 2, token = nil,  soft_deleted = nil
    buckets = count.times.map { Google::Apis::StorageV1::Bucket.from_json random_bucket_hash(soft_deleted: soft_deleted).to_json }
    Google::Apis::StorageV1::Buckets.new(
      kind: "storage#buckets", items: buckets, next_page_token: token
    )
  end

  def list_unreachable_buckets_gapi count = 2, token = nil,  soft_deleted = nil, unreachable = []
    buckets = count.times.map { Google::Apis::StorageV1::Bucket.from_json random_bucket_hash(soft_deleted: soft_deleted).to_json }
    buckets_obj = Google::Apis::StorageV1::Buckets.new(
      kind: "storage#buckets", items: buckets, next_page_token: token, unreachable: unreachable
    )
    buckets_obj
  end

  def restored_bucket_gapi name
    Google::Apis::StorageV1::Bucket.from_json random_bucket_hash(name: name).to_json
  end


  def object_retention_param enable_object_retention
    enable_object_retention ? Google::Apis::StorageV1::Bucket::ObjectRetention.new(mode: "Enabled") : nil
  end
end
