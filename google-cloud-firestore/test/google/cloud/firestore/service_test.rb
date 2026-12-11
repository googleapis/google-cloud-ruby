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

describe Google::Cloud::Firestore::Service do
  let(:project) { "projectID" }
  let(:database) { "(default)" }
  let(:rpc_names) { Google::Cloud::Firestore::V1::Firestore::Client.configure.rpcs.methods - Object.methods }

  it "applies the timeout to the client and every RPC config" do
    service = Google::Cloud::Firestore::Service.new project, :this_channel_is_insecure, database: database, timeout: 5
    config = service.firestore.configure

    _(config.timeout).must_equal 5
    _(rpc_names).wont_be :empty?
    rpc_names.each do |rpc_name|
      rpc = config.rpcs.send rpc_name
      next unless rpc.respond_to? :timeout=
      _(rpc.timeout).must_equal 5, "expected #{rpc_name} timeout to be 5"
    end
  end

  it "keeps the RPC default timeouts when no timeout is given" do
    service = Google::Cloud::Firestore::Service.new project, :this_channel_is_insecure, database: database
    config = service.firestore.configure
    defaults = Google::Cloud::Firestore::V1::Firestore::Client.configure

    _(config.rpcs.get_document.timeout).must_equal defaults.rpcs.get_document.timeout
    _(config.rpcs.batch_get_documents.timeout).must_equal defaults.rpcs.batch_get_documents.timeout
  end
end
