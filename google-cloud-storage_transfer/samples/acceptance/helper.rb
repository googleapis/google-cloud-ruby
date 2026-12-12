# Copyright 2021 Google LLC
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

require "google/cloud/pubsub"
require "google/cloud/storage"
require "google/cloud/storage_transfer"
require "minitest/autorun"
require "minitest/focus"
require "minitest/hooks/default"

def grant_sts_permissions project_id:, bucket_name:
  client = Google::Cloud::StorageTransfer.storage_transfer_service
  request = { project_id: project_id }
  response = client.get_google_service_account request
  email = response.account_email

  storage = Google::Cloud::Storage.new
  bucket = storage.bucket bucket_name

  object_viewer = "roles/storage.objectViewer"
  bucket_reader = "roles/storage.legacyBucketReader"
  bucket_writer = "roles/storage.legacyBucketWriter"
  member = "serviceAccount:#{email}"

  bucket.policy requested_policy_version: 3 do |policy|
    policy.version = 3
    policy.bindings.insert(
      role:      object_viewer,
      members:   member
    )
  end

  bucket.policy requested_policy_version: 3 do |policy|
    policy.version = 3
    policy.bindings.insert(
      role:      bucket_reader,
      members:   member
    )
  end

  bucket.policy requested_policy_version: 3 do |policy|
    policy.version = 3
    policy.bindings.insert(
      role:      bucket_writer,
      members:   member
    )
  end
end

def grant_pubsub_permissions project_id:, topic:, subscription:
  pubsub = Google::Cloud::PubSub.new
  storage_client = Google::Cloud::Storage.new
  storage_transfer_client = Google::Cloud::StorageTransfer.storage_transfer_service
  request = { project_id: project_id }
  response = storage_transfer_client.get_google_service_account request
  email = response.account_email
  member = "serviceAccount:#{email}"

  topic_policy = {
    bindings: [
      {
        role: "roles/pubsub.publisher",
        members: ["serviceAccount:#{storage_client.service_account_email}"]
      }
    ]
  }
  pubsub.iam.set_iam_policy resource: topic.name, policy: topic_policy

  subscription_policy = {
    bindings: [
      {
        role: "roles/pubsub.subscriber",
        members: [member]
      }
    ]
  }
  pubsub.iam.set_iam_policy resource: subscription.name, policy: subscription_policy
end

def delete_transfer_job project_id:, job_name:
  storage_transfer_client = Google::Cloud::StorageTransfer.storage_transfer_service

  transfer_job = {
    name: job_name,
    status: :DELETED
  }

  delete_request = {
    job_name: job_name,
    project_id: project_id,
    transfer_job: transfer_job
  }

  storage_transfer_client.update_transfer_job delete_request
end

def random_bucket_name
  t = Time.now.utc.iso8601.gsub ":", "-"
  "ruby-storagetransfer-samples-test-#{t}-#{SecureRandom.hex 4}".downcase
end

def create_bucket_helper bucket_name, storage_class: nil
  storage_client = Google::Cloud::Storage.new
  retry_resource_exhaustion do
    storage_client.create_bucket(bucket_name, storage_class: storage_class || nil)
  end
end

def delete_bucket_helper bucket_name
  storage_client = Google::Cloud::Storage.new
  retry_resource_exhaustion do
    bucket = storage_client.bucket bucket_name
    return unless bucket

    bucket.files.each(&:delete)
    bucket.delete
  end
end

def retry_resource_exhaustion
  last_error = nil
  5.times do
    return yield
  rescue Google::Cloud::ResourceExhaustedError => e
    last_error = e
    puts "\n#{e} Gonna try again"
    sleep rand(10..16)
  rescue Google::Cloud::FailedPreconditionError => e
    # Bucket IAM grants for the transfer service agent take time to propagate.
    raise e unless e.message.include? "does not have required permissions"

    last_error = e
    puts "\n#{e} Gonna try again"
    sleep rand(10..16)
  rescue StandardError => e
    puts "\n#{e}"
    raise e
  end
  raise last_error if last_error.is_a? Google::Cloud::FailedPreconditionError

  raise Google::Cloud::ResourceExhaustedError, "Maybe take a break from creating and deleting buckets for a bit"
end
