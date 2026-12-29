# Copyright 2019 Google LLC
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

describe Google::Cloud::Storage::Bucket, :signed_url, :v4, :mock_storage do
  let(:bucket_name) { "bucket" }
  let(:bucket_gapi) { Google::Apis::StorageV1::Bucket.from_json random_bucket_hash(name: bucket_name).to_json }
  let(:bucket) { Google::Cloud::Storage::Bucket.from_gapi bucket_gapi, storage.service }
  let(:file_path) { "file.ext" }
  let(:custom_universe_domain) { "mydomain1.com" }
  let(:custom_endpoint) { "https://storage.#{custom_universe_domain}/" }

  it "accepts missing path argument to return URL for listing objects in bucket" do
    Time.stub :now, Time.new(2012,1,1,0,0,0, "+00:00") do
      signing_key_mock = Minitest::Mock.new
      signing_key_mock.expect :is_a?, false, [Proc]
      signing_key_mock.expect :sign, "native-signature", [OpenSSL::Digest::SHA256, "GOOG4-RSA-SHA256\n20120101T000000Z\n20120101/auto/storage/goog4_request\nc709544abd06ec8c09e9825c9a786a8759cd089bf7c64534ccef6058c0b0f88a"]
      credentials.issuer = "native_client_email"
      credentials.signing_key = signing_key_mock

      signed_url = bucket.signed_url version: :v4

      signed_uri = URI(signed_url)
      _(signed_uri.path).must_equal "/bucket"
      signed_url_params = CGI::parse(signed_uri.query)
      _(signed_url_params["X-Goog-Algorithm"]).must_equal  ["GOOG4-RSA-SHA256"]
      _(signed_url_params["X-Goog-Credential"]).must_equal  ["native_client_email/20120101/auto/storage/goog4_request"]
      _(signed_url_params["X-Goog-Date"]).must_equal  ["20120101T000000Z"]
      _(signed_url_params["X-Goog-Expires"]).must_equal  ["604800"]
      _(signed_url_params["X-Goog-SignedHeaders"]).must_equal  ["host"]
      _(signed_url_params["X-Goog-Signature"]).must_equal  ["6e61746976652d7369676e6174757265"]

      signing_key_mock.verify
    end
  end

  it "uses the credentials' issuer and signing_key to generate signed_url" do
    Time.stub :now, Time.new(2012,1,1,0,0,0, "+00:00") do
      signing_key_mock = Minitest::Mock.new
      signing_key_mock.expect :is_a?, false, [Proc]
      signing_key_mock.expect :sign, "native-signature", [OpenSSL::Digest::SHA256, "GOOG4-RSA-SHA256\n20120101T000000Z\n20120101/auto/storage/goog4_request\ndefeee4e2131c1e8e39d4bd739b856297e93b20265a427c5a70a2fd65c4cfd0a"]
      credentials.issuer = "native_client_email"
      credentials.signing_key = signing_key_mock

      signed_url = bucket.signed_url file_path, version: :v4

      signed_url_params = CGI::parse(URI(signed_url).query)
      _(signed_url_params["X-Goog-Algorithm"]).must_equal  ["GOOG4-RSA-SHA256"]
      _(signed_url_params["X-Goog-Credential"]).must_equal  ["native_client_email/20120101/auto/storage/goog4_request"]
      _(signed_url_params["X-Goog-Date"]).must_equal  ["20120101T000000Z"]
      _(signed_url_params["X-Goog-Expires"]).must_equal  ["604800"]
      _(signed_url_params["X-Goog-SignedHeaders"]).must_equal  ["host"]
      _(signed_url_params["X-Goog-Signature"]).must_equal  ["6e61746976652d7369676e6174757265"]

      signing_key_mock.verify
    end
  end

  it "defaults to v4 when version is omitted or nil" do
    [{}, { version: nil }].each do |opts|
      Time.stub :now, Time.new(2012,1,1,0,0,0, "+00:00") do
        signing_key_mock = Minitest::Mock.new
        signing_key_mock.expect :is_a?, false, [Proc]
        signing_key_mock.expect :sign, "native-signature", [OpenSSL::Digest::SHA256, "GOOG4-RSA-SHA256\n20120101T000000Z\n20120101/auto/storage/goog4_request\ndefeee4e2131c1e8e39d4bd739b856297e93b20265a427c5a70a2fd65c4cfd0a"]
        credentials.issuer = "native_client_email"
        credentials.signing_key = signing_key_mock

        signed_url = bucket.signed_url file_path, **opts

        signed_url_params = CGI::parse(URI(signed_url).query)
        _(signed_url_params["X-Goog-Algorithm"]).must_equal ["GOOG4-RSA-SHA256"]
        _(signed_url_params["X-Goog-Credential"]).must_equal ["native_client_email/20120101/auto/storage/goog4_request"]
        _(signed_url_params["X-Goog-Date"]).must_equal ["20120101T000000Z"]
        _(signed_url_params["X-Goog-Expires"]).must_equal ["604800"]
        _(signed_url_params["X-Goog-SignedHeaders"]).must_equal ["host"]
        _(signed_url_params["X-Goog-Signature"]).must_equal ["6e61746976652d7369676e6174757265"]
        _(signed_url_params).wont_include "GoogleAccessId"

        signing_key_mock.verify
      end
    end
  end

  it "defaults to v4 when path and version are omitted" do
    Time.stub :now, Time.new(2012,1,1,0,0,0, "+00:00") do
      signing_key_mock = Minitest::Mock.new
      signing_key_mock.expect :is_a?, false, [Proc]
      signing_key_mock.expect :sign, "native-signature", [OpenSSL::Digest::SHA256, "GOOG4-RSA-SHA256\n20120101T000000Z\n20120101/auto/storage/goog4_request\nc709544abd06ec8c09e9825c9a786a8759cd089bf7c64534ccef6058c0b0f88a"]
      credentials.issuer = "native_client_email"
      credentials.signing_key = signing_key_mock

      signed_url = bucket.signed_url

      signed_uri = URI(signed_url)
      _(signed_uri.path).must_equal "/bucket"
      signed_url_params = CGI::parse(signed_uri.query)
      _(signed_url_params["X-Goog-Algorithm"]).must_equal ["GOOG4-RSA-SHA256"]
      _(signed_url_params["X-Goog-Expires"]).must_equal ["604800"]
      _(signed_url_params).wont_include "GoogleAccessId"

      signing_key_mock.verify
    end
  end

  it "supports explicit string versions, rejects unsupported versions, and enforces 7-day limit by default" do
    Time.stub :now, Time.new(2012,1,1,0,0,0, "+00:00") do
      credentials.issuer = "native_client_email"

      v4_key = Minitest::Mock.new
      v4_key.expect :is_a?, false, [Proc]
      v4_key.expect :sign, "native-signature", [OpenSSL::Digest::SHA256, "GOOG4-RSA-SHA256\n20120101T000000Z\n20120101/auto/storage/goog4_request\ndefeee4e2131c1e8e39d4bd739b856297e93b20265a427c5a70a2fd65c4cfd0a"]
      credentials.signing_key = v4_key
      _(CGI::parse(URI(bucket.signed_url(file_path, version: "v4")).query)["X-Goog-Algorithm"]).must_equal ["GOOG4-RSA-SHA256"]
      v4_key.verify

      v2_key = Minitest::Mock.new
      v2_key.expect :is_a?, false, [Proc]
      v2_key.expect :sign, "native-signature", [OpenSSL::Digest::SHA256, "GET\n\n\n1325980801\n/bucket/file.ext"]
      credentials.signing_key = v2_key
      v2_params = CGI::parse(URI(bucket.signed_url(file_path, expires: 604_801, version: "v2")).query)
      _(v2_params["GoogleAccessId"]).must_equal ["native_client_email"]
      _(v2_params["Expires"]).must_equal ["1325980801"]
      v2_key.verify

      credentials.signing_key = PoisonSigningKey.new
      cap_error = expect { bucket.signed_url file_path, expires: 604_801 }.must_raise ArgumentError
      _(cap_error.message).must_equal "Expiration time can't be longer than a week"

      ver_error = expect { bucket.signed_url file_path, version: :v3 }.must_raise ArgumentError
      _(ver_error.message).must_include "v3"
    end
  end

  it "allows issuer and signing_key to be passed in as options" do
    Time.stub :now, Time.new(2012,1,1,0,0,0, "+00:00") do
      credentials.issuer = "native_client_email"
      credentials.signing_key = PoisonSigningKey.new

      signing_key_mock = Minitest::Mock.new
      signing_key_mock.expect :is_a?, false, [Proc]
      signing_key_mock.expect :sign, "option-signature", [OpenSSL::Digest::SHA256, "GOOG4-RSA-SHA256\n20120101T000000Z\n20120101/auto/storage/goog4_request\n743e0f302812fbc80545275f54593e9186adee22752444edeeaf50cafe2c02d3"]

      signed_url = bucket.signed_url file_path,
                                     issuer: "option_issuer",
                                     signing_key: signing_key_mock, version: :v4

      signed_url_params = CGI::parse(URI(signed_url).query)
      _(signed_url_params["X-Goog-Algorithm"]).must_equal  ["GOOG4-RSA-SHA256"]
      _(signed_url_params["X-Goog-Credential"]).must_equal  ["option_issuer/20120101/auto/storage/goog4_request"]
      _(signed_url_params["X-Goog-Date"]).must_equal  ["20120101T000000Z"]
      _(signed_url_params["X-Goog-Expires"]).must_equal  ["604800"]
      _(signed_url_params["X-Goog-SignedHeaders"]).must_equal  ["host"]
      _(signed_url_params["X-Goog-Signature"]).must_equal  ["6f7074696f6e2d7369676e6174757265"]

      signing_key_mock.verify
    end
  end

  it "allows issuer and signer to be passed in as options" do
    Time.stub :now, Time.new(2012,1,1,0,0,0, "+00:00") do
      credentials.issuer = "native_client_email"
      credentials.signing_key = PoisonSigningKey.new

      signer_mock = Minitest::Mock.new
      signer_mock.expect :is_a?, true, [Proc]
      signer_mock.expect :call, "option-signature", ["GOOG4-RSA-SHA256\n20120101T000000Z\n20120101/auto/storage/goog4_request\n743e0f302812fbc80545275f54593e9186adee22752444edeeaf50cafe2c02d3"]

      signed_url = bucket.signed_url file_path, issuer: "option_issuer",
                                                signer: signer_mock, version: :v4

      signed_url_params = CGI::parse(URI(signed_url).query)
      _(signed_url_params["X-Goog-Algorithm"]).must_equal  ["GOOG4-RSA-SHA256"]
      _(signed_url_params["X-Goog-Credential"]).must_equal  ["option_issuer/20120101/auto/storage/goog4_request"]
      _(signed_url_params["X-Goog-Date"]).must_equal  ["20120101T000000Z"]
      _(signed_url_params["X-Goog-Expires"]).must_equal  ["604800"]
      _(signed_url_params["X-Goog-SignedHeaders"]).must_equal  ["host"]
      _(signed_url_params["X-Goog-Signature"]).must_equal  ["6f7074696f6e2d7369676e6174757265"]

      signer_mock.verify
    end
  end

  it "allows client_email and private to be passed in as options" do
    Time.stub :now, Time.new(2012,1,1,0,0,0, "+00:00") do
      credentials.issuer = "native_client_email"
      credentials.signing_key = PoisonSigningKey.new

      signing_key_mock = Minitest::Mock.new
      signing_key_mock.expect :sign, "option-signature", [OpenSSL::Digest::SHA256, "GOOG4-RSA-SHA256\n20120101T000000Z\n20120101/auto/storage/goog4_request\nf02f56367165cb2745d426eabaf709f7c3d015ac9cd75158017a0f4fa72ca3d2"]

      OpenSSL::PKey::RSA.stub :new, signing_key_mock do

        signed_url = bucket.signed_url file_path,
                                       client_email: "option_client_email",
                                       private_key: "option_private_key", version: :v4

        signed_url_params = CGI::parse(URI(signed_url).query)
        _(signed_url_params["X-Goog-Algorithm"]).must_equal  ["GOOG4-RSA-SHA256"]
        _(signed_url_params["X-Goog-Credential"]).must_equal  ["option_client_email/20120101/auto/storage/goog4_request"]
        _(signed_url_params["X-Goog-Date"]).must_equal  ["20120101T000000Z"]
        _(signed_url_params["X-Goog-Expires"]).must_equal  ["604800"]
        _(signed_url_params["X-Goog-SignedHeaders"]).must_equal  ["host"]
        _(signed_url_params["X-Goog-Signature"]).must_equal  ["6f7074696f6e2d7369676e6174757265"]

      end

      signing_key_mock.verify
    end
  end

  it "allows headers to be passed in as options" do
    Time.stub :now, Time.new(2012,1,1,0,0,0, "+00:00") do
      signing_key_mock = Minitest::Mock.new
      signing_key_mock.expect :is_a?, false, [Proc]
      signing_key_mock.expect :sign, "native-signature", [OpenSSL::Digest::SHA256, "GOOG4-RSA-SHA256\n20120101T000000Z\n20120101/auto/storage/goog4_request\nbf06932c7e0573d8ee8c4b7638a4043f7265c4e019694156a68773ad4d7ee25c"]
      credentials.issuer = "native_client_email"
      credentials.signing_key = signing_key_mock

      signed_url = bucket.signed_url file_path,
                                     headers: { "X-Goog-Meta-FOO" => "bar,baz",
                                                "X-Goog-ACL" => "public-read" }, version: :v4

      signed_url_params = CGI::parse(URI(signed_url).query)
      _(signed_url_params["X-Goog-Algorithm"]).must_equal  ["GOOG4-RSA-SHA256"]
      _(signed_url_params["X-Goog-Credential"]).must_equal  ["native_client_email/20120101/auto/storage/goog4_request"]
      _(signed_url_params["X-Goog-Date"]).must_equal  ["20120101T000000Z"]
      _(signed_url_params["X-Goog-Expires"]).must_equal  ["604800"]
      _(signed_url_params["X-Goog-SignedHeaders"]).must_equal  ["host;x-goog-acl;x-goog-meta-foo"]
      _(signed_url_params["X-Goog-Signature"]).must_equal  ["6e61746976652d7369676e6174757265"]

      signing_key_mock.verify
    end
  end

  it "raises when missing issuer" do
    credentials.issuer = nil
    credentials.signing_key = PoisonSigningKey.new

    expect {
      bucket.signed_url file_path, version: :v4
    }.must_raise Google::Cloud::Storage::SignedUrlUnavailable
  end

  it "raises when missing signing_key" do
    credentials.issuer = "native_issuer"
    credentials.signing_key = nil

    expect {
      bucket.signed_url file_path, version: :v4
    }.must_raise Google::Cloud::Storage::SignedUrlUnavailable
  end

  it "raises with issuer and lambda with incorrect argument count" do
    credentials.issuer = "native_client_email"
    credentials.signing_key = PoisonSigningKey.new

    signer = lambda { puts "should raise an ArgumentError"}

    expect {
      bucket.signed_url file_path, issuer: "option_client_email",
                                   signer: signer, version: :v4
    }.must_raise ArgumentError
  end

  it "allows query params to be passed in" do
    Time.stub :now, Time.new(2012,1,1,0,0,0, "+00:00") do
      signing_key_mock = Minitest::Mock.new
      signing_key_mock.expect :is_a?, false, [Proc]
      signing_key_mock.expect :sign, "native-signature", [OpenSSL::Digest::SHA256, "GOOG4-RSA-SHA256\n20120101T000000Z\n20120101/auto/storage/goog4_request\n3411dfa972b175ec287a97876a29c2652f633698eba7e4e6930b197812131ba3"]
      credentials.issuer = "native_client_email"
      credentials.signing_key = signing_key_mock

      signed_url = bucket.signed_url file_path,
                                     query: { "response-content-disposition" => "attachment; filename=\"google-cloud.png\"" }, version: :v4

      signed_url_params = CGI::parse(URI(signed_url).query)
      _(signed_url_params["X-Goog-Algorithm"]).must_equal  ["GOOG4-RSA-SHA256"]
      _(signed_url_params["X-Goog-Credential"]).must_equal  ["native_client_email/20120101/auto/storage/goog4_request"]
      _(signed_url_params["X-Goog-Date"]).must_equal  ["20120101T000000Z"]
      _(signed_url_params["X-Goog-Expires"]).must_equal  ["604800"]
      _(signed_url_params["X-Goog-SignedHeaders"]).must_equal  ["host"]
      _(signed_url_params["X-Goog-Signature"]).must_equal  ["6e61746976652d7369676e6174757265"]
      signing_key_mock.verify
    end
  end

  it "allows query params to be passed in as symbols" do
    Time.stub :now, Time.new(2012,1,1,0,0,0, "+00:00") do
      signing_key_mock = Minitest::Mock.new
      signing_key_mock.expect :is_a?, false, [Proc]
      signing_key_mock.expect :sign, "native-signature", [OpenSSL::Digest::SHA256, "GOOG4-RSA-SHA256\n20120101T000000Z\n20120101/auto/storage/goog4_request\na7f06df47c14c9806213f0580c0490c862476820cd668f322850edb89d14484d"]
      credentials.issuer = "native_client_email"
      credentials.signing_key = signing_key_mock

      signed_url = bucket.signed_url file_path,
                                     query: { disposition: :inline }, version: :v4

      signed_url_params = CGI::parse(URI(signed_url).query)
      _(signed_url_params["X-Goog-Algorithm"]).must_equal  ["GOOG4-RSA-SHA256"]
      _(signed_url_params["X-Goog-Credential"]).must_equal  ["native_client_email/20120101/auto/storage/goog4_request"]
      _(signed_url_params["X-Goog-Date"]).must_equal  ["20120101T000000Z"]
      _(signed_url_params["X-Goog-Expires"]).must_equal  ["604800"]
      _(signed_url_params["X-Goog-SignedHeaders"]).must_equal  ["host"]
      _(signed_url_params["X-Goog-Signature"]).must_equal  ["6e61746976652d7369676e6174757265"]

      signing_key_mock.verify
    end
  end

  describe "Supports custom endpoint" do
    it "returns signed_url with custom universe_domain" do
      service = Google::Cloud::Storage::Service.new project, credentials, universe_domain: custom_universe_domain
      bucket = Google::Cloud::Storage::Bucket.from_gapi bucket_gapi, service

      Time.stub :now, Time.new(2012,1,1,0,0,0, "+00:00") do
        signing_key_mock = Minitest::Mock.new
        signing_key_mock.expect :is_a?, false, [Proc]
        signing_key_mock.expect :sign, "native-signature", [
          OpenSSL::Digest::SHA256,
          "GOOG4-RSA-SHA256\n20120101T000000Z\n20120101/auto/storage/goog4_request\n06bd4fc2311aac73a639baadbd4176717ddb934d99e24c008c38706964a557d5"
        ]

        credentials.issuer = "native_client_email"
        credentials.signing_key = signing_key_mock

        signed_url = bucket.signed_url version: :v4

        signed_url = URI(signed_url)
        _(signed_url.host).must_equal URI(custom_endpoint).host
        signing_key_mock.verify
      end
    end

    it "returns signed_url with custom endpoint" do
      service = Google::Cloud::Storage::Service.new project, credentials, host: custom_endpoint
      bucket = Google::Cloud::Storage::Bucket.from_gapi bucket_gapi, service

      Time.stub :now, Time.new(2012,1,1,0,0,0, "+00:00") do
        signing_key_mock = Minitest::Mock.new
        signing_key_mock.expect :is_a?, false, [Proc]
        signing_key_mock.expect :sign, "native-signature", [
          OpenSSL::Digest::SHA256,
          "GOOG4-RSA-SHA256\n20120101T000000Z\n20120101/auto/storage/goog4_request\n51083551bf82e79fc763d296b3b601abe50cf25dea82d5265adc883b9855f538"
        ]

        signed_url = bucket.signed_url file_path, issuer: "native_client_email", signing_key: signing_key_mock, version: :v4

        signed_url = URI(signed_url)
        _(signed_url.host).must_equal URI(custom_endpoint).host
        signing_key_mock.verify
      end
    end

    it "returns virtual-hosted-style signed_url with custom universe_domain" do
      service = Google::Cloud::Storage::Service.new project, credentials, universe_domain: custom_universe_domain
      bucket = Google::Cloud::Storage::Bucket.from_gapi bucket_gapi, service

      Time.stub :now, Time.new(2012,1,1,0,0,0, "+00:00") do
        signing_key_mock = Minitest::Mock.new
        signing_key_mock.expect :is_a?, false, [Proc]
        signing_key_mock.expect :sign, "native-signature", [
          OpenSSL::Digest::SHA256,
          "GOOG4-RSA-SHA256\n20120101T000000Z\n20120101/auto/storage/goog4_request\n47b3942a0f300d4564f9b2a21ac298b808029392c1a341f73f006a1fd59af927"
        ]

        signed_url = bucket.signed_url file_path,
                                       issuer: "native_client_email",
                                       signing_key: signing_key_mock,
                                       virtual_hosted_style: true,
                                       version: :v4

        signed_url = URI(signed_url)
        _(signed_url.host).must_equal "#{bucket_name}.storage.#{custom_universe_domain}"
        signing_key_mock.verify
      end
    end

    it "returns signed_url with custom HTTP endpoint and non-default port" do
      service = Google::Cloud::Storage::Service.new project, credentials, host: "http://localhost:9000/"
      bucket = Google::Cloud::Storage::Bucket.from_gapi bucket_gapi, service

      Time.stub :now, Time.new(2012,1,1,0,0,0, "+00:00") do
        signing_key_mock = Minitest::Mock.new
        signing_key_mock.expect :is_a?, false, [Proc]
        signing_key_mock.expect :sign, "native-signature", [
          OpenSSL::Digest::SHA256,
          "GOOG4-RSA-SHA256\n20120101T000000Z\n20120101/auto/storage/goog4_request\n771fb1c3bcbc6791a29d417511e72cdd799d9cbef0866fe8a53538793b35c188"
        ]

        signed_url = URI(bucket.signed_url(file_path, issuer: "native_client_email", signing_key: signing_key_mock, version: :v4))
        _(signed_url.scheme).must_equal "http"
        _(signed_url.host).must_equal "localhost"
        _(signed_url.port).must_equal 9000
        signing_key_mock.verify
      end
    end

    [
      ["custom universe_domain", { universe_domain: "mydomain1.com" }],
      ["custom host", { host: "https://storage.mydomain1.com/" }]
    ].each do |label, service_opts|
      it "prefers bucket_bound_hostname over the #{label}" do
        service = Google::Cloud::Storage::Service.new project, credentials, **service_opts
        bucket = Google::Cloud::Storage::Bucket.from_gapi bucket_gapi, service

        Time.stub :now, Time.new(2012,1,1,0,0,0, "+00:00") do
          signing_key_mock = Minitest::Mock.new
          signing_key_mock.expect :is_a?, false, [Proc]
          signing_key_mock.expect :sign, "native-signature", [
            OpenSSL::Digest::SHA256,
            "GOOG4-RSA-SHA256\n20120101T000000Z\n20120101/auto/storage/goog4_request\n5a6bdf1fdfacf71b2a500a4b5ce5956a4f6e841387aca43dc6dd505339d8ed61"
          ]

          signed_url = URI(bucket.signed_url(file_path,
                                             issuer: "native_client_email",
                                             signing_key: signing_key_mock,
                                             bucket_bound_hostname: "cdn.example.com",
                                             version: :v4))
          _(signed_url.host).must_equal "cdn.example.com"
          _(signed_url.path).must_equal "/#{file_path}"
          signing_key_mock.verify
        end
      end
    end

    it "signs the computed host when a host header is also passed" do
      service = Google::Cloud::Storage::Service.new project, credentials, universe_domain: custom_universe_domain
      bucket = Google::Cloud::Storage::Bucket.from_gapi bucket_gapi, service

      Time.stub :now, Time.new(2012,1,1,0,0,0, "+00:00") do
        signing_key_mock = Minitest::Mock.new
        signing_key_mock.expect :is_a?, false, [Proc]
        signing_key_mock.expect :sign, "native-signature", [
          OpenSSL::Digest::SHA256,
          "GOOG4-RSA-SHA256\n20120101T000000Z\n20120101/auto/storage/goog4_request\n51083551bf82e79fc763d296b3b601abe50cf25dea82d5265adc883b9855f538"
        ]

        signed_url = URI(bucket.signed_url(file_path,
                                           issuer: "native_client_email",
                                           signing_key: signing_key_mock,
                                           headers: { "host" => "custom.example.com" },
                                           version: :v4))
        _(signed_url.host).must_equal "storage.#{custom_universe_domain}"
        _(CGI.parse(signed_url.query)["X-Goog-SignedHeaders"]).must_equal ["host"]
        signing_key_mock.verify
      end
    end
  end

  describe "endpoint handling" do
    let(:time_now) { Time.new(2012,1,1,0,0,0, "+00:00") }

    def build_bucket **service_opts
      service = Google::Cloud::Storage::Service.new project, credentials, **service_opts
      Google::Cloud::Storage::Bucket.from_gapi bucket_gapi, service
    end

    def signing_key_expecting string_to_sign
      signing_key_mock = Minitest::Mock.new
      signing_key_mock.expect :is_a?, false, [Proc]
      signing_key_mock.expect :sign, "native-signature", [OpenSSL::Digest::SHA256, string_to_sign]
      signing_key_mock
    end

    it "signs the universe_domain host (golden canonical request)" do
      # Canonical request built by hand; its SHA-256 was computed outside Ruby
      # with `printf ... | sha256sum`.
      canonical_request = "GET\n" \
                          "/bucket/file.ext\n" \
                          "X-Goog-Algorithm=GOOG4-RSA-SHA256" \
                          "&X-Goog-Credential=native_client_email%2F20120101%2Fauto%2Fstorage%2Fgoog4_request" \
                          "&X-Goog-Date=20120101T000000Z&X-Goog-Expires=604800&X-Goog-SignedHeaders=host\n" \
                          "host:storage.mydomain1.com\n" \
                          "\n" \
                          "host\n" \
                          "UNSIGNED-PAYLOAD"
      golden_sha = "51083551bf82e79fc763d296b3b601abe50cf25dea82d5265adc883b9855f538"
      _(Digest::SHA256.hexdigest(canonical_request)).must_equal golden_sha

      bucket = build_bucket universe_domain: "mydomain1.com"
      Time.stub :now, time_now do
        signing_key_mock = signing_key_expecting(
          "GOOG4-RSA-SHA256\n20120101T000000Z\n20120101/auto/storage/goog4_request\n#{golden_sha}"
        )
        signed_url = bucket.signed_url file_path, issuer: "native_client_email", signing_key: signing_key_mock, version: :v4

        _(signed_url).must_match %r{\Ahttps://storage\.mydomain1\.com/bucket/file\.ext\?}
        signing_key_mock.verify
      end
    end

    ["storage.example.com/", "localhost:9000", "", "ftp://example.com/"].each do |bad_endpoint|
      it "raises ArgumentError for an invalid endpoint (#{bad_endpoint.inspect})" do
        bucket = build_bucket host: bad_endpoint
        signer_called = false
        signer = lambda do |_s|
          signer_called = true
          "sig"
        end
        error = expect do
          bucket.signed_url file_path, issuer: "native_client_email", signer: signer, version: :v4
        end.must_raise ArgumentError
        _(signer_called).must_equal false
        _(error.message).must_include "https://storage.example.com/"
      end
    end

    it "omits default ports from the signed host and URL" do
      {
        # host:storage.example.com
        "https://storage.example.com:443/" => [
          "GOOG4-RSA-SHA256\n20120101T000000Z\n20120101/auto/storage/goog4_request\n544c78fd04ce34d06eb927913366906eca12f52775c344563e2741dec31e5df2",
          %r{\Ahttps://storage\.example\.com/bucket/file\.ext\?}
        ],
        # host:localhost
        "http://localhost:80/" => [
          "GOOG4-RSA-SHA256\n20120101T000000Z\n20120101/auto/storage/goog4_request\na6aa958d31b64462cbc8e0b71dedb58a22cdbc2bf9fe3efc4c9d95357da47fd5",
          %r{\Ahttp://localhost/bucket/file\.ext\?}
        ]
      }.each do |endpoint, (string_to_sign, expected_url)|
        bucket = build_bucket host: endpoint
        Time.stub :now, time_now do
          signing_key_mock = signing_key_expecting string_to_sign
          signed_url = bucket.signed_url file_path, issuer: "native_client_email", signing_key: signing_key_mock, version: :v4
          _(signed_url).must_match expected_url
          _(signed_url).wont_include ":80"
          _(signed_url).wont_include ":443"
          signing_key_mock.verify
        end
      end
    end

    it "skips endpoint validation with bucket_bound_hostname" do
      bucket = build_bucket host: "localhost:9000"

      signed_url = bucket.signed_url file_path,
                                     issuer: "native_client_email",
                                     signer: ->(_s) { "sig" },
                                     bucket_bound_hostname: "cdn.example.com",
                                     scheme: "http",
                                     version: :v4
      _(signed_url).must_match %r{\Ahttp://cdn\.example\.com/file\.ext\?}
    end

    it "handles Addressable::URI endpoint" do
      service = Google::Cloud::Storage::Service.new project, credentials
      service.service.root_url = Addressable::URI.parse "https://storage.example.com/"
      bucket = Google::Cloud::Storage::Bucket.from_gapi bucket_gapi, service

      signed_url = bucket.signed_url file_path, issuer: "native_client_email", signer: ->(_s) { "sig" }, version: :v4
      _(URI(signed_url).host).must_equal "storage.example.com"
    end

    it "raises when virtual_hosted_style and bucket_bound_hostname are both passed to signed_url" do
      bucket = build_bucket host: "localhost:9000"

      error = expect do
        bucket.signed_url file_path,
                          issuer: "native_client_email",
                          signer: ->(_s) { "sig" },
                          virtual_hosted_style: true,
                          bucket_bound_hostname: "cdn.example.com",
                          version: :v4
      end.must_raise RuntimeError
      _(error.message).must_include "cannot both be passed together"
    end

    it "reads the configured endpoint once per signed_url call" do
      [false, true].each do |virtual_hosted_style|
        service = Google::Cloud::Storage::Service.new project, credentials
        bucket = Google::Cloud::Storage::Bucket.from_gapi bucket_gapi, service
        calls = 0
        root_url = lambda do
          calls += 1
          "https://storage.example.com/"
        end

        signed_url = service.service.stub :root_url, root_url do
          bucket.signed_url file_path,
                            issuer: "native_client_email",
                            signer: ->(_s) { "sig" },
                            virtual_hosted_style: virtual_hosted_style,
                            version: :v4
        end

        expected_host = virtual_hosted_style ? "#{bucket_name}.storage.example.com" : "storage.example.com"
        _(URI(signed_url).host).must_equal expected_host
        _(calls).must_equal 1
      end
    end

    it "lowercases the scheme and host of a mixed-case endpoint" do
      bucket = build_bucket host: "HTTPS://Storage.Example.COM/"

      Time.stub :now, time_now do
        signing_key_mock = signing_key_expecting(
          "GOOG4-RSA-SHA256\n20120101T000000Z\n20120101/auto/storage/goog4_request\n544c78fd04ce34d06eb927913366906eca12f52775c344563e2741dec31e5df2"
        )

        signed_url = bucket.signed_url file_path, issuer: "native_client_email", signing_key: signing_key_mock, version: :v4
        _(signed_url).must_match %r{\Ahttps://storage\.example\.com/bucket/file\.ext\?}
        signing_key_mock.verify
      end
    end

    it "raises ArgumentError for an endpoint with a path" do
      bucket = build_bucket host: "https://proxy.example.com/prefix/"

      error = expect do
        bucket.signed_url file_path, issuer: "native_client_email", signer: ->(_s) { "sig" }, version: :v4
      end.must_raise ArgumentError
      _(error.message).must_include "path"
    end

    it "signs virtual-hosted-style URL with custom HTTP endpoint and non-default port" do
      canonical_request = "GET\n" \
                          "/file.ext\n" \
                          "X-Goog-Algorithm=GOOG4-RSA-SHA256" \
                          "&X-Goog-Credential=native_client_email%2F20120101%2Fauto%2Fstorage%2Fgoog4_request" \
                          "&X-Goog-Date=20120101T000000Z&X-Goog-Expires=604800&X-Goog-SignedHeaders=host\n" \
                          "host:bucket.storage.example.com:9000\n" \
                          "\n" \
                          "host\n" \
                          "UNSIGNED-PAYLOAD"
      golden_sha = "e7559b9cb8886716181f2c7866f7b3352988aee563cf1094ed1f6ae2f57b5a75"
      _(Digest::SHA256.hexdigest(canonical_request)).must_equal golden_sha

      bucket = build_bucket host: "http://storage.example.com:9000/"
      Time.stub :now, time_now do
        signing_key_mock = signing_key_expecting(
          "GOOG4-RSA-SHA256\n20120101T000000Z\n20120101/auto/storage/goog4_request\n#{golden_sha}"
        )
        signed_url = bucket.signed_url file_path,
                                       issuer: "native_client_email",
                                       signing_key: signing_key_mock,
                                       virtual_hosted_style: true,
                                       version: :v4

        _(signed_url).must_match %r{\Ahttp://bucket\.storage\.example\.com:9000/file\.ext\?}
        signing_key_mock.verify
      end
    end
  end

  class PoisonSigningKey
    def sign kind, sig
      raise "The wrong signing_key was used"
    end
  end
end
