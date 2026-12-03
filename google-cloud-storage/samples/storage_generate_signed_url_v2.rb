# Copyright 2020 Google LLC
#
# Licensed under the Apache License, Version 2.0 (the "License");
# you may not use this file except in compliance with the License.
# You may obtain a copy of the License at
#
#     http://www.apache.org/licenses/LICENSE-2.0
#
# Unless required by applicable law or agreed to in writing, software
# distributed under the License is distributed on an "AS IS" BASIS,
# WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
# See the License for the specific language governing permissions and
# limitations under the License.

# [START storage_generate_signed_url_v2]
def generate_signed_url_v2 bucket_name:, file_name:
  # The ID of your GCS bucket
  # bucket_name = "your-unique-bucket-name"

  # The ID of your GCS object
  # file_name = "your-file-name"

  require "google/cloud/storage"

  storage = Google::Cloud::Storage.new
  bucket  = storage.bucket bucket_name
  file    = bucket.file file_name

  # Warning: The legacy V2 signing process isn't considered secure and lacks the
  # security protections of V4 signing.
  # For stronger security, use the V4 signing process
  # (https://cloud.google.com/storage/docs/access-control/signed-urls) instead
  # and migrate any existing V2 signed URL workflows to V4.
  url = file.signed_url version: :v2

  puts "The signed url for #{file_name} is #{url}"
end
# [END storage_generate_signed_url_v2]

generate_signed_url_v2 bucket_name: ARGV.shift, file_name: ARGV.shift if $PROGRAM_NAME == __FILE__
