# Copyright 2017 Google LLC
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

describe Google::Cloud::Storage::File, :lazy, :mock_storage do
  let(:bucket_name) { "bucket" }
  let(:bucket_gapi) { Google::Apis::StorageV1::Bucket.from_json random_bucket_hash(name: bucket_name).to_json }
  let(:bucket) { Google::Cloud::Storage::Bucket.from_gapi bucket_gapi, storage.service }
  let(:bucket_user_project) { Google::Cloud::Storage::Bucket.from_gapi bucket_gapi, storage.service, user_project: true }

  # let(:file_hash) { random_file_hash bucket.name, "file.ext" }
  # let(:file_gapi) { Google::Apis::StorageV1::Object.from_json file_hash.to_json }
  let(:file_name) { "file.ext" }
  let(:file) { Google::Cloud::Storage::File.new_lazy bucket_name, file_name, storage.service }
  let(:file_user_project) { Google::Cloud::Storage::File.new_lazy bucket_name, file_name, storage.service, user_project: true }
  let(:generation) { 1234567890 }
  let(:generations) { [1234567894, 1234567893, 1234567892, 1234567891] }
  let(:file_gapis) do
    generations.map { |g| Google::Apis::StorageV1::Object.from_json(random_file_hash(bucket.name, file.name, g).to_json) }
  end
  let(:metageneration) { 6 }

  let(:rewrite_response) do
    rewrite_resource = Google::Apis::StorageV1::Object.from_json random_file_hash(bucket_name, file_name).to_json
    done_rewrite rewrite_resource
  end

  let(:encryption_key) { "y\x03\"\x0E\xB6\xD3\x9B\x0E\xAB*\x19\xFAv\xDEY\xBEI\xF8ftA|[z\x1A\xFBE\xDE\x97&\xBC\xC7" }
  let(:encryption_key_sha256) { "5\x04_\xDF\x1D\x8A_d\xFEK\e6p[XZz\x13s]E\xF6\xBB\x10aQH\xF6o\x14f\xF9" }
  let(:key_headers) do {
      "x-goog-encryption-algorithm"  => "AES256",
      "x-goog-encryption-key"        => Base64.strict_encode64(encryption_key),
      "x-goog-encryption-key-sha256" => Base64.strict_encode64(encryption_key_sha256)
    }
  end
  let(:copy_key_headers) do {
      "x-goog-copy-source-encryption-algorithm"  => "AES256",
      "x-goog-copy-source-encryption-key"        => Base64.strict_encode64(encryption_key),
      "x-goog-copy-source-encryption-key-sha256" => Base64.strict_encode64(encryption_key_sha256),
      "x-goog-encryption-algorithm"  => "AES256",
      "x-goog-encryption-key"        => Base64.strict_encode64(encryption_key),
      "x-goog-encryption-key-sha256" => Base64.strict_encode64(encryption_key_sha256)
    }
  end
  let(:key_options) { { header: key_headers } }
  let(:copy_key_options) { { header: copy_key_headers } }

  let(:source_encryption_key) { "T\x80\xC2}\x91R\xD2\x05\fTo\xD4\xB3+\xAE\xBCbd\xD1\x81|\xCD\x06%\xC8|\xA2\x17\xF6\xB4^\xD0" }
  let(:source_encryption_key_sha256) { "\x03(M#\x1D(BF\x12$T\xD4\xDCP\xE6\x98\a\xEB'\x8A\xB9\x89\xEEM)\x94\xFD\xE3VR*\x86" }
  let(:source_key_headers) do {
      "x-goog-copy-source-encryption-algorithm"  => "AES256",
      "x-goog-copy-source-encryption-key"        => Base64.strict_encode64(source_encryption_key),
      "x-goog-copy-source-encryption-key-sha256" => Base64.strict_encode64(source_encryption_key_sha256)
    }
  end

  it "knows its attributes" do
    file_hash = {}
    _(file.id).must_be :nil?
    _(file.name).must_equal file_name
    _(file.created_at).must_be :nil?
    _(file.api_url).must_be :nil?
    _(file.media_url).must_be :nil?
    _(file.public_url).must_equal "https://storage.googleapis.com/#{bucket_name}/#{file_name}"
    _(file.public_url(protocol: :http)).must_equal "http://storage.googleapis.com/#{file.bucket}/#{file.name}"
    _(file.url).must_equal file.public_url

    _(file.md5).must_be :nil?
    _(file.crc32c).must_be :nil?
    _(file.etag).must_be :nil?

    _(file.cache_control).must_be :nil?
    _(file.content_disposition).must_be :nil?
    _(file.content_encoding).must_be :nil?
    _(file.content_language).must_be :nil?
    _(file.content_type).must_be :nil?
    _(file.custom_time).must_be :nil?

    _(file.metadata).must_be_kind_of Hash
    _(file.metadata).must_be :empty?
  end

  it "can delete itself" do
    mock = Minitest::Mock.new
    mock.expect :delete_object, nil, [bucket.name, file.name], **delete_object_args(options: {retries: 0})

    file.service.mocked_service = mock

    file.delete

    mock.verify
  end

  it "can delete itself with generation set to true" do
    mock = Minitest::Mock.new
    mock.expect :delete_object, nil, [bucket.name, file.name], **delete_object_args(options: {retries: 0})

    file.service.mocked_service = mock

    _(file.generation).must_be :nil?
    file.delete generation: true

    mock.verify
  end

  it "can delete itself when having a generation and with generation set to true" do
    mock = Minitest::Mock.new
    mock.expect :delete_object, nil, [bucket.name, file.name], **delete_object_args(generation: generation)

    file.service.mocked_service = mock

    file.gapi.generation = generation
    _(file.generation).must_equal generation
    file.delete generation: true

    mock.verify
  end

  it "can delete itself with generation set to a generation" do
    mock = Minitest::Mock.new
    mock.expect :delete_object, nil, [bucket.name, file.name], **delete_object_args(generation: generation)

    file.service.mocked_service = mock

    file.delete generation: generation

    mock.verify
  end

  it "can delete itself with user_project set to true" do
    mock = Minitest::Mock.new
    mock.expect :delete_object, nil, [bucket.name, file_user_project.name], **delete_object_args(user_project: "test", options: {retries: 0})

    file_user_project.service.mocked_service = mock

    file_user_project.delete

    mock.verify
  end

  it "can delete itself with generation set to true and user_project set to true" do
    mock = Minitest::Mock.new
    mock.expect :delete_object, nil, [bucket.name, file_user_project.name], **delete_object_args(user_project: "test", options: {retries: 0})

    file_user_project.service.mocked_service = mock

    _(file_user_project.generation).must_be :nil?
    file_user_project.delete generation: true

    mock.verify
  end

  it "can delete itself when having a generation and with generation set to true and user_project set to true" do
    mock = Minitest::Mock.new
    mock.expect :delete_object, nil, [bucket.name, file_user_project.name], **delete_object_args(generation: generation, user_project: "test")

    file_user_project.service.mocked_service = mock

    file_user_project.gapi.generation = generation
    _(file_user_project.generation).must_equal generation
    file_user_project.delete generation: true

    mock.verify
  end

  it "can delete itself with generation set to a generation and user_project set to true" do
    mock = Minitest::Mock.new
    mock.expect :delete_object, nil, [bucket.name, file_user_project.name], **delete_object_args(generation: generation, user_project: "test")

    file_user_project.service.mocked_service = mock

    file_user_project.delete generation: generation

    mock.verify
  end

  it "can download itself to a file" do
    # Stub the md5 to match.
    def file.md5
      "1B2M2Y8AsgTpgAmY7PhCfg=="
    end

    Tempfile.open "google-cloud" do |tmpfile|
      # write to the file since the mocked call won't
      tmpfile.write "yay!"

      mock = Minitest::Mock.new
      mock.expect :get_object, [tmpfile, download_http_resp],
        [bucket_name, file_name], download_dest: tmpfile, generation: nil, user_project: nil, options: {}

      bucket.service.mocked_service = mock

      downloaded = file.download tmpfile
      _(downloaded).must_be_kind_of Tempfile

      mock.verify
    end
  end

  it "can download itself to a file by path" do
    # Stub the md5 to match.
    def file.md5
      "1B2M2Y8AsgTpgAmY7PhCfg=="
    end

    Tempfile.open "google-cloud" do |tmpfile|
      # write to the file since the mocked call won't
      tmpfile.write "yay!"

      mock = Minitest::Mock.new
      mock.expect :get_object, [tmpfile, download_http_resp],
        [bucket_name, file_name], download_dest: tmpfile.path, generation: nil, user_project: nil, options: {}

      bucket.service.mocked_service = mock

      downloaded = file.download tmpfile.path
      _(downloaded).must_be_kind_of Tempfile

      mock.verify
    end
  end

  it "can download itself to a file with user_project set to true" do
    # Stub the md5 to match.
    def file_user_project.md5
      "1B2M2Y8AsgTpgAmY7PhCfg=="
    end

    Tempfile.open "google-cloud" do |tmpfile|
      # write to the file since the mocked call won't
      tmpfile.write "yay!"

      mock = Minitest::Mock.new
      mock.expect :get_object, [tmpfile, download_http_resp],
        [bucket.name, file_user_project.name], download_dest: tmpfile, generation: nil, user_project: "test", options: {}

      bucket.service.mocked_service = mock

      downloaded = file_user_project.download tmpfile
      _(downloaded).must_be_kind_of Tempfile

      mock.verify
    end
  end

  it "can download itself to an IO" do
    # Stub the md5 to match.
    def file.md5
      "X7A8HRvZUCT5gbq0KNDL8Q=="
    end

    downloadio = StringIO.new

    mock = Minitest::Mock.new
    mock.expect :get_object, [StringIO.new("yay!"), download_http_resp],
      [bucket_name, file_name], download_dest: downloadio, generation: nil, user_project: nil, options: {}

    bucket.service.mocked_service = mock

    downloaded = file.download downloadio
    _(downloaded).must_be_kind_of StringIO

    mock.verify
  end

  it "can download itself by specifying an IO" do
    # Stub the md5 to match.
    def file.md5
      "X7A8HRvZUCT5gbq0KNDL8Q=="
    end

    downloadio = StringIO.new

    mock = Minitest::Mock.new
    mock.expect :get_object, [StringIO.new("yay!"), download_http_resp],
      [bucket_name, file_name], download_dest: downloadio, generation: nil, user_project: nil, options: {}

    bucket.service.mocked_service = mock
    
    downloaded = file.download downloadio
    _(downloaded).must_be_kind_of StringIO
    _(downloadio).must_equal downloadio # should be the same object

    mock.verify
  end

  it "can download itself with customer-supplied encryption key" do
    # Stub the md5 to match.
    def file.md5
      "1B2M2Y8AsgTpgAmY7PhCfg=="
    end

    Tempfile.open "google-cloud" do |tmpfile|
      # write to the file since the mocked call won't
      tmpfile.write "yay!"

      mock = Minitest::Mock.new
      mock.expect :get_object, [nil, download_http_resp], # using encryption keys seems to return nil
        [bucket_name, file_name], download_dest: tmpfile, generation: nil, user_project: nil, options: key_options

      bucket.service.mocked_service = mock

      downloaded = file.download tmpfile, encryption_key: encryption_key
      _(downloaded.path).must_equal tmpfile.path

      mock.verify
    end
  end

  describe "verified downloads" do
    it "verifies crc32c by default" do
      # Stub these values
      def file.md5; "md5="; end
      def file.crc32c; "crc32c="; end

      Tempfile.open "google-cloud" do |tmpfile|
        mock = Minitest::Mock.new
        mock.expect :get_object, [tmpfile, download_http_resp],
          [bucket_name, file_name], download_dest: tmpfile, generation: nil, user_project: nil, options: {}

        bucket.service.mocked_service = mock

        stubbed_md5 = lambda { |_| fail "Should not be called!" }
        mocked_crc32c = Minitest::Mock.new
        mocked_crc32c.expect :crc32c_mock, file.crc32c
        stubbed_crc32c = lambda { |_| mocked_crc32c.crc32c_mock }

        Google::Cloud::Storage::File::Verifier.stub :md5_for, stubbed_md5 do
          Google::Cloud::Storage::File::Verifier.stub :crc32c_for, stubbed_crc32c do
            file.download tmpfile
          end
        end
        mocked_crc32c.verify
        mock.verify
      end
    end

    it "verifies m5d when specified" do
      # Stub these values
      def file.md5; "md5="; end
      def file.crc32c; "crc32c="; end

      Tempfile.open "google-cloud" do |tmpfile|
        mock = Minitest::Mock.new
        mock.expect :get_object, [tmpfile, download_http_resp],
          [bucket_name, file_name], download_dest: tmpfile, generation: nil, user_project: nil, options: {}

        bucket.service.mocked_service = mock

        mocked_md5 = Minitest::Mock.new
        mocked_md5.expect :md5_mock, file.md5
        stubbed_md5 = lambda { |_| mocked_md5.md5_mock }
        stubbed_crc32c = lambda { |_| fail "Should not be called!" }

        Google::Cloud::Storage::File::Verifier.stub :md5_for, stubbed_md5 do
          Google::Cloud::Storage::File::Verifier.stub :crc32c_for, stubbed_crc32c do
            file.download tmpfile, verify: :md5
          end
        end
        mocked_md5.verify
        mock.verify
      end
    end

    it "verifies crc32c when specified" do
      # Stub these values
      def file.md5; "md5="; end
      def file.crc32c; "crc32c="; end

      Tempfile.open "google-cloud" do |tmpfile|
        mock = Minitest::Mock.new
        mock.expect :get_object, [tmpfile, download_http_resp],
          [bucket_name, file_name], download_dest: tmpfile, generation: nil, user_project: nil, options: {}

        bucket.service.mocked_service = mock

        stubbed_md5 = lambda { |_| fail "Should not be called!" }
        mocked_crc32c = Minitest::Mock.new
        mocked_crc32c.expect :crc32c_mock, file.crc32c
        stubbed_crc32c = lambda { |_| mocked_crc32c.crc32c_mock }

        Google::Cloud::Storage::File::Verifier.stub :md5_for, stubbed_md5 do
          Google::Cloud::Storage::File::Verifier.stub :crc32c_for, stubbed_crc32c do
            file.download tmpfile, verify: :crc32c
          end
        end
        mocked_crc32c.verify
        mock.verify
      end
    end

    it "verifies m5d and crc32c when specified" do
      # Stub these values
      def file.md5; "md5="; end
      def file.crc32c; "crc32c="; end

      Tempfile.open "google-cloud" do |tmpfile|
        mock = Minitest::Mock.new
        mock.expect :get_object, [tmpfile, download_http_resp],
          [bucket_name, file_name], download_dest: tmpfile, generation: nil, user_project: nil, options: {}

        bucket.service.mocked_service = mock

        mocked_md5 = Minitest::Mock.new
        mocked_md5.expect :md5_mock, file.md5
        stubbed_md5 = lambda { |_| mocked_md5.md5_mock }

        mocked_crc32c = Minitest::Mock.new
        mocked_crc32c.expect :crc32c_mock, file.crc32c
        stubbed_crc32c = lambda { |_| mocked_crc32c.crc32c_mock }

        Google::Cloud::Storage::File::Verifier.stub :md5_for, stubbed_md5 do
          Google::Cloud::Storage::File::Verifier.stub :crc32c_for, stubbed_crc32c do
            file.download tmpfile, verify: :all
          end
        end
        mocked_md5.verify
        mocked_crc32c.verify
        mock.verify
      end
    end

    it "doesn't verify at all when specified" do
      # Stub these values
      def file.md5; "md5="; end
      def file.crc32c; "crc32c="; end

      Tempfile.open "google-cloud" do |tmpfile|
        mock = Minitest::Mock.new
        mock.expect :get_object, [tmpfile, download_http_resp],
          [bucket_name, file_name], download_dest: tmpfile, generation: nil, user_project: nil, options: {}

        bucket.service.mocked_service = mock

        stubbed_md5 = lambda { |_| fail "Should not be called!" }
        stubbed_crc32c = lambda { |_| fail "Should not be called!" }

        Google::Cloud::Storage::File::Verifier.stub :md5_for, stubbed_md5 do
          Google::Cloud::Storage::File::Verifier.stub :crc32c_for, stubbed_crc32c do
            file.download tmpfile, verify: :none
          end
        end

        mock.verify
      end
    end

    it "raises when verification fails" do
      # Stub these values
      def file.md5; "md5="; end
      def file.crc32c; "crc32c="; end

      Tempfile.open "google-cloud" do |tmpfile|
        mock = Minitest::Mock.new
        mock.expect :get_object, [tmpfile, download_http_resp],
          [bucket_name, file_name], download_dest: tmpfile.path, generation: nil, user_project: nil, options: {}

        bucket.service.mocked_service = mock

        stubbed_md5 = lambda { |_| fail "Should not be called!" }
        mocked_crc32c = Minitest::Mock.new
        mocked_crc32c.expect :crc32c_mock, "NOPE!"
        stubbed_crc32c = lambda { |_| mocked_crc32c.crc32c_mock }

        Google::Cloud::Storage::File::Verifier.stub :md5_for, stubbed_md5 do
          Google::Cloud::Storage::File::Verifier.stub :crc32c_for, stubbed_crc32c do
            assert_raises Google::Cloud::Storage::FileVerificationError do
              file.download tmpfile.path
            end
          end
        end
        mocked_crc32c.verify
        mock.verify
      end
    end
  end

  it "can copy itself in the same bucket" do
    mock = Minitest::Mock.new
    mock.expect :rewrite_object, rewrite_response,
      [bucket.name, file.name, bucket.name, "new-file.ext", nil], **rewrite_object_args(options: {retries: 0})

    file.service.mocked_service = mock

    file.copy "new-file.ext"

    mock.verify
  end

  it "can copy itself in the same bucket with generation" do
    mock = Minitest::Mock.new
    mock.expect :rewrite_object, rewrite_response,
      [bucket.name, file.name, bucket.name, "new-file.ext", nil], **rewrite_object_args(source_generation: 123, options: {retries: 0})

    file.service.mocked_service = mock

    file.copy "new-file.ext", generation: 123

    mock.verify
  end

  it "can copy itself in the same bucket with predefined ACL" do
    mock = Minitest::Mock.new
    mock.expect :rewrite_object, rewrite_response,
      [bucket.name, file.name, bucket.name, "new-file.ext", nil], **rewrite_object_args(destination_predefined_acl: "private", options: {retries: 0})

    file.service.mocked_service = mock

    file.copy "new-file.ext", acl: "private"

    mock.verify
  end

  it "can copy itself in the same bucket with ACL alias" do
    mock = Minitest::Mock.new
    mock.expect :rewrite_object, rewrite_response,
      [bucket.name, file.name, bucket.name, "new-file.ext", nil], **rewrite_object_args(destination_predefined_acl: "publicRead", options: {retries: 0})

    file.service.mocked_service = mock

    file.copy "new-file.ext", acl: :public

    mock.verify
  end

  it "can copy itself with customer-supplied encryption key" do
    mock = Minitest::Mock.new
    mock.expect :rewrite_object, rewrite_response,
      [bucket.name, file.name, bucket.name, "new-file.ext", nil], **rewrite_object_args(rewrite_token: nil, user_project: nil, options: copy_key_options.merge(retries: 0))

    file.service.mocked_service = mock

    file.copy "new-file.ext", encryption_key: encryption_key

    mock.verify
  end

  it "can copy itself with user_project set to true" do
    mock = Minitest::Mock.new
    mock.expect :rewrite_object, rewrite_response,
      [bucket.name, file_user_project.name, bucket.name, "new-file.ext", nil], **rewrite_object_args(rewrite_token: nil, user_project: "test", options: {retries: 0})

    file_user_project.service.mocked_service = mock

    copied = file_user_project.copy "new-file.ext"
    _(copied.user_project).must_equal true

    mock.verify
  end

  it "can copy itself to a different bucket" do
    mock = Minitest::Mock.new
    mock.expect :rewrite_object, rewrite_response,
      [bucket.name, file.name, "new-bucket", "new-file.ext", nil], **rewrite_object_args(options: {retries: 0})

    file.service.mocked_service = mock

    file.copy "new-bucket", "new-file.ext"

    mock.verify
  end

  it "can copy itself to a different bucket with generation" do
    mock = Minitest::Mock.new
    mock.expect :rewrite_object, rewrite_response,
      [bucket.name, file.name, "new-bucket", "new-file.ext", nil], **rewrite_object_args(source_generation: 123, options: {retries: 0})

    file.service.mocked_service = mock

    file.copy "new-bucket", "new-file.ext", generation: 123

    mock.verify
  end

  it "can copy itself to a different bucket with predefined ACL" do
    mock = Minitest::Mock.new
    mock.expect :rewrite_object, rewrite_response,
      [bucket.name, file.name, "new-bucket", "new-file.ext", nil], **rewrite_object_args(destination_predefined_acl: "private", options: {retries: 0})

    file.service.mocked_service = mock

    file.copy "new-bucket", "new-file.ext", acl: "private"

    mock.verify
  end

  it "can copy itself to a different bucket with ACL alias" do
    mock = Minitest::Mock.new
    mock.expect :rewrite_object, rewrite_response,
      [bucket.name, file.name, "new-bucket", "new-file.ext", nil], **rewrite_object_args(destination_predefined_acl: "publicRead", options: {retries: 0})

    file.service.mocked_service = mock

    file.copy "new-bucket", "new-file.ext", acl: :public

    mock.verify
  end

  it "can copy itself to a different bucket with customer-supplied encryption key" do
    mock = Minitest::Mock.new
    mock.expect :rewrite_object, rewrite_response,
      [bucket.name, file.name, "new-bucket", "new-file.ext", nil], **rewrite_object_args(rewrite_token: nil, user_project: nil, options: copy_key_options.merge(retries: 0))

    file.service.mocked_service = mock

    file.copy "new-bucket", "new-file.ext", encryption_key: encryption_key

    mock.verify
  end

  it "can copy itself calling rewrite multiple times" do
    mock = Minitest::Mock.new
    mock.expect :rewrite_object, undone_rewrite("notyetcomplete"),
      [bucket.name, file.name, bucket.name, "new-file.ext", nil], **rewrite_object_args(options: {retries: 0})
    mock.expect :rewrite_object, undone_rewrite("keeptrying"),
      [bucket.name, file.name, bucket.name, "new-file.ext", nil], **rewrite_object_args(rewrite_token: "notyetcomplete", options: {retries: 0})
    mock.expect :rewrite_object, undone_rewrite("almostthere"),
      [bucket.name, file.name, bucket.name, "new-file.ext", nil], **rewrite_object_args(rewrite_token: "keeptrying", options: {retries: 0})
    mock.expect :rewrite_object, rewrite_response,
      [bucket.name, file.name, bucket.name, "new-file.ext", nil], **rewrite_object_args(rewrite_token: "almostthere", options: {retries: 0})

    file.service.mocked_service = mock

    # mock out sleep to make the test run faster
    def file.sleep *args
    end

    file.copy "new-file.ext"

    mock.verify
  end

  it "can copy itself calling rewrite multiple times with user_project set to true" do
    mock = Minitest::Mock.new
    mock.expect :rewrite_object, undone_rewrite("notyetcomplete"),
      [bucket.name, file_user_project.name, bucket.name, "new-file.ext", nil], **rewrite_object_args(rewrite_token: nil, user_project: "test", options: {retries: 0})
    mock.expect :rewrite_object, undone_rewrite("keeptrying"),
      [bucket.name, file_user_project.name, bucket.name, "new-file.ext", nil], **rewrite_object_args(rewrite_token: "notyetcomplete", user_project: "test", options: {retries: 0})
    mock.expect :rewrite_object, undone_rewrite("almostthere"),
      [bucket.name, file_user_project.name, bucket.name, "new-file.ext", nil], **rewrite_object_args(rewrite_token: "keeptrying", user_project: "test", options: {retries: 0})
    mock.expect :rewrite_object, rewrite_response,
      [bucket.name, file_user_project.name, bucket.name, "new-file.ext", nil], **rewrite_object_args(rewrite_token: "almostthere", user_project: "test", options: {retries: 0})

    file_user_project.service.mocked_service = mock

    # mock out sleep to make the test run faster
    def file_user_project.sleep *args
    end

    copied = file_user_project.copy "new-file.ext"
    _(copied.user_project).must_equal true

    mock.verify
  end

  it "can copy itself while updating its attributes" do
    mock = Minitest::Mock.new
    update_file_gapi = Google::Apis::StorageV1::Object.new
    update_file_gapi.cache_control = "private, max-age=0, no-cache"
    update_file_gapi.content_disposition = "inline; filename=filename.ext"
    update_file_gapi.content_encoding = "deflate"
    update_file_gapi.content_language = "de"
    update_file_gapi.content_type = "application/json"
    update_file_gapi.metadata = { "player" => "Bob", "score" => "10" }
    update_file_gapi.storage_class = "NEARLINE"

    mock.expect :rewrite_object, rewrite_response,
      [bucket.name, file.name, bucket.name, "new-file.ext", update_file_gapi], **rewrite_object_args(options: {retries: 0})

    file.service.mocked_service = mock

    file.copy "new-file.ext" do |f|
      f.cache_control = "private, max-age=0, no-cache"
      f.content_disposition = "inline; filename=filename.ext"
      f.content_encoding = "deflate"
      f.content_language = "de"
      f.content_type = "application/json"
      f.metadata["player"] = "Bob"
      f.metadata["score"] = "10"
      f.storage_class = :nearline
    end

    mock.verify
  end

  it "can copy itself while updating its attributes with force_copy_metadata set to true" do
    mock = Minitest::Mock.new
    update_file_gapi = Google::Apis::StorageV1::Object.new
    update_file_gapi.cache_control = "private, max-age=0, no-cache"
    update_file_gapi.content_disposition = "inline; filename=filename.ext"
    update_file_gapi.content_encoding = "deflate"
    update_file_gapi.content_language = "de"
    update_file_gapi.content_type = "application/json"
    update_file_gapi.metadata = { "player" => "Bob", "score" => "10" }
    update_file_gapi.storage_class = "NEARLINE"

    mock.expect :rewrite_object, rewrite_response,
      [bucket.name, file.name, bucket.name, "new-file.ext", update_file_gapi], **rewrite_object_args(options: {retries: 0})

    file.service.mocked_service = mock

    file.copy "new-file.ext", force_copy_metadata: true do |f|
      f.cache_control = "private, max-age=0, no-cache"
      f.content_disposition = "inline; filename=filename.ext"
      f.content_encoding = "deflate"
      f.content_language = "de"
      f.content_type = "application/json"
      f.metadata["player"] = "Bob"
      f.metadata["score"] = "10"
      f.storage_class = :nearline
    end

    mock.verify
  end

  it "can copy itself while updating its attributes with user_project set to true" do
    mock = Minitest::Mock.new
    update_file_gapi = Google::Apis::StorageV1::Object.new
    update_file_gapi.cache_control = "private, max-age=0, no-cache"
    update_file_gapi.content_disposition = "inline; filename=filename.ext"
    update_file_gapi.content_encoding = "deflate"
    update_file_gapi.content_language = "de"
    update_file_gapi.content_type = "application/json"
    update_file_gapi.metadata = { "player" => "Bob", "score" => "10" }
    update_file_gapi.storage_class = "NEARLINE"

    mock.expect :rewrite_object, rewrite_response,
      [bucket.name, file_user_project.name, bucket.name, "new-file.ext", update_file_gapi], **rewrite_object_args(rewrite_token: nil, user_project: "test", options: {retries: 0})

    file_user_project.service.mocked_service = mock

    copied = file_user_project.copy "new-file.ext" do |f|
      f.cache_control = "private, max-age=0, no-cache"
      f.content_disposition = "inline; filename=filename.ext"
      f.content_encoding = "deflate"
      f.content_language = "de"
      f.content_type = "application/json"
      f.metadata["player"] = "Bob"
      f.metadata["score"] = "10"
      f.storage_class = :nearline
    end
    _(copied.user_project).must_equal true

    mock.verify
  end

  it "can rotate its customer-supplied encryption keys" do
    mock = Minitest::Mock.new
    options = { header: source_key_headers.merge(key_headers), retries: 0 }
    mock.expect :rewrite_object, rewrite_response,
      [bucket_name, file_name, bucket_name, file_name, nil], **rewrite_object_args(options: options)

    file.service.mocked_service = mock

    updated = file.rotate encryption_key: source_encryption_key, new_encryption_key: encryption_key
    _(updated.name).must_equal file.name

    mock.verify
  end

  it "can rotate its customer-supplied encryption keys with user_project set to true" do
    mock = Minitest::Mock.new
    options = { header: source_key_headers.merge(key_headers), retries: 0 }
    mock.expect :rewrite_object, rewrite_response, [bucket.name, file_user_project.name, bucket.name, file_user_project.name, nil], **rewrite_object_args(user_project: "test", options: options)

    file_user_project.service.mocked_service = mock

    updated = file_user_project.rotate encryption_key: source_encryption_key, new_encryption_key: encryption_key
    _(updated.name).must_equal file_user_project.name
    _(updated.user_project).must_equal true

    mock.verify
  end

  it "can rotate to a customer-supplied encryption key if previously unencrypted with customer key" do
    mock = Minitest::Mock.new
    options = { header: key_headers, retries: 0 }
    mock.expect :rewrite_object, rewrite_response, [bucket_name, file_name, bucket_name, file_name, nil], **rewrite_object_args(options: options)

    file.service.mocked_service = mock

    updated = file.rotate new_encryption_key: encryption_key
    _(updated.name).must_equal file.name

    mock.verify
  end

  it "can rotate from a customer-supplied encryption key to default service encryption" do
    mock = Minitest::Mock.new
    options = { header: source_key_headers, retries: 0 }
    mock.expect :rewrite_object, rewrite_response, [bucket_name, file_name, bucket_name, file_name, nil], **rewrite_object_args(options: options)

    file.service.mocked_service = mock

    updated = file.rotate encryption_key: source_encryption_key
    _(updated.name).must_equal file.name

    mock.verify
  end

  it "can rotate its customer-supplied encryption keys with multiple requests for large objects" do
    mock = Minitest::Mock.new
    options = { header: source_key_headers.merge(key_headers), retries: 0 }
    mock.expect :rewrite_object, undone_rewrite("notyetcomplete"), [bucket_name, file_name, bucket_name, file_name, nil], **rewrite_object_args(options: options)
    mock.expect :rewrite_object, rewrite_response, [bucket_name, file_name, bucket_name, file_name, nil], **rewrite_object_args(rewrite_token: "notyetcomplete", options: options)

    file.service.mocked_service = mock

    # mock out sleep to make the test run faster
    def file.sleep *args
    end

    updated = file.rotate encryption_key: source_encryption_key, new_encryption_key: encryption_key
    _(updated.name).must_equal file.name

    mock.verify
  end

  it "can rotate its customer-supplied encryption keys with multiple requests for large objects with user_project set to true" do
    mock = Minitest::Mock.new
    options = { header: source_key_headers.merge(key_headers), retries: 0 }
    mock.expect :rewrite_object, undone_rewrite("notyetcomplete"), [bucket.name, file_user_project.name, bucket.name, file_user_project.name, nil], **rewrite_object_args(user_project: "test", options: options)
    mock.expect :rewrite_object, rewrite_response, [bucket.name, file_user_project.name, bucket.name, file_user_project.name, nil], **rewrite_object_args(rewrite_token: "notyetcomplete", user_project: "test", options: options)

    file_user_project.service.mocked_service = mock

    # mock out sleep to make the test run faster
    def file_user_project.sleep *args
    end

    updated = file_user_project.rotate encryption_key: source_encryption_key, new_encryption_key: encryption_key
    _(updated.name).must_equal file_user_project.name
    _(updated.user_project).must_equal true

    mock.verify
  end

  it "can reload itself" do
    file_name = "file.ext"

    mock = Minitest::Mock.new
    mock.expect :get_object, Google::Apis::StorageV1::Object.from_json(random_file_hash(bucket_name, file_name, 1234567891).to_json),
      [bucket.name, file_name], **get_object_args
    mock.expect :get_object, Google::Apis::StorageV1::Object.from_json(random_file_hash(bucket_name, file_name, 1234567892).to_json),
      [bucket.name, file_name], **get_object_args

    bucket.service.mocked_service = mock
    file.service.mocked_service = mock

    file = bucket.file file_name
    _(file.generation).must_equal 1234567891
    file.reload!
    _(file.generation).must_equal 1234567892

    mock.verify
  end

  it "can reload itself with user_project set to true" do
    file_name = "file.ext"

    mock = Minitest::Mock.new
    mock.expect :get_object, Google::Apis::StorageV1::Object.from_json(random_file_hash(bucket_user_project.name, file_name, 1234567891).to_json),
      [bucket_name, file_name], **get_object_args(user_project: "test")
    mock.expect :get_object, Google::Apis::StorageV1::Object.from_json(random_file_hash(bucket_user_project.name, file_name, 1234567892).to_json),
      [bucket_name, file_name], **get_object_args(user_project: "test")

    bucket_user_project.service.mocked_service = mock
    file.service.mocked_service = mock

    file = bucket_user_project.file file_name
    _(file.generation).must_equal 1234567891
    file.reload!
    _(file.generation).must_equal 1234567892

    mock.verify
  end

  describe "public_url with custom endpoint and detached instances" do
    let(:custom_universe_domain) { "mydomain1.com" }

    def build_file service
      Google::Cloud::Storage::File.new_lazy bucket_name, file_name, service
    end

    it "uses custom universe_domain and supports protocol override" do
      service = Google::Cloud::Storage::Service.new project, credentials, universe_domain: custom_universe_domain
      custom_file = build_file service

      _(custom_file.public_url).must_equal "https://storage.#{custom_universe_domain}/#{custom_file.bucket}/#{custom_file.name}"
      _(custom_file.url).must_equal custom_file.public_url
      _(custom_file.public_url(protocol: :http)).must_equal "http://storage.#{custom_universe_domain}/#{custom_file.bucket}/#{custom_file.name}"
      _(custom_file.public_url(protocol: "HTTP")).must_equal "http://storage.#{custom_universe_domain}/#{custom_file.bucket}/#{custom_file.name}"
    end

    it "uses custom HTTPS endpoint with or without trailing slash" do
      ["https://storage.example.com/", "https://storage.example.com"].each do |endpoint|
        service = Google::Cloud::Storage::Service.new project, credentials, host: endpoint
        custom_file = build_file service

        _(custom_file.public_url).must_equal "https://storage.example.com/#{custom_file.bucket}/#{custom_file.name}"
        _(custom_file.url).must_equal custom_file.public_url
      end
    end

    it "preserves HTTP scheme and non-default port by default and allows protocol override" do
      service = Google::Cloud::Storage::Service.new project, credentials, host: "http://localhost:9000/"
      custom_file = build_file service

      _(custom_file.public_url).must_equal "http://localhost:9000/#{custom_file.bucket}/#{custom_file.name}"
      _(custom_file.public_url(protocol: :https)).must_equal "https://localhost:9000/#{custom_file.bucket}/#{custom_file.name}"
    end

    it "preserves port and base path prefix on custom endpoint" do
      service = Google::Cloud::Storage::Service.new project, credentials, host: "https://proxy.example.com:8443/prefix/"
      custom_file = build_file service

      _(custom_file.public_url).must_equal "https://proxy.example.com:8443/prefix/#{custom_file.bucket}/#{custom_file.name}"
      _(custom_file.public_url(protocol: :http)).must_equal "http://proxy.example.com:8443/prefix/#{custom_file.bucket}/#{custom_file.name}"
    end

    it "ignores mocked_service without :root_url expectation" do
      service = Google::Cloud::Storage::Service.new project, credentials, universe_domain: custom_universe_domain
      service.mocked_service = Minitest::Mock.new
      custom_file = build_file service

      _(custom_file.public_url).must_equal "https://storage.#{custom_universe_domain}/#{custom_file.bucket}/#{custom_file.name}"
    end

    it "falls back to GOOGLEAPIS_URL when service is nil" do
      detached = build_file nil
      _(detached.public_url).must_equal "https://storage.googleapis.com/#{detached.bucket}/#{detached.name}"
      _(detached.public_url(protocol: :http)).must_equal "http://storage.googleapis.com/#{detached.bucket}/#{detached.name}"
    end
  end
end
