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

describe Google::Cloud::Storage::Bucket, :generate_signed_post_policy_v4, :mock_storage do
  let(:bucket_name) { "bucket" }
  let(:bucket_gapi) { Google::Apis::StorageV1::Bucket.from_json random_bucket_hash(name: bucket_name).to_json }
  let(:file_path) { "file.ext" }
  let(:custom_universe_domain) { "mydomain1.com" }
  let(:signer) { ->(_policy) { "native-signature" } }
  let(:expected_signature) { "native-signature".unpack1 "H*" }

  def build_bucket service
    Google::Cloud::Storage::Bucket.from_gapi bucket_gapi, service
  end

  it "uses the default endpoint for path-style and virtual-hosted-style URLs" do
    Time.stub :now, Time.new(2012, 1, 1, 0, 0, 0, "+00:00") do
      bucket = build_bucket storage.service

      path_post = bucket.generate_signed_post_policy_v4 file_path, issuer: "native_client_email", signer: signer
      _(path_post.url).must_equal "https://storage.googleapis.com/#{bucket_name}/"
      _(path_post.fields["key"]).must_equal file_path
      _(path_post.fields["x-goog-algorithm"]).must_equal "GOOG4-RSA-SHA256"
      _(path_post.fields["x-goog-credential"]).must_equal "native_client_email/20120101/auto/storage/goog4_request"
      _(path_post.fields["x-goog-date"]).must_equal "20120101T000000Z"
      _(path_post.fields["x-goog-signature"]).must_equal expected_signature

      vhost_post = bucket.generate_signed_post_policy_v4 file_path,
                                                         issuer: "native_client_email",
                                                         signer: signer,
                                                         virtual_hosted_style: true
      _(vhost_post.url).must_equal "https://#{bucket_name}.storage.googleapis.com/"
    end
  end

  it "respects custom universe_domain for path-style and virtual-hosted-style URLs" do
    service = Google::Cloud::Storage::Service.new project, credentials, universe_domain: custom_universe_domain
    bucket = build_bucket service

    path_post = bucket.generate_signed_post_policy_v4 file_path, issuer: "native_client_email", signer: signer
    _(path_post.url).must_equal "https://storage.#{custom_universe_domain}/#{bucket_name}/"

    vhost_post = bucket.generate_signed_post_policy_v4 file_path,
                                                       issuer: "native_client_email",
                                                       signer: signer,
                                                       virtual_hosted_style: true
    _(vhost_post.url).must_equal "https://#{bucket_name}.storage.#{custom_universe_domain}/"
  end

  it "respects custom endpoint with and without trailing slash" do
    ["https://storage.example.com/", "https://storage.example.com"].each do |endpoint|
      service = Google::Cloud::Storage::Service.new project, credentials, host: endpoint
      bucket = build_bucket service

      path_post = bucket.generate_signed_post_policy_v4 file_path, issuer: "native_client_email", signer: signer
      _(path_post.url).must_equal "https://storage.example.com/#{bucket_name}/"

      vhost_post = bucket.generate_signed_post_policy_v4 file_path,
                                                         issuer: "native_client_email",
                                                         signer: signer,
                                                         virtual_hosted_style: true
      _(vhost_post.url).must_equal "https://#{bucket_name}.storage.example.com/"
    end
  end

  it "respects custom HTTP endpoint with non-default port" do
    service = Google::Cloud::Storage::Service.new project, credentials, host: "http://localhost:9000/"
    bucket = build_bucket service

    path_post = bucket.generate_signed_post_policy_v4 file_path, issuer: "native_client_email", signer: signer
    _(path_post.url).must_equal "http://localhost:9000/#{bucket_name}/"

    vhost_post = bucket.generate_signed_post_policy_v4 file_path,
                                                       issuer: "native_client_email",
                                                       signer: signer,
                                                       virtual_hosted_style: true
    _(vhost_post.url).must_equal "http://#{bucket_name}.localhost:9000/"
  end

  it "respects custom endpoint with port and path prefix" do
    service = Google::Cloud::Storage::Service.new project, credentials, host: "https://proxy.example.com:8443/prefix/"
    bucket = build_bucket service

    path_post = bucket.generate_signed_post_policy_v4 file_path, issuer: "native_client_email", signer: signer
    _(path_post.url).must_equal "https://proxy.example.com:8443/prefix/#{bucket_name}/"

    vhost_post = bucket.generate_signed_post_policy_v4 file_path,
                                                       issuer: "native_client_email",
                                                       signer: signer,
                                                       virtual_hosted_style: true
    _(vhost_post.url).must_equal "https://#{bucket_name}.proxy.example.com:8443/prefix/"
  end

  it "preserves double slashes in endpoint path for virtual-hosted-style URLs" do
    service = Google::Cloud::Storage::Service.new project, credentials, host: "https://proxy.example.com/a//b/"
    bucket = build_bucket service

    vhost_post = bucket.generate_signed_post_policy_v4 file_path,
                                                       issuer: "native_client_email",
                                                       signer: signer,
                                                       virtual_hosted_style: true
    _(vhost_post.url).must_equal "https://#{bucket_name}.proxy.example.com/a//b/"
  end

  it "prefers bucket_bound_hostname and scheme over custom endpoint" do
    service = Google::Cloud::Storage::Service.new project, credentials, universe_domain: custom_universe_domain
    bucket = build_bucket service

    post = bucket.generate_signed_post_policy_v4 file_path,
                                                 issuer: "native_client_email",
                                                 signer: signer,
                                                 scheme: "http",
                                                 bucket_bound_hostname: "cdn.example.com"
    _(post.url).must_equal "http://cdn.example.com/"
  end

  it "skips endpoint validation with bucket_bound_hostname" do
    service = Google::Cloud::Storage::Service.new project, credentials, host: "localhost:9000"
    bucket = build_bucket service

    post = bucket.generate_signed_post_policy_v4 file_path,
                                                 issuer: "native_client_email",
                                                 signer: signer,
                                                 scheme: "http",
                                                 bucket_bound_hostname: "cdn.example.com"
    _(post.url).must_equal "http://cdn.example.com/"
  end

  ["storage.example.com/", "localhost:9000", "", "ftp://example.com/"].each do |bad_endpoint|
    [false, true].each do |virtual_hosted_style|
      it "raises ArgumentError without calling signer for an invalid endpoint (#{bad_endpoint.inspect}, virtual_hosted_style: #{virtual_hosted_style})" do
        service = Google::Cloud::Storage::Service.new project, credentials, host: bad_endpoint
        bucket = build_bucket service
        signer_called = false
        failing_signer = lambda do |_s|
          signer_called = true
          "sig"
        end

        error = expect do
          bucket.generate_signed_post_policy_v4 file_path,
                                                issuer: "native_client_email",
                                                signer: failing_signer,
                                                virtual_hosted_style: virtual_hosted_style
        end.must_raise ArgumentError
        _(signer_called).must_equal false
        _(error.message).must_include "https://storage.example.com/"
      end
    end
  end
end
