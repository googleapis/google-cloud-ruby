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
require "tmpdir"

describe Google::Cloud::Storage::File, :mock_storage do
  let(:bucket_gapi) { Google::Apis::StorageV1::Bucket.from_json random_bucket_hash(name: "bucket").to_json }
  let(:bucket) { Google::Cloud::Storage::Bucket.from_gapi bucket_gapi, storage.service }
  let(:bucket_user_project) { Google::Cloud::Storage::Bucket.from_gapi bucket_gapi, storage.service, user_project: true }

  let(:custom_time) { DateTime.new 2020, 2, 3, 4, 5, 6 }
  let(:file_hash) { random_file_hash bucket.name, "file.ext", custom_time: custom_time }
  let(:file_gapi) { Google::Apis::StorageV1::Object.from_json file_hash.to_json }
  let(:file) { Google::Cloud::Storage::File.from_gapi file_gapi, storage.service }
  let(:file_user_project) { Google::Cloud::Storage::File.from_gapi file_gapi, storage.service, user_project: true }
  let(:generation) { 1234567890 }
  let(:generations) { [1234567894, 1234567893, 1234567892, 1234567891] }
  let(:file_gapis) do
    generations.map { |g| Google::Apis::StorageV1::Object.from_json(random_file_hash(bucket.name, file.name, g).to_json) }
  end
  let(:metageneration) { 6 }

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
  let(:kms_key) { "path/to/encryption_key_name" }

  it "knows its attributes" do
    _(file.id).must_equal file_hash["id"]
    _(file.name).must_equal file_hash["name"]
    _(file.created_at).must_be_within_delta file_hash["timeCreated"].to_datetime
    _(file.api_url).must_equal file_hash["selfLink"]
    _(file.media_url).must_equal file_hash["mediaLink"]
    _(file.public_url).must_equal "https://storage.googleapis.com/#{file.bucket}/#{file.name}"
    _(file.public_url(protocol: :http)).must_equal "http://storage.googleapis.com/#{file.bucket}/#{file.name}"
    _(file.url).must_equal file.public_url

    _(file.md5).must_equal file_hash["md5Hash"]
    _(file.crc32c).must_equal file_hash["crc32c"]
    _(file.etag).must_equal file_hash["etag"]

    _(file.cache_control).must_equal "public, max-age=3600"
    _(file.content_disposition).must_equal "attachment; filename=filename.ext"
    _(file.content_encoding).must_equal "gzip"
    _(file.content_language).must_equal "en"
    _(file.content_type).must_equal "text/plain"
    _(file.custom_time).must_equal custom_time

    _(file.metadata).must_be_kind_of Hash
    _(file.metadata.size).must_equal 2
    _(file.metadata.frozen?).must_equal true
    _(file.metadata["player"]).must_equal "Alice"
    _(file.metadata["score"]).must_equal "101"

    _(file.temporary_hold?).must_equal true
    _(file.event_based_hold?).must_equal true
    _(file.retention_expires_at).must_be_within_delta Time.now.to_datetime

    _(file.soft_delete_time).must_be_nil
    _(file.hard_delete_time).must_be_nil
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
    mock.expect :delete_object, nil, [bucket.name, file.name], **delete_object_args(generation: generation)

    file.service.mocked_service = mock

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

  it "can delete itself with if_generation_match set to a generation" do
    mock = Minitest::Mock.new
    mock.expect :delete_object, nil, [bucket.name, file.name], **delete_object_args(if_generation_match: generation)

    file.service.mocked_service = mock

    file.delete if_generation_match: generation

    mock.verify
  end

  it "can delete itself with if_generation_not_match set to a generation" do
    mock = Minitest::Mock.new
    mock.expect :delete_object, nil, [bucket.name, file.name], **delete_object_args(if_generation_not_match: generation, options: {retries: 0})

    file.service.mocked_service = mock

    file.delete if_generation_not_match: generation

    mock.verify
  end

  it "can delete itself with if_metageneration_match set to a metageneration" do
    mock = Minitest::Mock.new
    mock.expect :delete_object, nil, [bucket.name, file.name], **delete_object_args(if_metageneration_match: metageneration, options: {retries: 0})

    file.service.mocked_service = mock

    file.delete if_metageneration_match: metageneration

    mock.verify
  end

  it "can delete itself with if_metageneration_not_match set to a metageneration" do
    mock = Minitest::Mock.new
    mock.expect :delete_object, nil, [bucket.name, file.name], **delete_object_args(if_metageneration_not_match: metageneration, options: {retries: 0})

    file.service.mocked_service = mock

    file.delete if_metageneration_not_match: metageneration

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
    mock.expect :delete_object, nil, [bucket.name, file_user_project.name], **delete_object_args(generation: generation, user_project: "test")

    file_user_project.service.mocked_service = mock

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
    # Stub the crc32c to match.
    def file.crc32c
      Digest::CRC32c.base64digest "yay!"
    end

    Tempfile.open "google-cloud" do |tmpfile|
      # write to the file since the mocked call won't
      data = "yay!"
      tmpfile.write data
      tmpfile.rewind

      mock = Minitest::Mock.new
      mock.expect :get_object, [tmpfile, download_http_resp],
        [bucket.name, file.name], download_dest: tmpfile, generation: generation, user_project: nil, options: {}

      bucket.service.mocked_service = mock

      downloaded = file.download tmpfile
      _(downloaded).must_be_kind_of Tempfile
      _(tmpfile.read).must_equal data

      mock.verify
    end
  end

  it "can download and decompress itself to a file when Content-Encoding gzip response header" do
    data = "example-line-data\n" * 4096
    gzipped_data = gzip_data data

    # Stub the crc32c to match.
    file.gapi.crc32c = Digest::CRC32c.base64digest gzipped_data

    Tempfile.open "google-cloud" do |tmpfile|
      tmpfile.binmode
      # write to the file since the mocked call won't
      tmpfile.write gzipped_data
      tmpfile.rewind

      mock = Minitest::Mock.new
      mock.expect :get_object, [tmpfile, download_http_resp(gzip: true)],
        [bucket.name, file.name], download_dest: tmpfile, generation: generation, user_project: nil, options: {}

      bucket.service.mocked_service = mock

      with_chunked_gzip_reader_guard do
        downloaded = file.download tmpfile
        _(downloaded).must_be_kind_of File
        _(tmpfile.read).must_equal data
      end

      mock.verify
    end
  end

  it "streams gzip decompression when downloading to a file path" do
    data = "example-line-data\n" * 4096
    gzipped_data = gzip_data data

    file.gapi.crc32c = Digest::CRC32c.base64digest gzipped_data

    Tempfile.open "google-cloud" do |tmpfile|
      tmpfile.binmode
      tmpfile.write gzipped_data
      tmpfile.flush

      mock = Minitest::Mock.new
      mock.expect :get_object, [nil, download_http_resp(gzip: true)],
        [bucket.name, file.name], download_dest: tmpfile.path, generation: generation, user_project: nil, options: {}

      bucket.service.mocked_service = mock

      with_chunked_gzip_reader_guard do
        downloaded = file.download tmpfile.path
        _(downloaded).must_be_kind_of File
        _(::File.binread(tmpfile.path)).must_equal data
      end

      mock.verify
    end
  end

  it "writes only the decompressed data when it is smaller than the gzipped data" do
    data = "hello world"
    gzipped_data = gzip_data data
    file.gapi.crc32c = Digest::CRC32c.base64digest gzipped_data

    Tempfile.open "google-cloud" do |tmpfile|
      tmpfile.binmode
      tmpfile.write gzipped_data
      tmpfile.flush

      mock = Minitest::Mock.new
      mock.expect :get_object, [nil, download_http_resp(gzip: true)],
        [bucket.name, file.name], download_dest: tmpfile.path, generation: generation, user_project: nil, options: {}
      bucket.service.mocked_service = mock

      file.download tmpfile.path
      _(::File.binread(tmpfile.path)).must_equal data

      mock.verify
    end
  end

  [Errno::EACCES, Errno::EROFS].each do |error_class|
    it "falls back to system tmpdir when destination directory raises #{error_class} during gzip download" do
      data = "example-line-data\n" * 4096
      gzipped_data = gzip_data data

      file.gapi.crc32c = Digest::CRC32c.base64digest gzipped_data

      Dir.mktmpdir "google-cloud-gzip" do |dir|
        dest_path = ::File.join dir, "downloaded.txt"
        ::File.binwrite dest_path, gzipped_data

        created, failed_dirs = ::File.open dest_path, "rb" do |dest_file|
          mock = Minitest::Mock.new
          mock.expect :get_object, [dest_file, download_http_resp(gzip: true)],
            [bucket.name, file.name], download_dest: dest_path, generation: generation, user_project: nil, options: {}

          bucket.service.mocked_service = mock

          result = capture_gzip_temp_files fail_in_dir: dir, error_class: error_class do
            downloaded = file.download dest_path
            _(downloaded).must_be_kind_of File
            _(::File.binread(dest_path)).must_equal data
          end

          mock.verify
          result
        end

        _(failed_dirs).must_equal [dir]
        _(created.size).must_equal 1
        fallback_temp_file, fallback_temp_path, fallback_dir_arg = created.first
        _(fallback_dir_arg).must_be_nil
        _(fallback_temp_file).must_be :closed?
        _(::File.exist?(fallback_temp_path)).must_equal false
      end
    end
  end

  it "raises when the destination path is a symlink at gzip decompression write time" do
    skip "File::NOFOLLOW is not supported on this platform" unless defined? ::File::NOFOLLOW
    gzipped_data = gzip_data "decompressed-data"
    file.gapi.crc32c = Digest::CRC32c.base64digest gzipped_data

    Dir.mktmpdir "google-cloud-gzip" do |dir|
      dest_path = ::File.join dir, "downloaded.txt"
      target_path = ::File.join dir, "target.txt"
      ::File.binwrite dest_path, gzipped_data
      ::File.binwrite target_path, "target-data"

      mock = Minitest::Mock.new
      mock.expect :get_object, [nil, download_http_resp(gzip: true)],
        [bucket.name, file.name], download_dest: dest_path, generation: generation, user_project: nil, options: {}
      bucket.service.mocked_service = mock

      # Replace the destination with a symlink after the compressed file is opened.
      orig_new = Zlib::GzipReader.method :new
      swap_after_open = lambda do |*args, **kwargs|
        ::File.delete dest_path
        ::File.symlink target_path, dest_path
        orig_new.call(*args, **kwargs)
      end

      Zlib::GzipReader.stub :new, swap_after_open do
        assert_raises(Errno::ELOOP, Errno::EMLINK) { file.download dest_path }
      end

      _(::File.symlink?(dest_path)).must_equal true
      _(::File.binread(target_path)).must_equal "target-data"
      mock.verify
    end
  end

  it "raises when the destination path is a symlink at gzip decompression read time" do
    skip "File::NOFOLLOW is not supported on this platform" unless defined? ::File::NOFOLLOW
    Dir.mktmpdir "google-cloud-gzip" do |dir|
      dest_path = ::File.join dir, "downloaded.txt"
      target_path = ::File.join dir, "target.txt"
      ::File.binwrite target_path, "target-data"
      ::File.symlink target_path, dest_path

      mock = Minitest::Mock.new
      mock.expect :get_object, [nil, download_http_resp(gzip: true)],
        [bucket.name, file.name], download_dest: dest_path, generation: generation, user_project: nil, options: {}
      bucket.service.mocked_service = mock

      assert_raises(Errno::ELOOP, Errno::EMLINK) { file.download dest_path, verify: :none }

      _(::File.symlink?(dest_path)).must_equal true
      _(::File.binread(target_path)).must_equal "target-data"
      mock.verify
    end
  end

  gzip_failure_payloads = {
    "truncated" => ->(gzipped) { gzipped[0, gzipped.bytesize / 2] },
    "corrupt" => ->(_gzipped) { "invalid-gzip-data" },
    "checksum footer" => ->(gzipped) { gzipped.dup.tap { |bytes| bytes.setbyte(-8, bytes.getbyte(-8) ^ 0xFF) } }
  }

  gzip_failure_payloads.each do |label, build_payload|
    it "cleans up temporary file when downloading #{label} gzip content to a file" do
      gzipped_data = gzip_data("example-line-data\n" * 4096)
      payload = build_payload.call gzipped_data

      file.gapi.crc32c = Digest::CRC32c.base64digest payload

      Dir.mktmpdir "google-cloud-gzip" do |dir|
        dest_path = ::File.join dir, "downloaded.txt"
        ::File.binwrite dest_path, payload

        created, = ::File.open dest_path, "rb" do |dest_file|
          mock = Minitest::Mock.new
          mock.expect :get_object, [dest_file, download_http_resp(gzip: true)],
            [bucket.name, file.name], download_dest: dest_path, generation: generation, user_project: nil, options: {}

          bucket.service.mocked_service = mock

          result = capture_gzip_temp_files do
            assert_raises Zlib::Error do
              file.download dest_path
            end
          end

          mock.verify
          result
        end

        _(created.size).must_equal 1
        created_temp_file, created_temp_path, = created.first
        _(created_temp_file).must_be :closed?
        _(::File.exist?(created_temp_path)).must_equal false
        _(Dir.children(dir)).must_equal ["downloaded.txt"]
        _(::File.binread(dest_path)).must_equal payload
      end
    end
  end

  it "can download itself to a file when Content-Encoding gzip response header with skip_decompress" do
    data = "Hello world!"
    gzipped_data = gzip_data data

    # Stub the crc32c to match.
    file.gapi.crc32c = Digest::CRC32c.base64digest gzipped_data

    Tempfile.open "google-cloud" do |tmpfile|
      tmpfile.binmode
      # write to the file since the mocked call won't
      tmpfile.write gzipped_data
      tmpfile.rewind

      mock = Minitest::Mock.new
      mock.expect :get_object, [tmpfile, download_http_resp(gzip: true)],
        [bucket.name, file.name], download_dest: tmpfile, generation: generation, user_project: nil, options: {}

      bucket.service.mocked_service = mock

      downloaded = file.download tmpfile, skip_decompress: true
      _(downloaded).must_be_kind_of Tempfile
      _(tmpfile.read).must_equal gzipped_data

      mock.verify
    end
  end

  it "can download itself to a file by path" do
    # Stub the crc32c to match.
    def file.crc32c
      Digest::CRC32c.base64digest "yay!"
    end

    Tempfile.open "google-cloud" do |tmpfile|
      # write to the file since the mocked call won't
      tmpfile.write "yay!"
      tmpfile.rewind

      mock = Minitest::Mock.new
      mock.expect :get_object, [tmpfile, download_http_resp],
        [bucket.name, file.name], download_dest: tmpfile.path, generation: generation, user_project: nil, options: {}

      bucket.service.mocked_service = mock

      downloaded = file.download tmpfile.path
      _(downloaded).must_be_kind_of Tempfile

      mock.verify
    end
  end

  it "can download itself to a file with user_project set to true" do
    # Stub the crc32c to match.
    def file_user_project.crc32c
      Digest::CRC32c.base64digest "yay!"
    end

    Tempfile.open "google-cloud" do |tmpfile|
      # write to the file since the mocked call won't
      tmpfile.write "yay!"
      tmpfile.rewind

      mock = Minitest::Mock.new
      mock.expect :get_object, [tmpfile, download_http_resp],
        [bucket.name, file_user_project.name], download_dest: tmpfile, generation: generation, user_project: "test", options: {}

      bucket.service.mocked_service = mock

      downloaded = file_user_project.download tmpfile
      _(downloaded).must_be_kind_of Tempfile

      mock.verify
    end
  end

  it "can download itself to an IO" do
    # Stub the crc32c to match.
    def file.crc32c
      Digest::CRC32c.base64digest "yay!"
    end

    data = "yay!"
    downloadio = StringIO.new
    mock = Minitest::Mock.new
    mock.expect :get_object, [StringIO.new(data), download_http_resp],
      [bucket.name, file.name], download_dest: downloadio, generation: generation, user_project: nil, options: {}

    bucket.service.mocked_service = mock

    downloaded = file.download downloadio
    _(downloaded).must_be_kind_of StringIO
    _(downloaded.read).must_equal data

    mock.verify
  end

  it "can download and decompress itself to an IO when Content-Encoding gzip response header" do
    data = "example-line-data\n" * 4096
    gzipped_data = gzip_data data
    downloadio = StringIO.new
    source_io = StringIO.new gzipped_data
    source_io.singleton_class.prepend(Module.new do
      define_method :read do |*args|
        raise "IO#read called without a length limit" if args.empty? || args.first.nil?
        super(*args)
      end
    end)

    # Stub the crc32c to match.
    file.gapi.crc32c = Digest::CRC32c.base64digest gzipped_data

    mock = Minitest::Mock.new
    mock.expect :get_object, [source_io, download_http_resp(gzip: true)],
      [bucket.name, file.name], download_dest: downloadio, generation: generation, user_project: nil, options: {}

    bucket.service.mocked_service = mock

    with_chunked_gzip_reader_guard do
      downloaded = file.download downloadio
      _(downloaded).must_be_kind_of StringIO
      result = downloaded.read
      _(result).must_equal data
      _(result.encoding).must_equal data.encoding
      _(source_io).wont_be :closed?
    end

    mock.verify
  end

  gzip_failure_payloads.each do |label, build_payload|
    it "keeps source IO open when downloading #{label} gzip content to an IO" do
      gzipped_data = gzip_data("example-line-data\n" * 4096)
      payload = build_payload.call gzipped_data
      downloadio = StringIO.new
      source_io = StringIO.new payload

      file.gapi.crc32c = Digest::CRC32c.base64digest payload

      mock = Minitest::Mock.new
      mock.expect :get_object, [source_io, download_http_resp(gzip: true)],
        [bucket.name, file.name], download_dest: downloadio, generation: generation, user_project: nil, options: {}

      bucket.service.mocked_service = mock

      assert_raises Zlib::Error do
        file.download downloadio
      end

      _(source_io).wont_be :closed?
      mock.verify
    end
  end

  it "can download itself to an IO when Content-Encoding gzip response header with skip_decompress" do
    data = "Hello world!"
    gzipped_data = gzip_data data
    downloadio = StringIO.new

    # Stub the crc32c to match.
    file.gapi.crc32c = Digest::CRC32c.base64digest gzipped_data

    mock = Minitest::Mock.new
    mock.expect :get_object, [StringIO.new(gzipped_data), download_http_resp(gzip: true)],
      [bucket.name, file.name], download_dest: downloadio, generation: generation, user_project: nil, options: {}

    bucket.service.mocked_service = mock

    downloaded = file.download downloadio, skip_decompress: true
    _(downloaded).must_be_kind_of StringIO
    _(downloaded.read).must_equal gzipped_data

    mock.verify
  end

  it "can download itself by specifying an IO" do
    # Stub the crc32c to match.
    def file.crc32c
      Digest::CRC32c.base64digest "yay!"
    end

    downloadio = StringIO.new

    mock = Minitest::Mock.new
    mock.expect :get_object, [StringIO.new("yay!"), download_http_resp],
      [bucket.name, file.name], download_dest: downloadio, generation: generation, user_project: nil, options: {}

    bucket.service.mocked_service = mock

    downloaded = file.download downloadio
    _(downloaded).must_be_kind_of StringIO
    _(downloadio).must_equal downloadio # should be the same object

    mock.verify
  end

  it "can download itself with customer-supplied encryption key" do
    # Stub the crc32c to match the content "yay!".
    def file.crc32c
      Digest::CRC32c.base64digest "yay!"
    end

    Tempfile.open "google-cloud" do |tmpfile|
      # write to the file since the mocked call won't
      tmpfile.write "yay!"
      tmpfile.rewind

      mock = Minitest::Mock.new
      mock.expect :get_object, [nil, download_http_resp], # using encryption keys seems to return nil
        [bucket.name, file.name], download_dest: tmpfile, generation: generation, user_project: nil, options: key_options

      bucket.service.mocked_service = mock

      downloaded = file.download tmpfile, encryption_key: encryption_key
      _(downloaded.path).must_equal tmpfile.path

      mock.verify
    end
  end

  it "can partially download itself with a range" do
    Tempfile.open "google-cloud" do |tmpfile|
      mock = Minitest::Mock.new
      mock.expect :get_object, [tmpfile, download_http_resp],
        [bucket.name, file.name], download_dest: tmpfile, generation: generation, user_project: nil, options: { header: { 'Range' => 'bytes=3-6' }}

      bucket.service.mocked_service = mock

      downloaded = file.download tmpfile, range: 3..6
      _(downloaded.path).must_equal tmpfile.path

      mock.verify
    end
  end

  it "can partially download itself with a string" do
    Tempfile.open "google-cloud" do |tmpfile|
      mock = Minitest::Mock.new
      mock.expect :get_object, [tmpfile, download_http_resp],
        [bucket.name, file.name], download_dest: tmpfile, generation: generation, user_project: nil, options: { header: { 'Range' => 'bytes=-6' }}

      bucket.service.mocked_service = mock

      downloaded = file.download tmpfile, range: 'bytes=-6'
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
          [bucket.name, file.name], download_dest: tmpfile, generation: generation, user_project: nil, options: {}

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
          [bucket.name, file.name], download_dest: tmpfile, generation: generation, user_project: nil, options: {}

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
          [bucket.name, file.name], download_dest: tmpfile, generation: generation, user_project: nil, options: {}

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

    it "verifies crc32c downloading to an IO when specified" do
      data = "yay!"
      path = StringIO.new

      file.gapi.crc32c = Digest::CRC32c.base64digest data

      mock = Minitest::Mock.new
      mock.expect :get_object, [StringIO.new(data), download_http_resp],
        [bucket.name, file.name], download_dest: path, generation: 1234567890, user_project: nil, options: {}

      bucket.service.mocked_service = mock

      downloaded = file.download path, verify: :crc32c
      _(downloaded).must_be_kind_of StringIO
      _(downloaded.read).must_equal data

      mock.verify
    end

    it "verifies m5d and crc32c when specified" do
      # Stub these values
      def file.md5; "md5="; end
      def file.crc32c; "crc32c="; end

      Tempfile.open "google-cloud" do |tmpfile|
        mock = Minitest::Mock.new
        mock.expect :get_object, [tmpfile, download_http_resp],
          [bucket.name, file.name], download_dest: tmpfile, generation: generation, user_project: nil, options: {}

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
          [bucket.name, file.name], download_dest: tmpfile, generation: generation, user_project: nil, options: {}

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
          [bucket.name, file.name], download_dest: tmpfile.path, generation: generation, user_project: nil, options: {}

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

  describe "File#copy" do
    it "can copy itself in the same bucket" do
      mock = Minitest::Mock.new
      mock.expect :rewrite_object, done_rewrite(file_gapi),
        [bucket.name, file.name, bucket.name, "new-file.ext", nil], **rewrite_object_args(options: {retries: 0})

      file.service.mocked_service = mock

      file.copy "new-file.ext"

      mock.verify
    end

    it "can copy itself in the same bucket with generation" do
      mock = Minitest::Mock.new
      mock.expect :rewrite_object, done_rewrite(file_gapi),
        [bucket.name, file.name, bucket.name, "new-file.ext", nil], **rewrite_object_args(source_generation: generation, options: {retries: 0})

      file.service.mocked_service = mock

      file.copy "new-file.ext", generation: generation

      mock.verify
    end

    it "can copy itself in the same bucket with predefined ACL" do
      mock = Minitest::Mock.new
      mock.expect :rewrite_object, done_rewrite(file_gapi),
        [bucket.name, file.name, bucket.name, "new-file.ext", nil], **rewrite_object_args(destination_predefined_acl: "private", options: {retries: 0})

      file.service.mocked_service = mock

      file.copy "new-file.ext", acl: "private"

      mock.verify
    end

    it "can copy itself in the same bucket with ACL alias" do
      mock = Minitest::Mock.new
      mock.expect :rewrite_object, done_rewrite(file_gapi),
        [bucket.name, file.name, bucket.name, "new-file.ext", nil], **rewrite_object_args(destination_predefined_acl: "publicRead", options: {retries: 0})

      file.service.mocked_service = mock

      file.copy "new-file.ext", acl: :public

      mock.verify
    end

    it "can copy itself with customer-supplied encryption key" do
      mock = Minitest::Mock.new
      mock.expect :rewrite_object, done_rewrite(file_gapi),
        [bucket.name, file.name, bucket.name, "new-file.ext", nil], **rewrite_object_args(rewrite_token: nil, user_project: nil, options: copy_key_options.merge(retries: 0))

      file.service.mocked_service = mock

      file.copy "new-file.ext", encryption_key: encryption_key

      mock.verify
    end

    it "can copy itself with user_project set to true" do
      mock = Minitest::Mock.new
      mock.expect :rewrite_object, done_rewrite(file_gapi),
        [bucket.name, file_user_project.name, bucket.name, "new-file.ext", nil], **rewrite_object_args(rewrite_token: nil, user_project: "test", options: {retries: 0})

      file_user_project.service.mocked_service = mock

      copied = file_user_project.copy "new-file.ext"
      _(copied.user_project).must_equal true

      mock.verify
    end

    it "can copy itself to a different bucket" do
      mock = Minitest::Mock.new
      mock.expect :rewrite_object, done_rewrite(file_gapi),
        [bucket.name, file.name, "new-bucket", "new-file.ext", nil], **rewrite_object_args(options: {retries: 0})

      file.service.mocked_service = mock

      file.copy "new-bucket", "new-file.ext"

      mock.verify
    end

    it "can copy itself to a different bucket with generation" do
      mock = Minitest::Mock.new
      mock.expect :rewrite_object, done_rewrite(file_gapi),
        [bucket.name, file.name, "new-bucket", "new-file.ext", nil], **rewrite_object_args(source_generation: generation, options: {retries: 0})

      file.service.mocked_service = mock

      file.copy "new-bucket", "new-file.ext", generation: generation

      mock.verify
    end

    it "can copy itself to a different bucket with predefined ACL" do
      mock = Minitest::Mock.new
      mock.expect :rewrite_object, done_rewrite(file_gapi),
        [bucket.name, file.name, "new-bucket", "new-file.ext", nil], **rewrite_object_args(destination_predefined_acl: "private", options: {retries: 0})

      file.service.mocked_service = mock

      file.copy "new-bucket", "new-file.ext", acl: "private"

      mock.verify
    end

    it "can copy itself to a different bucket with ACL alias" do
      mock = Minitest::Mock.new
      mock.expect :rewrite_object, done_rewrite(file_gapi),
        [bucket.name, file.name, "new-bucket", "new-file.ext", nil], **rewrite_object_args(destination_predefined_acl: "publicRead", options: {retries: 0})

      file.service.mocked_service = mock

      file.copy "new-bucket", "new-file.ext", acl: :public

      mock.verify
    end

    it "can copy itself to a different bucket with customer-supplied encryption key" do
      mock = Minitest::Mock.new
      mock.expect :rewrite_object, done_rewrite(file_gapi),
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
      mock.expect :rewrite_object, done_rewrite(file_gapi),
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
      mock.expect :rewrite_object, done_rewrite(file_gapi),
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

      mock.expect :rewrite_object, done_rewrite(file_gapi),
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

      mock.expect :rewrite_object, done_rewrite(file_gapi),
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

      mock.expect :rewrite_object, done_rewrite(file_gapi),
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
  end

  describe "File#rewrite" do
    it "can rewrite itself in the same bucket" do
      mock = Minitest::Mock.new
      mock.expect :rewrite_object, done_rewrite(file_gapi),
        [bucket.name, file.name, bucket.name, "new-file.ext", nil], **rewrite_object_args(options: {retries: 0})

      file.service.mocked_service = mock

      file.rewrite "new-file.ext"

      mock.verify
    end

    it "can rewrite itself in the same bucket with generation" do
      mock = Minitest::Mock.new
      mock.expect :rewrite_object, done_rewrite(file_gapi),
        [bucket.name, file.name, bucket.name, "new-file.ext", nil], **rewrite_object_args(source_generation: generation, options: {retries: 0})

      file.service.mocked_service = mock

      file.rewrite "new-file.ext", generation: generation

      mock.verify
    end

    it "can rewrite itself with if_generation_match" do
      mock = Minitest::Mock.new
      mock.expect :rewrite_object, done_rewrite(file_gapi),
        [bucket.name, file.name, bucket.name, "new-file.ext", nil], **rewrite_object_args(if_generation_match: generation)

      file.service.mocked_service = mock

      file.rewrite "new-file.ext", if_generation_match: generation

      mock.verify
    end

    it "can rewrite itself with if_generation_not_match" do
      mock = Minitest::Mock.new
      mock.expect :rewrite_object, done_rewrite(file_gapi),
        [bucket.name, file.name, bucket.name, "new-file.ext", nil], **rewrite_object_args(if_generation_not_match: generation, options: {retries: 0})

      file.service.mocked_service = mock

      file.rewrite "new-file.ext", if_generation_not_match: generation

      mock.verify
    end

    it "can rewrite itself with if_metageneration_match" do
      mock = Minitest::Mock.new
      mock.expect :rewrite_object, done_rewrite(file_gapi),
        [bucket.name, file.name, bucket.name, "new-file.ext", nil], **rewrite_object_args(if_metageneration_match: metageneration, options: {retries: 0})

      file.service.mocked_service = mock

      file.rewrite "new-file.ext", if_metageneration_match: metageneration

      mock.verify
    end

    it "can rewrite itself with if_metageneration_not_match" do
      mock = Minitest::Mock.new
      mock.expect :rewrite_object, done_rewrite(file_gapi),
        [bucket.name, file.name, bucket.name, "new-file.ext", nil], **rewrite_object_args(if_metageneration_not_match: metageneration, options: {retries: 0})

      file.service.mocked_service = mock

      file.rewrite "new-file.ext", if_metageneration_not_match: metageneration

      mock.verify
    end

    it "can rewrite itself with if_source_generation_match" do
      mock = Minitest::Mock.new
      mock.expect :rewrite_object, done_rewrite(file_gapi),
        [bucket.name, file.name, bucket.name, "new-file.ext", nil], **rewrite_object_args(if_source_generation_match: generation, options: {retries: 0})

      file.service.mocked_service = mock

      file.rewrite "new-file.ext", if_source_generation_match: generation

      mock.verify
    end

    it "can rewrite itself with if_source_generation_not_match" do
      mock = Minitest::Mock.new
      mock.expect :rewrite_object, done_rewrite(file_gapi),
        [bucket.name, file.name, bucket.name, "new-file.ext", nil], **rewrite_object_args(if_source_generation_not_match: generation, options: {retries: 0})

      file.service.mocked_service = mock

      file.rewrite "new-file.ext", if_source_generation_not_match: generation

      mock.verify
    end

    it "can rewrite itself with if_source_metageneration_match" do
      mock = Minitest::Mock.new
      mock.expect :rewrite_object, done_rewrite(file_gapi),
        [bucket.name, file.name, bucket.name, "new-file.ext", nil], **rewrite_object_args(if_source_metageneration_match: metageneration, options: {retries: 0})

      file.service.mocked_service = mock

      file.rewrite "new-file.ext", if_source_metageneration_match: metageneration

      mock.verify
    end

    it "can rewrite itself with if_source_metageneration_not_match" do
      mock = Minitest::Mock.new
      mock.expect :rewrite_object, done_rewrite(file_gapi),
        [bucket.name, file.name, bucket.name, "new-file.ext", nil], **rewrite_object_args(if_source_metageneration_not_match: metageneration, options: {retries: 0})

      file.service.mocked_service = mock

      file.rewrite "new-file.ext", if_source_metageneration_not_match: metageneration

      mock.verify
    end

    it "can rewrite itself in the same bucket with predefined ACL" do
      mock = Minitest::Mock.new
      mock.expect :rewrite_object, done_rewrite(file_gapi),
        [bucket.name, file.name, bucket.name, "new-file.ext", nil], **rewrite_object_args(destination_predefined_acl: "private", options: {retries: 0})

      file.service.mocked_service = mock

      file.rewrite "new-file.ext", acl: "private"

      mock.verify
    end

    it "can rewrite itself in the same bucket with ACL alias" do
      mock = Minitest::Mock.new
      mock.expect :rewrite_object, done_rewrite(file_gapi),
        [bucket.name, file.name, bucket.name, "new-file.ext", nil], **rewrite_object_args(destination_predefined_acl: "publicRead", options: {retries: 0})

      file.service.mocked_service = mock

      file.rewrite "new-file.ext", acl: :public

      mock.verify
    end

    it "can rewrite itself to a new customer-supplied encryption key (CSEK)" do
      options = { header: source_key_headers.merge(key_headers), retries: 0 }
      mock = Minitest::Mock.new
      mock.expect :rewrite_object, done_rewrite(file_gapi),
        [bucket.name, file.name, bucket.name, "new-file.ext", nil], **rewrite_object_args(rewrite_token: nil, user_project: nil, options: options)

      file.service.mocked_service = mock

      file.rewrite "new-file.ext", encryption_key: source_encryption_key, new_encryption_key: encryption_key

      mock.verify
    end

    it "can rewrite itself from default service encryption to a new customer-managed encryption key (CMEK) with new_kms_key" do
      mock = Minitest::Mock.new
      mock.expect :rewrite_object, done_rewrite(file_gapi),
                  [bucket.name, file.name, bucket.name, "new-file.ext", nil], **rewrite_object_args(destination_kms_key_name: kms_key, options: {retries: 0})

      file.service.mocked_service = mock

      file.rewrite "new-file.ext", new_kms_key: kms_key

      mock.verify
    end

    it "can rewrite itself from a customer-supplied encryption key (CSEK) to a new customer-managed encryption key (CMEK) with new_kms_key" do
      options = { header: source_key_headers, retries: 0 }
      mock = Minitest::Mock.new
      mock.expect :rewrite_object, done_rewrite(file_gapi),
                  [bucket.name, file.name, bucket.name, "new-file.ext", nil], **rewrite_object_args(destination_kms_key_name: kms_key, rewrite_token: nil, user_project: nil, options: options)

      file.service.mocked_service = mock

      file.rewrite "new-file.ext", encryption_key: source_encryption_key, new_kms_key: kms_key

      mock.verify
    end

    it "can rewrite itself with user_project set to true" do
      mock = Minitest::Mock.new
      mock.expect :rewrite_object, done_rewrite(file_gapi),
        [bucket.name, file_user_project.name, bucket.name, "new-file.ext", nil], **rewrite_object_args(rewrite_token: nil, user_project: "test", options: {retries: 0})

      file_user_project.service.mocked_service = mock

      copied = file_user_project.copy "new-file.ext"
      _(copied.user_project).must_equal true

      mock.verify
    end

    it "can rewrite itself to a different bucket" do
      mock = Minitest::Mock.new
      mock.expect :rewrite_object, done_rewrite(file_gapi),
        [bucket.name, file.name, "new-bucket", "new-file.ext", nil], **rewrite_object_args(options: {retries: 0})

      file.service.mocked_service = mock

      file.rewrite "new-bucket", "new-file.ext"

      mock.verify
    end

    it "can rewrite itself to a different bucket with generation" do
      mock = Minitest::Mock.new
      mock.expect :rewrite_object, done_rewrite(file_gapi),
        [bucket.name, file.name, "new-bucket", "new-file.ext", nil], **rewrite_object_args(source_generation: generation, options: {retries: 0})

      file.service.mocked_service = mock

      file.rewrite "new-bucket", "new-file.ext", generation: generation

      mock.verify
    end

    it "can rewrite itself to a different bucket with predefined ACL" do
      mock = Minitest::Mock.new
      mock.expect :rewrite_object, done_rewrite(file_gapi),
        [bucket.name, file.name, "new-bucket", "new-file.ext", nil], **rewrite_object_args(destination_predefined_acl: "private", options: {retries: 0})

      file.service.mocked_service = mock

      file.rewrite "new-bucket", "new-file.ext", acl: "private"

      mock.verify
    end

    it "can rewrite itself to a different bucket with ACL alias" do
      mock = Minitest::Mock.new
      mock.expect :rewrite_object, done_rewrite(file_gapi),
        [bucket.name, file.name, "new-bucket", "new-file.ext", nil], **rewrite_object_args(destination_predefined_acl: "publicRead", options: {retries: 0})

      file.service.mocked_service = mock

      file.rewrite "new-bucket", "new-file.ext", acl: :public

      mock.verify
    end

    it "can rewrite itself to a different bucket with customer-supplied encryption key" do
      options = { header: source_key_headers.merge(key_headers), retries: 0 }
      mock = Minitest::Mock.new
      mock.expect :rewrite_object, done_rewrite(file_gapi),
        [bucket.name, file.name, "new-bucket", "new-file.ext", nil], **rewrite_object_args(rewrite_token: nil, user_project: nil, options: options)


      file.service.mocked_service = mock

      file.rewrite "new-bucket", "new-file.ext", encryption_key: source_encryption_key, new_encryption_key: encryption_key

      mock.verify
    end

    it "can rewrite itself calling rewrite multiple times" do
      mock = Minitest::Mock.new
      mock.expect :rewrite_object, undone_rewrite("notyetcomplete"),
        [bucket.name, file.name, bucket.name, "new-file.ext", nil], **rewrite_object_args(options: {retries: 0})
      mock.expect :rewrite_object, undone_rewrite("keeptrying"),
        [bucket.name, file.name, bucket.name, "new-file.ext", nil], **rewrite_object_args(rewrite_token: "notyetcomplete", options: {retries: 0})
      mock.expect :rewrite_object, undone_rewrite("almostthere"),
        [bucket.name, file.name, bucket.name, "new-file.ext", nil], **rewrite_object_args(rewrite_token: "keeptrying", options: {retries: 0})
      mock.expect :rewrite_object, done_rewrite(file_gapi),
        [bucket.name, file.name, bucket.name, "new-file.ext", nil], **rewrite_object_args(rewrite_token: "almostthere", options: {retries: 0})

      file.service.mocked_service = mock

      # mock out sleep to make the test run faster
      def file.sleep *args
      end

      file.rewrite "new-file.ext"

      mock.verify
    end

    it "can rewrite itself calling rewrite multiple times with user_project set to true" do
      mock = Minitest::Mock.new
      mock.expect :rewrite_object, undone_rewrite("notyetcomplete"),
        [bucket.name, file_user_project.name, bucket.name, "new-file.ext", nil], **rewrite_object_args(rewrite_token: nil, user_project: "test", options: {retries: 0})
      mock.expect :rewrite_object, undone_rewrite("keeptrying"),
        [bucket.name, file_user_project.name, bucket.name, "new-file.ext", nil], **rewrite_object_args(rewrite_token: "notyetcomplete", user_project: "test", options: {retries: 0})
      mock.expect :rewrite_object, undone_rewrite("almostthere"),
        [bucket.name, file_user_project.name, bucket.name, "new-file.ext", nil], **rewrite_object_args(rewrite_token: "keeptrying", user_project: "test", options: {retries: 0})
      mock.expect :rewrite_object, done_rewrite(file_gapi),
        [bucket.name, file_user_project.name, bucket.name, "new-file.ext", nil], **rewrite_object_args(rewrite_token: "almostthere", user_project: "test", options: {retries: 0})

      file_user_project.service.mocked_service = mock

      # mock out sleep to make the test run faster
      def file_user_project.sleep *args
      end

      copied = file_user_project.copy "new-file.ext"
      _(copied.user_project).must_equal true

      mock.verify
    end

    it "can rewrite itself while updating its attributes" do
      mock = Minitest::Mock.new
      update_file_gapi = Google::Apis::StorageV1::Object.new
      update_file_gapi.cache_control = "private, max-age=0, no-cache"
      update_file_gapi.content_disposition = "inline; filename=filename.ext"
      update_file_gapi.content_encoding = "deflate"
      update_file_gapi.content_language = "de"
      update_file_gapi.content_type = "application/json"
      update_file_gapi.metadata = { "player" => "Bob", "score" => "10" }
      update_file_gapi.storage_class = "NEARLINE"

      mock.expect :rewrite_object, done_rewrite(file_gapi),
                  [bucket.name, file.name, bucket.name, "new-file.ext", update_file_gapi], **rewrite_object_args(options: {retries: 0})

      file.service.mocked_service = mock

      file.rewrite "new-file.ext" do |f|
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

    it "can rewrite itself while updating its attributes with force_copy_metadata set to true" do
      mock = Minitest::Mock.new
      update_file_gapi = Google::Apis::StorageV1::Object.new
      update_file_gapi.cache_control = "private, max-age=0, no-cache"
      update_file_gapi.content_disposition = "inline; filename=filename.ext"
      update_file_gapi.content_encoding = "deflate"
      update_file_gapi.content_language = "de"
      update_file_gapi.content_type = "application/json"
      update_file_gapi.metadata = { "player" => "Bob", "score" => "10" }
      update_file_gapi.storage_class = "NEARLINE"

      mock.expect :rewrite_object, done_rewrite(file_gapi),
                  [bucket.name, file.name, bucket.name, "new-file.ext", update_file_gapi], **rewrite_object_args(options: {retries: 0})

      file.service.mocked_service = mock

      file.rewrite "new-file.ext", force_copy_metadata: true do |f|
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

    it "can rewrite itself while updating its attributes with user_project set to true" do
      mock = Minitest::Mock.new
      update_file_gapi = Google::Apis::StorageV1::Object.new
      update_file_gapi.cache_control = "private, max-age=0, no-cache"
      update_file_gapi.content_disposition = "inline; filename=filename.ext"
      update_file_gapi.content_encoding = "deflate"
      update_file_gapi.content_language = "de"
      update_file_gapi.content_type = "application/json"
      update_file_gapi.metadata = { "player" => "Bob", "score" => "10" }
      update_file_gapi.storage_class = "NEARLINE"

      mock.expect :rewrite_object, done_rewrite(file_gapi),
                  [bucket.name, file_user_project.name, bucket.name, "new-file.ext", update_file_gapi], **rewrite_object_args(rewrite_token: nil, user_project: "test", options: {retries: 0})

      file_user_project.service.mocked_service = mock

      copied = file_user_project.rewrite "new-file.ext" do |f|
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
  end

  describe "File#rotate" do
    it "can rotate its customer-supplied encryption keys" do
      mock = Minitest::Mock.new
      options = { header: source_key_headers.merge(key_headers), retries: 0 }
      mock.expect :rewrite_object, done_rewrite(file_gapi),
        [bucket.name, file.name, bucket.name, file.name, nil], **rewrite_object_args(options: options)

      file.service.mocked_service = mock

      updated = file.rotate encryption_key: source_encryption_key, new_encryption_key: encryption_key
      _(updated.name).must_equal file.name

      mock.verify
    end

    it "can rotate its customer-supplied encryption keys with user_project set to true" do
      mock = Minitest::Mock.new
      options = { header: source_key_headers.merge(key_headers), retries: 0 }
      mock.expect :rewrite_object, done_rewrite(file_gapi),
        [bucket.name, file_user_project.name, bucket.name, file_user_project.name, nil], **rewrite_object_args(user_project: "test", options: options)

      file_user_project.service.mocked_service = mock

      updated = file_user_project.rotate encryption_key: source_encryption_key, new_encryption_key: encryption_key
      _(updated.name).must_equal file_user_project.name
      _(updated.user_project).must_equal true

      mock.verify
    end

    it "can rotate to a customer-supplied encryption key if previously unencrypted with customer key" do
      mock = Minitest::Mock.new
      options = { header: key_headers, retries: 0 }
      mock.expect :rewrite_object, done_rewrite(file_gapi),
        [bucket.name, file.name, bucket.name, file.name, nil], **rewrite_object_args(options: options)

      file.service.mocked_service = mock

      updated = file.rotate new_encryption_key: encryption_key
      _(updated.name).must_equal file.name

      mock.verify
    end

    it "can rotate from a customer-supplied encryption key to default service encryption" do
      mock = Minitest::Mock.new
      options = { header: source_key_headers, retries: 0 }
      mock.expect :rewrite_object, done_rewrite(file_gapi),
        [bucket.name, file.name, bucket.name, file.name, nil], **rewrite_object_args(options: options)

      file.service.mocked_service = mock

      updated = file.rotate encryption_key: source_encryption_key
      _(updated.name).must_equal file.name

      mock.verify
    end

    it "can rotate from default service encryption to a new customer-managed encryption key (CMEK) with new_kms_key" do
      mock = Minitest::Mock.new
      mock.expect :rewrite_object, done_rewrite(file_gapi), [bucket.name, file.name, bucket.name, file.name, nil], **rewrite_object_args(destination_kms_key_name: kms_key, options: {retries: 0})

      file.service.mocked_service = mock

      updated = file.rotate new_kms_key: kms_key
      _(updated.name).must_equal file.name

      mock.verify
    end

    it "can rotate from a customer-supplied encryption key (CSEK) to a new customer-managed encryption key (CMEK) with new_kms_key" do
      mock = Minitest::Mock.new
      options = { header: source_key_headers, retries: 0 }
      mock.expect :rewrite_object, done_rewrite(file_gapi), [bucket.name, file.name, bucket.name, file.name, nil], **rewrite_object_args(destination_kms_key_name: kms_key, options: options)

      file.service.mocked_service = mock

      updated = file.rotate encryption_key: source_encryption_key, new_kms_key: kms_key
      _(updated.name).must_equal file.name

      mock.verify
    end

    it "can rotate its customer-supplied encryption keys with multiple requests for large objects" do
      mock = Minitest::Mock.new
      options = { header: source_key_headers.merge(key_headers), retries: 0 }
      mock.expect :rewrite_object, undone_rewrite("notyetcomplete"), [bucket.name, file.name, bucket.name, file.name, nil], **rewrite_object_args(options: options)
      mock.expect :rewrite_object, done_rewrite(file_gapi),
                  [bucket.name, file.name, bucket.name, file.name, nil], **rewrite_object_args(rewrite_token: "notyetcomplete", options: options)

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
      mock.expect :rewrite_object, undone_rewrite("notyetcomplete"),
                  [bucket.name, file_user_project.name, bucket.name, file_user_project.name, nil], **rewrite_object_args(user_project: "test", options: options)
      mock.expect :rewrite_object, done_rewrite(file_gapi),
                  [bucket.name, file_user_project.name, bucket.name, file_user_project.name, nil], **rewrite_object_args(rewrite_token: "notyetcomplete", user_project: "test", options: options)

      file_user_project.service.mocked_service = mock

      # mock out sleep to make the test run faster
      def file_user_project.sleep *args
      end

      updated = file_user_project.rotate encryption_key: source_encryption_key, new_encryption_key: encryption_key
      _(updated.name).must_equal file_user_project.name
      _(updated.user_project).must_equal true

      mock.verify
    end
  end

  it "can reload itself" do
    file_name = "file.ext"

    mock = Minitest::Mock.new
    mock.expect :get_object, Google::Apis::StorageV1::Object.from_json(random_file_hash(bucket.name, file_name, generations[3]).to_json),
      [bucket.name, file_name], **get_object_args
    mock.expect :get_object, Google::Apis::StorageV1::Object.from_json(random_file_hash(bucket.name, file_name, generations[2]).to_json),
      [bucket.name, file_name], **get_object_args

    bucket.service.mocked_service = mock
    file.service.mocked_service = mock

    file = bucket.file file_name
    _(file.generation).must_equal generations[3]
    file.reload!
    _(file.generation).must_equal generations[2]

    mock.verify
  end

  it "can reload itself with user_project set to true" do
    file_name = "file.ext"

    mock = Minitest::Mock.new
    mock.expect :get_object, Google::Apis::StorageV1::Object.from_json(random_file_hash(bucket_user_project.name, file_name, generations[3]).to_json),
      [bucket_user_project.name, file_name], **get_object_args(user_project: "test")
    mock.expect :get_object, Google::Apis::StorageV1::Object.from_json(random_file_hash(bucket_user_project.name, file_name, generations[2]).to_json),
      [bucket_user_project.name, file_name], **get_object_args(user_project: "test")

    bucket_user_project.service.mocked_service = mock
    file.service.mocked_service = mock

    file = bucket_user_project.file file_name
    _(file.generation).must_equal generations[3]
    file.reload!
    _(file.generation).must_equal generations[2]

    mock.verify
  end

  it "can list its generations" do
    file_name = "file.ext"

    mock = Minitest::Mock.new
    mock.expect :get_object, Google::Apis::StorageV1::Object.from_json(random_file_hash(bucket.name, file_name, generations[0]).to_json),
      [bucket.name, file_name], **get_object_args
    mock.expect :list_objects, Google::Apis::StorageV1::Objects.new(kind: "storage#objects", items: file_gapis),
      [bucket.name], delimiter: nil, max_results: nil, page_token: nil, prefix: file_name, versions: true, user_project: nil, match_glob: nil, include_folders_as_prefixes: nil, filter: nil,soft_deleted: nil, options: {}

    bucket.service.mocked_service = mock
    file.service.mocked_service = mock

    file = bucket.file file_name
    _(file.generation).must_equal generations[0]

    file_generations = file.generations
    _(file_generations.count).must_equal 4
    file_generations.each do |f|
      _(f).must_be_kind_of Google::Cloud::Storage::File
      _(f.user_project).must_be :nil?
    end
    _(file_generations.map(&:generation)).must_equal generations

    mock.verify
  end

  it "can list its generations with user_project set to true" do
    file_name = "file.ext"

    mock = Minitest::Mock.new
    mock.expect :get_object, Google::Apis::StorageV1::Object.from_json(random_file_hash(bucket_user_project.name, file_name, generations[0]).to_json),
      [bucket_user_project.name, file_name], **get_object_args(user_project: "test")
    mock.expect :list_objects, Google::Apis::StorageV1::Objects.new(kind: "storage#objects", items: file_gapis),
      [bucket.name], delimiter: nil, max_results: nil, page_token: nil, prefix: file_name, versions: true, user_project: "test", match_glob: nil, include_folders_as_prefixes: nil, filter:nil, soft_deleted: nil, options: {}

    bucket_user_project.service.mocked_service = mock
    file.service.mocked_service = mock

    file = bucket_user_project.file file_name
    _(file.generation).must_equal generations[0]
    _(file.user_project).must_equal true

    file_generations = file.generations
    _(file_generations.count).must_equal 4
    file_generations.each do |f|
      _(f).must_be_kind_of Google::Cloud::Storage::File
      _(f.user_project).must_equal true
    end
    _(file_generations.map(&:generation)).must_equal generations

    mock.verify
  end

  it "knows its KMS encryption key" do
    _(file.kms_key).must_equal kms_key
  end

  describe "object lock" do
    let(:bucket_name) { "object-lock-bucket" }
    let(:retention_retain_until_time) { DateTime.new 2023, 12, 31, 4, 5, 6 }
    let(:retention_mode_unlocked) { "Unlocked" }
    let(:retention_mode_locked) { "Locked" }

    let(:file_hash) { random_file_hash bucket_name, "file.ext", retention_params: { mode: retention_mode_unlocked, retain_until_time: retention_retain_until_time } }
    let(:file_gapi) { Google::Apis::StorageV1::Object.from_json file_hash.to_json }
    let(:file) { Google::Cloud::Storage::File.from_gapi file_gapi, storage.service }
    let(:file_user_project) { Google::Cloud::Storage::File.from_gapi file_gapi, storage.service, user_project: true }

    it "can create file with future retain_until_time" do
      retention_params = { mode: retention_mode_unlocked, retain_until_time: retention_retain_until_time }
      patch_file_gapi = Google::Apis::StorageV1::Object.new retention: Google::Apis::StorageV1::Object::Retention.from_json(file_retention_hash(retention_params).to_json)

      mock = Minitest::Mock.new

      mock.expect :patch_object, file_gapi, [bucket_name, file.name, patch_file_gapi], **patch_object_args(options: {retries: 0})
      file.service.mocked_service = mock
      file.retention = retention_params

      mock.verify

      _(file.retention).must_be_kind_of Google::Apis::StorageV1::Object::Retention
      _(file.retention.mode).must_equal retention_mode_unlocked
      _(file.retention.retain_until_time).must_equal retention_retain_until_time
    end
  end

  describe "fetch details from gs_url" do
    let(:bucket_name) { "my-random-bucket" }
    let(:file_path) {"file.jpeg"}
    let(:file) {Google::Cloud::Storage::File}
    let(:param) {"param1"}
    let(:param_val) {"test"}
    let(:gs_url) {"gs://#{bucket_name}/#{file_path}"}

    it "it returns file_name and bucket_name from given gs url"  do
      url_items = file.from_gs_url gs_url
      assert_equal bucket_name, url_items["bucket_name"]
      assert_equal file_path, url_items["file_path"]
    end

    it "it returns file_name, bucket_name and url params in options hash from given gs url with parameters"  do
      gs_url= "gs://#{bucket_name}/#{file_path}?#{param}=#{param_val}"
      url_items = file.from_gs_url gs_url
      assert_equal bucket_name, url_items["bucket_name"]
      assert_equal file_path, url_items["file_path"]
      expected_params_hash_in_output = {'param1' =>'test'}
      assert_equal expected_params_hash_in_output, url_items["options"]
    end

    it "it returns file_path with subfolder name and file name and bucket_name from given gs url"  do
      file_path = "avatars/#{file_path}"
      gs_url = "gs://#{bucket_name}/#{file_path}"
      url_items = file.from_gs_url gs_url
      assert_equal bucket_name, url_items["bucket_name"]
      assert_equal file_path, url_items["file_path"]
    end

    it "raises error if url provided is not a valid gs url" do
      invalid_gs_url = "http://my_bucket/my_file.txt"
      assert_raises ArgumentError do
        file.from_gs_url invalid_gs_url
      end
    end
  end

  describe "public_url with custom endpoint and detached instances" do
    let(:custom_universe_domain) { "mydomain1.com" }

    def build_file service
      Google::Cloud::Storage::File.from_gapi file_gapi, service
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

    it "falls back to GOOGLEAPIS_URL when service is nil" do
      detached = build_file nil
      _(detached.public_url).must_equal "https://storage.googleapis.com/#{detached.bucket}/#{detached.name}"
      _(detached.public_url(protocol: :http)).must_equal "http://storage.googleapis.com/#{detached.bucket}/#{detached.name}"
    end

    it "falls back to GOOGLEAPIS_URL on File::Updater instances" do
      updater = Google::Cloud::Storage::File::Updater.new file_gapi
      _(updater.public_url).must_equal "https://storage.googleapis.com/#{updater.bucket}/#{updater.name}"
      _(updater.public_url(protocol: :http)).must_equal "http://storage.googleapis.com/#{updater.bucket}/#{updater.name}"
    end

    ["", "localhost:9000", "ftp://example.com/"].each do |bad_endpoint|
      it "raises ArgumentError for an invalid endpoint (#{bad_endpoint.inspect})" do
        service = Google::Cloud::Storage::Service.new project, credentials, host: bad_endpoint
        custom_file = build_file service

        error = expect { custom_file.public_url }.must_raise ArgumentError
        _(error.message).must_include "https://storage.example.com/"
      end
    end
  end

  def gzip_data data
    gz = StringIO.new "".b
    z = Zlib::GzipWriter.new(gz)
    z.write data
    z.close # write the gzip footer

    gz.string
  end

  def with_chunked_gzip_reader_guard
    chunk_reads = 0
    read_guard = Module.new do
      define_method :read do |*args|
        raise "Zlib::GzipReader#read called without a length limit" if args.empty? || args.first.nil?
        result = super(*args)
        chunk_reads += 1 if result && !result.empty?
        result
      end

      define_method :readpartial do |*args|
        raise "Zlib::GzipReader#readpartial called without a length limit" if args.empty? || args.first.nil?
        result = super(*args)
        chunk_reads += 1 unless result.empty?
        result
      end
    end

    orig_new = Zlib::GzipReader.method :new
    orig_open = Zlib::GzipReader.method :open

    stub_new = lambda do |*args, **kwargs|
      gz = orig_new.call(*args, **kwargs)
      gz.singleton_class.prepend read_guard
      gz
    end

    stub_open = lambda do |*args, **kwargs, &block|
      orig_open.call(*args, **kwargs) do |gz|
        gz.singleton_class.prepend read_guard
        block.call gz
      end
    end

    Zlib::GzipReader.stub :new, stub_new do
      Zlib::GzipReader.stub :open, stub_open do
        yield
      end
    end

    _(chunk_reads).must_be :>, 1
  end

  def capture_gzip_temp_files fail_in_dir: nil, error_class: nil
    created = []
    failed_dirs = []
    orig_new = Tempfile.method :new
    stub_new = lambda do |basename, *args, **kwargs|
      if basename == "google-cloud-storage-gzip" && fail_in_dir && args.first == fail_in_dir
        failed_dirs << fail_in_dir
        raise error_class, fail_in_dir
      end

      orig_new.call(basename, *args, **kwargs).tap do |temp_file|
        created << [temp_file, temp_file.path, args.first] if basename == "google-cloud-storage-gzip"
      end
    end

    Tempfile.stub :new, stub_new do
      yield
    end

    [created, failed_dirs]
  end
end
