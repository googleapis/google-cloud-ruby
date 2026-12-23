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

describe Google::Cloud::Storage::File, :signed_url, :v4, :mock_storage do
  let(:bucket_name) { "bucket" }
  let(:bucket_gapi) { Google::Apis::StorageV1::Bucket.from_json random_bucket_hash(name: bucket_name).to_json }
  let(:bucket) { Google::Cloud::Storage::Bucket.from_gapi bucket_gapi, storage.service }

  let(:file_name) { "file.ext" }
  let(:file_gapi) { Google::Apis::StorageV1::Object.from_json random_file_hash(bucket.name, file_name).to_json }
  let(:file) { Google::Cloud::Storage::File.from_gapi file_gapi, storage.service }
  let(:custom_universe_domain) { "mydomain1.com" }
  let(:custom_endpoint) { "https://storage.#{custom_universe_domain}/" }

  it "uses the credentials' issuer and signing_key to generate signed_url" do
    Time.stub :now, Time.new(2012,1,1,0,0,0, "+00:00") do
      signing_key_mock = Minitest::Mock.new
      signing_key_mock.expect :is_a?, false, [Proc]
      signing_key_mock.expect :sign, "native-signature", [OpenSSL::Digest::SHA256, "GOOG4-RSA-SHA256\n20120101T000000Z\n20120101/auto/storage/goog4_request\ndefeee4e2131c1e8e39d4bd739b856297e93b20265a427c5a70a2fd65c4cfd0a"]

      credentials.issuer = "native_client_email"
      credentials.signing_key = signing_key_mock

      signed_url = file.signed_url version: :v4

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

        signed_url = file.signed_url(**opts)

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

  it "supports explicit string versions and rejects unsupported versions" do
    Time.stub :now, Time.new(2012,1,1,0,0,0, "+00:00") do
      credentials.issuer = "native_client_email"

      v4_key = Minitest::Mock.new
      v4_key.expect :is_a?, false, [Proc]
      v4_key.expect :sign, "native-signature", [OpenSSL::Digest::SHA256, "GOOG4-RSA-SHA256\n20120101T000000Z\n20120101/auto/storage/goog4_request\ndefeee4e2131c1e8e39d4bd739b856297e93b20265a427c5a70a2fd65c4cfd0a"]
      credentials.signing_key = v4_key
      v4_params = CGI::parse(URI(file.signed_url(version: "v4")).query)
      _(v4_params["X-Goog-Algorithm"]).must_equal ["GOOG4-RSA-SHA256"]
      v4_key.verify

      v2_key = Minitest::Mock.new
      v2_key.expect :is_a?, false, [Proc]
      v2_key.expect :sign, "native-signature", [OpenSSL::Digest::SHA256, "GET\n\n\n1325376300\n/bucket/file.ext"]
      credentials.signing_key = v2_key
      v2_params = CGI::parse(URI(file.signed_url(version: "v2")).query)
      _(v2_params["GoogleAccessId"]).must_equal ["native_client_email"]
      _(v2_params).wont_include "X-Goog-Algorithm"
      v2_key.verify

      error = expect { file.signed_url version: :v3 }.must_raise ArgumentError
      _(error.message).must_include "v3"
    end
  end

  it "enforces the 7-day expiration limit by default and for v4, while allowing longer expires for v2" do
    Time.stub :now, Time.new(2012,1,1,0,0,0, "+00:00") do
      credentials.issuer = "native_client_email"

      [{}, { version: :v4 }].each do |opts|
        credentials.signing_key = PoisonSigningKey.new
        error = expect do
          file.signed_url expires: 604_801, **opts
        end.must_raise ArgumentError
        _(error.message).must_equal "Expiration time can't be longer than a week"
      end

      max_key = Minitest::Mock.new
      max_key.expect :is_a?, false, [Proc]
      max_key.expect :sign, "native-signature", [OpenSSL::Digest::SHA256, "GOOG4-RSA-SHA256\n20120101T000000Z\n20120101/auto/storage/goog4_request\ndefeee4e2131c1e8e39d4bd739b856297e93b20265a427c5a70a2fd65c4cfd0a"]
      credentials.signing_key = max_key
      max_params = CGI::parse(URI(file.signed_url(expires: 604_800)).query)
      _(max_params["X-Goog-Expires"]).must_equal ["604800"]
      max_key.verify

      v2_key = Minitest::Mock.new
      v2_key.expect :is_a?, false, [Proc]
      v2_key.expect :sign, "native-signature", [OpenSSL::Digest::SHA256, "GET\n\n\n1325980801\n/bucket/file.ext"]
      credentials.signing_key = v2_key
      v2_params = CGI::parse(URI(file.signed_url(expires: 604_801, version: :v2)).query)
      _(v2_params["Expires"]).must_equal ["1325980801"]
      v2_key.verify
    end
  end

  it "allows symbol header keys, non-string header values, and symbol host header" do
    Time.stub :now, Time.new(2012,1,1,0,0,0, "+00:00") do
      credentials.issuer = "native_client_email"

      sym_key = Minitest::Mock.new
      sym_key.expect :is_a?, false, [Proc]
      sym_key.expect :sign, "native-signature", [OpenSSL::Digest::SHA256, "GOOG4-RSA-SHA256\n20120101T000000Z\n20120101/auto/storage/goog4_request\nbf06932c7e0573d8ee8c4b7638a4043f7265c4e019694156a68773ad4d7ee25c"]
      credentials.signing_key = sym_key

      signed_url = file.signed_url headers: { "X-Goog-Meta-FOO": "bar,baz",
                                              "X-Goog-ACL": "public-read" }
      signed_url_params = CGI::parse(URI(signed_url).query)
      _(signed_url_params["X-Goog-SignedHeaders"]).must_equal ["host;x-goog-acl;x-goog-meta-foo"]
      sym_key.verify

      mixed_canonical = "GET\n" \
                        "/bucket/file.ext\n" \
                        "X-Goog-Algorithm=GOOG4-RSA-SHA256" \
                        "&X-Goog-Credential=native_client_email%2F20120101%2Fauto%2Fstorage%2Fgoog4_request" \
                        "&X-Goog-Date=20120101T000000Z&X-Goog-Expires=604800" \
                        "&X-Goog-SignedHeaders=host%3Bx-goog-acl%3Bx-goog-meta-count\n" \
                        "host:storage.googleapis.com\n" \
                        "x-goog-acl:public_read\n" \
                        "x-goog-meta-count:42\n" \
                        "\n" \
                        "host;x-goog-acl;x-goog-meta-count\n" \
                        "UNSIGNED-PAYLOAD"
      mixed_key = Minitest::Mock.new
      mixed_key.expect :is_a?, false, [Proc]
      mixed_key.expect :sign, "native-signature", [
        OpenSSL::Digest::SHA256,
        "GOOG4-RSA-SHA256\n20120101T000000Z\n20120101/auto/storage/goog4_request\n#{Digest::SHA256.hexdigest(mixed_canonical)}"
      ]
      credentials.signing_key = mixed_key

      mixed_url = file.signed_url headers: { "X-Goog-Meta-Count": 42, "X-Goog-ACL" => :public_read }
      _(CGI::parse(URI(mixed_url).query)["X-Goog-SignedHeaders"]).must_equal ["host;x-goog-acl;x-goog-meta-count"]
      mixed_key.verify

      host_key = Minitest::Mock.new
      host_key.expect :is_a?, false, [Proc]
      host_key.expect :sign, "native-signature", [OpenSSL::Digest::SHA256, "GOOG4-RSA-SHA256\n20120101T000000Z\n20120101/auto/storage/goog4_request\ndefeee4e2131c1e8e39d4bd739b856297e93b20265a427c5a70a2fd65c4cfd0a"]
      credentials.signing_key = host_key

      host_url = file.signed_url headers: { host: "custom.example.com" }
      _(CGI::parse(URI(host_url).query)["X-Goog-SignedHeaders"]).must_equal ["host"]
      host_key.verify
    end
  end

  it "uses X-Goog-Content-SHA256 as payload regardless of key type or casing" do
    digest = Digest::SHA256.hexdigest "hello"
    canonical_request = "PUT\n" \
                        "/bucket/file.ext\n" \
                        "X-Goog-Algorithm=GOOG4-RSA-SHA256" \
                        "&X-Goog-Credential=native_client_email%2F20120101%2Fauto%2Fstorage%2Fgoog4_request" \
                        "&X-Goog-Date=20120101T000000Z&X-Goog-Expires=604800" \
                        "&X-Goog-SignedHeaders=host%3Bx-goog-content-sha256\n" \
                        "host:storage.googleapis.com\n" \
                        "x-goog-content-sha256:#{digest}\n" \
                        "\n" \
                        "host;x-goog-content-sha256\n" \
                        "#{digest}"
    expected_sts = "GOOG4-RSA-SHA256\n20120101T000000Z\n20120101/auto/storage/goog4_request\n#{Digest::SHA256.hexdigest(canonical_request)}"

    ["X-Goog-Content-SHA256", "x-goog-content-sha256", :"X-Goog-Content-SHA256"].each do |header_key|
      Time.stub :now, Time.new(2012,1,1,0,0,0, "+00:00") do
        signing_key_mock = Minitest::Mock.new
        signing_key_mock.expect :is_a?, false, [Proc]
        signing_key_mock.expect :sign, "native-signature", [OpenSSL::Digest::SHA256, expected_sts]
        credentials.issuer = "native_client_email"
        credentials.signing_key = signing_key_mock

        signed_url = file.signed_url method: "PUT", headers: { header_key => "  #{digest}  " }
        _(CGI::parse(URI(signed_url).query)["X-Goog-SignedHeaders"]).must_equal ["host;x-goog-content-sha256"]
        signing_key_mock.verify
      end
    end
  end

  it "does not mutate caller query hash and accepts frozen query hashes" do
    Time.stub :now, Time.new(2012,1,1,0,0,0, "+00:00") do
      credentials.issuer = "native_client_email"
      expected_sts = "GOOG4-RSA-SHA256\n20120101T000000Z\n20120101/auto/storage/goog4_request\na7f06df47c14c9806213f0580c0490c862476820cd668f322850edb89d14484d"

      frozen_query = { disposition: :inline }.freeze
      frozen_key = Minitest::Mock.new
      frozen_key.expect :is_a?, false, [Proc]
      frozen_key.expect :sign, "native-signature", [OpenSSL::Digest::SHA256, expected_sts]
      credentials.signing_key = frozen_key

      signed_url = file.signed_url query: frozen_query
      _(CGI::parse(URI(signed_url).query)["disposition"]).must_equal ["inline"]
      frozen_key.verify

      mutable_query = { disposition: :inline }
      mutable_key = Minitest::Mock.new
      mutable_key.expect :is_a?, false, [Proc]
      mutable_key.expect :sign, "native-signature", [OpenSSL::Digest::SHA256, expected_sts]
      credentials.signing_key = mutable_key

      file.signed_url query: mutable_query
      _(mutable_query).must_equal({ disposition: :inline })
      mutable_key.verify

      override_query = { "X-Goog-Expires": 10, disposition: :inline }.freeze
      override_key = Minitest::Mock.new
      override_key.expect :is_a?, false, [Proc]
      override_key.expect :sign, "native-signature", [OpenSSL::Digest::SHA256, expected_sts]
      credentials.signing_key = override_key

      override_url = file.signed_url query: override_query
      override_params = CGI::parse(URI(override_url).query)
      _(override_params["X-Goog-Expires"]).must_equal ["604800"]
      _(override_params["disposition"]).must_equal ["inline"]
      override_key.verify
    end
  end

  it "allows issuer and signing_key to be passed in as options" do
    Time.stub :now, Time.new(2012,1,1,0,0,0, "+00:00") do
      credentials.issuer = "native_client_email"
      credentials.signing_key = PoisonSigningKey.new

      signing_key_mock = Minitest::Mock.new
      signing_key_mock.expect :is_a?, false, [Proc]
      signing_key_mock.expect :sign, "option-signature", [OpenSSL::Digest::SHA256, "GOOG4-RSA-SHA256\n20120101T000000Z\n20120101/auto/storage/goog4_request\n743e0f302812fbc80545275f54593e9186adee22752444edeeaf50cafe2c02d3"]
      signed_url = file.signed_url issuer: "option_issuer",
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

      signed_url = file.signed_url issuer: "option_issuer",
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

        signed_url = file.signed_url client_email: "option_client_email",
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

      signed_url = file.signed_url headers: { "X-Goog-Meta-FOO" => "bar,baz",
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
      file.signed_url version: :v4
    }.must_raise Google::Cloud::Storage::SignedUrlUnavailable
  end

  it "raises when missing signing_key" do
    credentials.issuer = "native_issuer"
    credentials.signing_key = nil

    expect {
      file.signed_url version: :v4
    }.must_raise Google::Cloud::Storage::SignedUrlUnavailable
  end

  it "raises with issuer and lambda with incorrect argument count" do
    credentials.issuer = "native_client_email"
    credentials.signing_key = PoisonSigningKey.new

    signer = lambda { puts "should raise an ArgumentError"}

    expect {
      file.signed_url issuer: "option_client_email",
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

      signed_url = file.signed_url query: { "response-content-disposition" => "attachment; filename=\"google-cloud.png\"" }, version: :v4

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

      signed_url = file.signed_url query: { disposition: :inline }, version: :v4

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
      file = Google::Cloud::Storage::File.from_gapi file_gapi, service

      Time.stub :now, Time.new(2012,1,1,0,0,0, "+00:00") do
        signing_key_mock = Minitest::Mock.new
        signing_key_mock.expect :is_a?, false, [Proc]
        signing_key_mock.expect :sign, "native-signature", [
          OpenSSL::Digest::SHA256,
          "GOOG4-RSA-SHA256\n20120101T000000Z\n20120101/auto/storage/goog4_request\n51083551bf82e79fc763d296b3b601abe50cf25dea82d5265adc883b9855f538"
        ]

        credentials.issuer = "native_client_email"
        credentials.signing_key = signing_key_mock

        signed_url = file.signed_url version: :v4

        signed_url = URI(signed_url)
        _(signed_url.host).must_equal URI(custom_endpoint).host
        signing_key_mock.verify
      end
    end

    it "returns signed_url with custom endpoint" do
      service = Google::Cloud::Storage::Service.new project, credentials, host: custom_endpoint
      file = Google::Cloud::Storage::File.from_gapi file_gapi, service

      Time.stub :now, Time.new(2012,1,1,0,0,0, "+00:00") do
        signing_key_mock = Minitest::Mock.new
        signing_key_mock.expect :is_a?, false, [Proc]
        signing_key_mock.expect :sign, "native-signature", [
          OpenSSL::Digest::SHA256,
          "GOOG4-RSA-SHA256\n20120101T000000Z\n20120101/auto/storage/goog4_request\n51083551bf82e79fc763d296b3b601abe50cf25dea82d5265adc883b9855f538"
        ]

        signed_url = file.signed_url issuer: "native_client_email", signing_key: signing_key_mock, version: :v4

        signed_url = URI(signed_url)
        _(signed_url.host).must_equal URI(custom_endpoint).host
        signing_key_mock.verify
      end
    end

    it "returns virtual-hosted-style signed_url with custom universe_domain" do
      service = Google::Cloud::Storage::Service.new project, credentials, universe_domain: custom_universe_domain
      file = Google::Cloud::Storage::File.from_gapi file_gapi, service

      Time.stub :now, Time.new(2012,1,1,0,0,0, "+00:00") do
        signing_key_mock = Minitest::Mock.new
        signing_key_mock.expect :is_a?, false, [Proc]
        signing_key_mock.expect :sign, "native-signature", [
          OpenSSL::Digest::SHA256,
          "GOOG4-RSA-SHA256\n20120101T000000Z\n20120101/auto/storage/goog4_request\n47b3942a0f300d4564f9b2a21ac298b808029392c1a341f73f006a1fd59af927"
        ]

        signed_url = file.signed_url issuer: "native_client_email",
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
      file = Google::Cloud::Storage::File.from_gapi file_gapi, service

      Time.stub :now, Time.new(2012,1,1,0,0,0, "+00:00") do
        signing_key_mock = Minitest::Mock.new
        signing_key_mock.expect :is_a?, false, [Proc]
        signing_key_mock.expect :sign, "native-signature", [
          OpenSSL::Digest::SHA256,
          "GOOG4-RSA-SHA256\n20120101T000000Z\n20120101/auto/storage/goog4_request\n771fb1c3bcbc6791a29d417511e72cdd799d9cbef0866fe8a53538793b35c188"
        ]

        signed_url = file.signed_url issuer: "native_client_email", signing_key: signing_key_mock, version: :v4

        signed_url = URI(signed_url)
        _(signed_url.scheme).must_equal "http"
        _(signed_url.host).must_equal "localhost"
        _(signed_url.port).must_equal 9000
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
