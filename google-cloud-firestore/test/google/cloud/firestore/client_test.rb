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

describe Google::Cloud::Firestore::Client, :mock_firestore do
  before do
    Google::Cloud.configure.reset!
  end

  after do
    Google::Cloud.configure.reset!
  end

  it "knows the project and database identifiers" do
    _(firestore).must_be_kind_of Google::Cloud::Firestore::Client
    _(firestore.project_id).must_equal project
    _(firestore.database_id).must_equal "(default)"
    _(firestore.path).must_equal "projects/projectID/databases/(default)"
  end

  it "knows the project and database identifiers" do
    _(secondary_firestore).must_be_kind_of Google::Cloud::Firestore::Client
    _(secondary_firestore.project_id).must_equal project
    _(secondary_firestore.database_id).must_equal secondary_database
    _(secondary_firestore.path).must_equal "projects/projectID/databases/#{secondary_database}"
    _(secondary_firestore.service.documents_path).must_equal "projects/projectID/databases/#{secondary_database}/documents"
  end

  it "returns the default universe domain" do
    ENV.stub :[], nil do
      _(firestore.universe_domain).must_equal "googleapis.com"
    end
  end

  it "returns a custom universe domain" do
    ENV.stub :[], nil do
      universe = "myuniverse.com"
      service = Google::Cloud::Firestore::Service.new(
        project, credentials, database: database, universe_domain: universe
      )
      custom_firestore = Google::Cloud::Firestore::Client.new service
      _(custom_firestore.universe_domain).must_equal universe
    end
  end

  it "delegates universe_domain to mocked @firestore when it responds to universe_domain" do
    ENV.stub :[], nil do
      mock = Minitest::Mock.new
      mock.expect :universe_domain, "mocked.example.com"
      service = Google::Cloud::Firestore::Service.new project, credentials, database: database
      service.instance_variable_set :@firestore, mock
      client = Google::Cloud::Firestore::Client.new service

      _(client.universe_domain).must_equal "mocked.example.com"
      mock.verify
    end
  end

  it "falls back when mocked @firestore returns nil from universe_domain" do
    ENV.stub :[], nil do
      mock = Minitest::Mock.new
      mock.expect :universe_domain, nil
      service = Google::Cloud::Firestore::Service.new(
        project, credentials, database: database, universe_domain: "fallback.example.com"
      )
      service.instance_variable_set :@firestore, mock
      client = Google::Cloud::Firestore::Client.new service

      _(client.universe_domain).must_equal "fallback.example.com"
      mock.verify
    end
  end
end
