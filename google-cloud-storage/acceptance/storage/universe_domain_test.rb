# Copyright 2024 Google LLC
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

require "storage_helper"
require "net/http"
require "tempfile"
require "uri"

describe Google::Cloud::Storage, :universe_domain do
  if ENV["KOKORO_GFILE_DIR"]
    begin
      # Fetch secret values from the secret_manager path
      TEST_UNIVERSE_PROJECT_ID = File.read(File.realpath(File.join(ENV["KOKORO_GFILE_DIR"], "secret_manager", "client-library-test-universe-project-id")))
      TEST_UNIVERSE_LOCATION = File.read(File.realpath(File.join(ENV["KOKORO_GFILE_DIR"], "secret_manager", "client-library-test-universe-storage-location")))
      TEST_UNIVERSE_DOMAIN = File.read(File.realpath(File.join( ENV["KOKORO_GFILE_DIR"], "secret_manager", "client-library-test-universe-domain")))
      TEST_UNIVERSE_DOMAIN_CREDENTIAL = File.realpath(File.join( ENV["KOKORO_GFILE_DIR"], "secret_manager", "client-library-test-universe-domain-credential"))
    rescue StandardError => e
      puts "Unable to load universe domain secrets: #{e.message}"
      next
    end

    let :ud_storage do
      Google::Cloud::Storage.new(
        project_id: TEST_UNIVERSE_PROJECT_ID,
        credentials: TEST_UNIVERSE_DOMAIN_CREDENTIAL,
        universe_domain: TEST_UNIVERSE_DOMAIN
      )
    end
    let(:t) { Time.now.utc.iso8601.gsub ":", "-" }
    let(:ud_bucket_name) { "ud-test-ruby-bucket-#{t}-#{SecureRandom.hex(4)}".downcase }

    after do
      begin
        ud_bucket = ud_storage.bucket ud_bucket_name
        if ud_bucket
          ud_bucket.files.all(&:delete)
          safe_gcs_execute { ud_bucket.delete }
        end
      rescue StandardError => e
        puts "Failed to clean up bucket #{ud_bucket_name}: #{e.message}"
      end
    end

    it "validates presense of test project secret values" do
      refute_nil TEST_UNIVERSE_PROJECT_ID, "TEST_UNIVERSE_PROJECT_ID should not be nil"
      refute_nil TEST_UNIVERSE_LOCATION, "TEST_UNIVERSE_LOCATION should not be nil"
      refute_nil TEST_UNIVERSE_DOMAIN, "TEST_UNIVERSE_DOMAIN should not be nil"
      refute_nil TEST_UNIVERSE_DOMAIN_CREDENTIAL, "TEST_UNIVERSE_DOMAIN_CREDENTIAL should not be nil"
    end

    it "creates a new bucket and uploads an object with universe_domain" do
      # Create a bucket
      ud_bucket =  ud_storage.create_bucket ud_bucket_name, location: TEST_UNIVERSE_LOCATION 
      _(ud_bucket).wont_be_nil
      _(ud_bucket.name).must_equal ud_bucket_name
      # Upload an object
      ud_file_name = "ud-test-file"
      ud_payload = StringIO.new "Hello world!"
      ud_file = ud_bucket.create_file ud_payload, ud_file_name
      _(ud_file.name).must_equal ud_file_name

      expected_public_url = "https://storage.#{TEST_UNIVERSE_DOMAIN}/#{ud_bucket_name}/#{ud_file_name}"
      _(ud_file.public_url).must_equal expected_public_url
      _(ud_file.url).must_equal expected_public_url
      _(ud_file.public_url(protocol: :http)).must_equal "http://storage.#{TEST_UNIVERSE_DOMAIN}/#{ud_bucket_name}/#{ud_file_name}"
      # Read the file uploaded
      uploaded_ud_file = ud_bucket.file ud_file_name
      _(uploaded_ud_file.name).must_equal ud_file_name

      # Delete the object
      uploaded_ud_file.delete
      _(ud_bucket.file uploaded_ud_file.name).must_be_nil

      # Delete the bucket
      ud_bucket.delete
      bucket= ud_storage.bucket ud_bucket_name
      assert_nil bucket, "Bucket #{ud_bucket_name} should not exist"
    end

    it "generates and downloads from a V4 signed URL with universe_domain" do
      skip "Requires service account signing key" unless signing_key_available? ud_storage

      ud_bucket = ud_storage.create_bucket ud_bucket_name, location: TEST_UNIVERSE_LOCATION
      ud_file_name = "ud-signed-url-v4-file"
      ud_file = ud_bucket.create_file StringIO.new("Hello world!"), ud_file_name

      url = ud_file.signed_url method: "GET", expires: 300, version: :v4
      uri = URI url
      _(uri.host).must_equal "storage.#{TEST_UNIVERSE_DOMAIN}"

      http = Net::HTTP.new uri.host, uri.port
      http.use_ssl = uri.scheme == "https"
      http.ca_file ||= ENV["SSL_CERT_FILE"] if ENV["SSL_CERT_FILE"]

      resp = http.get uri.request_uri
      _(resp.code).must_equal "200"
      _(resp.body).must_equal "Hello world!"
    end

    it "generates and uploads with a V4 signed POST policy with universe_domain" do
      skip "Requires service account signing key" unless signing_key_available? ud_storage

      ud_bucket = ud_storage.create_bucket ud_bucket_name, location: TEST_UNIVERSE_LOCATION
      ud_file_name = "ud-post-v4-file"
      payload = "Hello V4 POST!"

      post_object = ud_bucket.generate_signed_post_policy_v4 ud_file_name, expires: 60
      _(post_object.url).must_equal "https://storage.#{TEST_UNIVERSE_DOMAIN}/#{ud_bucket_name}/"

      uri = URI.parse post_object.url
      response = Tempfile.open ["ud-post-v4", ".txt"] do |tmpfile|
        tmpfile.binmode
        tmpfile.write payload
        tmpfile.flush

        File.open tmpfile.path, "rb" do |io|
          form_data = post_object.fields.map { |key, value| [key, value] }
          form_data.push ["file", io]

          http = Net::HTTP.new uri.host, uri.port
          http.use_ssl = uri.scheme == "https"
          http.ca_file ||= ENV["SSL_CERT_FILE"] if ENV["SSL_CERT_FILE"]
          request = Net::HTTP::Post.new uri.request_uri
          request.set_form form_data, "multipart/form-data"
          http.request request
        end
      end

      _(response.code).must_equal "204"
      uploaded = ud_bucket.file ud_file_name
      _(uploaded).wont_be :nil?
      downloaded = uploaded.download StringIO.new
      downloaded.rewind
      _(downloaded.read).must_equal payload
    end

    it "generates and uploads with a V2 signed POST policy with universe_domain" do
      skip "Requires service account signing key" unless signing_key_available? ud_storage

      ud_bucket = ud_storage.create_bucket ud_bucket_name, location: TEST_UNIVERSE_LOCATION
      ud_file_name = "ud-post-v2-file"
      payload = "Hello V2 POST!"
      policy = {
        expiration: (Time.now + 600).iso8601,
        conditions: [["starts-with", "$key", ""]]
      }

      post_object = ud_bucket.post_object ud_file_name, policy: policy
      _(post_object.url).must_equal "https://storage.#{TEST_UNIVERSE_DOMAIN}"

      uri = URI.parse post_object.url
      response = Tempfile.open ["ud-post-v2", ".txt"] do |tmpfile|
        tmpfile.binmode
        tmpfile.write payload
        tmpfile.flush

        File.open tmpfile.path, "rb" do |io|
          form_data = [
            ["key", post_object.fields[:key]],
            ["GoogleAccessId", post_object.fields[:GoogleAccessId]],
            ["policy", post_object.fields[:policy]],
            ["signature", post_object.fields[:signature]],
            ["file", io]
          ]

          http = Net::HTTP.new uri.host, uri.port
          http.use_ssl = uri.scheme == "https"
          http.ca_file ||= ENV["SSL_CERT_FILE"] if ENV["SSL_CERT_FILE"]
          request = Net::HTTP::Post.new uri.request_uri
          request.set_form form_data, "multipart/form-data"
          http.request request
        end
      end

      _(response.code).must_equal "204"
      uploaded = ud_bucket.file ud_file_name
      _(uploaded).wont_be :nil?
      downloaded = uploaded.download StringIO.new
      downloaded.rewind
      _(downloaded.read).must_equal payload
    end

    def signing_key_available? client
      creds = client.service.credentials
      auth_client = creds.respond_to?(:client) ? creds.client : creds
      auth_client.respond_to?(:signing_key) && !auth_client.signing_key.nil?
    end
  end
end
