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

require "cgi/escape"

require "google-cloud-firestore"
require "google/cloud/env"
require "google/cloud/errors"
require "google/cloud/firestore/credentials"
require "google/cloud/firestore/version"
require "google/cloud/firestore/v1"

module Google
  module Cloud
    module Firestore
      ##
      # @private Represents the gRPC Firestore service, including all the API
      # methods.
      class Service
        attr_accessor :project
        attr_accessor :credentials
        attr_accessor :timeout
        attr_accessor :host
        attr_accessor :database

        ##
        # Creates a new Service instance.
        def initialize project, credentials, host: nil, timeout: nil, database: nil,
                       transport: :grpc, universe_domain: nil
          @project = project
          @credentials = credentials
          @host = host
          @timeout = timeout
          @database = database
          @transport = transport
          @universe_domain = universe_domain
        end

        def universe_domain
          client_universe = @firestore.universe_domain if @firestore.respond_to? :universe_domain
          client_universe ||
            resolved_universe_domain ||
            ENV["GOOGLE_CLOUD_UNIVERSE_DOMAIN"] ||
            "googleapis.com"
        end

        def firestore
          @firestore ||= begin
            endpoint = resolved_endpoint
            universe = resolved_universe_domain
            firestore_client_class.new do |config|
              config.credentials = credentials if credentials
              override_client_config_timeouts config if timeout
              config.endpoint = endpoint if endpoint
              config.universe_domain = universe if universe
              config.lib_name = "gccl"
              config.lib_version = Google::Cloud::Firestore::VERSION
              routing_val = CGI.escapeURIComponent "projects/#{@project}/databases/#{@database}"
              config.metadata = { "x-goog-request-params": "database=#{routing_val}" }
            end
          end
        end

        def get_documents document_paths, mask: nil, transaction: nil, read_time: nil
          batch_get_req = {
            database:  database_path,
            documents: document_paths,
            mask:      document_mask(mask)
          }
          if transaction.is_a? String
            batch_get_req[:transaction] = transaction
          elsif transaction
            batch_get_req[:new_transaction] = transaction
          end
          if read_time
            batch_get_req[:read_time] = read_time_to_timestamp(read_time)
          end
          firestore.batch_get_documents batch_get_req, call_options(parent: database_path, transaction: transaction)
        end

        ##
        # Returns a list of DocumentReferences that are directly nested under
        # the given collection. Fetches all documents from the server, but
        # provides an empty field mask to avoid unnecessary data transfer. Sets
        # the showMissing flag to true to support full document traversal. If
        # there are too many documents, recommendation will be not to call this
        # method.
        def list_documents parent, collection_id, token: nil, max: nil, read_time: nil
          mask = { field_paths: [] }
          list_docs_req = {
            parent:        parent,
            collection_id: collection_id,
            page_size:     max,
            page_token:    token,
            mask:          mask,
            show_missing:  true,
            read_time:     read_time_to_timestamp(read_time)
          }
          paged_enum = firestore.list_documents list_docs_req, call_options(parent: database_path)
          paged_enum.response
        end

        def list_collections parent, token: nil, max: nil, read_time: nil
          firestore.list_collection_ids(
            {
              parent: parent,
              page_size: max,
              page_token: token,
              read_time: read_time_to_timestamp(read_time)
            },
            call_options(parent: database_path)
          )
        end

        ##
        # Returns Google::Cloud::Firestore::V1::PartitionQueryResponse
        def partition_query parent, query_grpc, partition_count, token: nil, max: nil, read_time: nil
          request = Google::Cloud::Firestore::V1::PartitionQueryRequest.new(
            parent: parent,
            structured_query: query_grpc,
            partition_count: partition_count,
            page_token: token,
            page_size: max,
            read_time: read_time_to_timestamp(read_time)
          )
          paged_enum = firestore.partition_query request, call_options(parent: database_path)
          paged_enum.response
        end

        def run_query path, query_grpc, transaction: nil, read_time: nil, explain_options: nil
          run_query_req = {
            parent:           path,
            structured_query: query_grpc
          }

          if transaction.is_a? String
            run_query_req[:transaction] = transaction
          elsif transaction
            run_query_req[:new_transaction] = transaction
          end

          if read_time
            run_query_req[:read_time] = read_time_to_timestamp(read_time)
          end

          if explain_options
            run_query_req[:explain_options] = explain_options
          end

          firestore.run_query run_query_req, call_options(parent: database_path, transaction: transaction)
        end

        ##
        # Returns Google::Cloud::Firestore::V1::RunAggregationQueryResponse
        def run_aggregate_query parent, structured_aggregation_query, transaction: nil, explain_options: nil
          request = Google::Cloud::Firestore::V1::RunAggregationQueryRequest.new(
            parent: parent,
            structured_aggregation_query: structured_aggregation_query
          )
          if transaction.is_a? String
            request.transaction = transaction
          elsif transaction
            request.new_transaction = transaction
          end
          if explain_options
            request.explain_options = explain_options
          end
          firestore.run_aggregation_query request, call_options(parent: database_path, transaction: transaction)
        end

        def listen enum
          firestore.listen enum, call_options(parent: database_path)
        end

        def begin_transaction transaction_opt
          firestore.begin_transaction(
            {
              database: database_path,
              options:  transaction_opt
            },
            call_options(parent: database_path, transaction: transaction_opt)
          )
        end

        def commit writes, transaction: nil
          commit_req = {
            database: database_path,
            writes:   writes
          }
          commit_req[:transaction] = transaction if transaction

          firestore.commit commit_req, call_options(parent: database_path, transaction: transaction)
        end

        def rollback transaction
          firestore.rollback(
            {
              database:    database_path,
              transaction: transaction
            },
            call_options(parent: database_path, transaction: transaction)
          )
        end

        ##
        # Makes the BatchWrite API call. Contains the list of write operations to be processed.
        #
        # @return [::Google::Cloud::Firestore::V1::BatchWriteResponse]
        def batch_write writes
          batch_write_req = {
            database: database_path,
            writes: writes
          }
          firestore.batch_write batch_write_req, call_options(parent: database_path)
        end

        def database_path project_id: project, database_id: database
          # Originally used V1::FirestoreClient.database_root_path until it was removed in #5405.
          "projects/#{project_id}/databases/#{database_id}"
        end

        def documents_path project_id: project, database_id: database
          # Originally used V1::FirestoreClient.document_root_path until it was removed in #5405.
          "projects/#{project_id}/databases/#{database_id}/documents"
        end

        def inspect
          "#{self.class}(#{@project})(#{@database})"
        end

        def read_time_to_timestamp read_time
          return nil if read_time.nil?

          raise TypeError, "read_time is expected to be a Time object" unless read_time.is_a? Time

          Google::Protobuf::Timestamp.new(
            seconds: read_time.to_i,
            nanos:   read_time.usec * 1000
          )
        end

        protected

        def default_headers parent = nil, transaction: nil
          parent ||= database_path
          routing_val = CGI.escapeURIComponent parent
          {
            "x-goog-request-params" => "database=#{routing_val}",
            "x-goog-is-transaction" => (!transaction.nil?).to_s
          }
        end

        def call_options parent: nil, token: nil, transaction: nil
          Gapic::CallOptions.new(**{
            metadata:   default_headers(parent, transaction: transaction),
            page_token: token
          }.compact)
        end

        def document_mask mask
          return nil if mask.nil?

          mask = Array(mask).map(&:to_s).reject(&:empty?)
          return nil if mask.empty?

          Google::Cloud::Firestore::V1::DocumentMask.new field_paths: mask
        end

        ##
        # @private
        # Applies the timeout to the client-wide config and to every RPC config.
        # The generated client gives each RPC its own default timeout, which takes
        # precedence over the client-wide one.
        def override_client_config_timeouts config
          config.timeout = timeout
          rpc_names = config.rpcs.methods - Object.methods
          rpc_names.each do |rpc_name|
            rpc = config.rpcs.send rpc_name
            rpc.timeout = timeout if rpc.respond_to? :timeout=
          end
        end

        private

        def firestore_client_class
          @transport == :rest ? V1::Firestore::Rest::Client : V1::Firestore::Client
        end

        def resolved_endpoint
          host ||
            firestore_client_class.configure.endpoint ||
            configured_firestore_option(:endpoint)
        end

        def resolved_universe_domain
          @universe_domain ||
            firestore_client_class.configure.universe_domain ||
            configured_firestore_option(:universe_domain)
        end

        def configured_firestore_option key
          Google::Cloud.configure.firestore[key]
        end
      end
    end
  end
end
