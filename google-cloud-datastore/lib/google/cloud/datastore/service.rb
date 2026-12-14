# Copyright 2016 Google LLC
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


require "google/cloud/errors"
require "google/cloud/datastore/credentials"
require "google/cloud/datastore/version"
require "google/cloud/datastore/v1"

module Google
  module Cloud
    module Datastore
      ##
      # @private Represents the GAX Datastore service, including all the API
      # methods.
      class Service
        attr_accessor :project
        attr_accessor :credentials
        attr_accessor :host
        attr_accessor :timeout
        attr_accessor :database

        ##
        # Creates a new Service instance.
        def initialize project, credentials, database, host: nil, timeout: nil, universe_domain: nil
          @project = project
          @credentials = credentials
          @host = host
          @timeout = timeout
          @database = database
          @universe_domain = universe_domain
        end

        def universe_domain
          client = mocked_service || @service
          client_universe = client.universe_domain if client.respond_to? :universe_domain
          client_universe ||
            resolved_universe_domain ||
            ENV["GOOGLE_CLOUD_UNIVERSE_DOMAIN"] ||
            "googleapis.com"
        end

        def service
          return mocked_service if mocked_service
          @service ||= begin
            endpoint = resolved_endpoint
            universe = resolved_universe_domain

            V1::Datastore::Client.new do |config|
              config.credentials = credentials if credentials
              override_client_config_timeouts config if timeout
              config.endpoint = endpoint if endpoint
              config.universe_domain = universe if universe
              config.lib_name = "gccl"
              config.lib_version = Google::Cloud::Datastore::VERSION
              config.metadata = { "google-cloud-resource-prefix": "projects/#{@project}/databases/#{database}" }
            end
          end
        end

        attr_accessor :mocked_service

        ##
        # Allocate IDs for incomplete keys.
        # (This is useful for referencing an entity before it is inserted.)
        def allocate_ids *incomplete_keys
          service.allocate_ids project_id: project, database_id: database, keys: incomplete_keys
        end

        ##
        # Look up entities by keys.
        def lookup *keys, consistency: nil, transaction: nil, read_time: nil
          read_options = generate_read_options consistency, transaction, read_time
          service.lookup project_id: project, database_id: database, keys: keys, read_options: read_options
        end

        # Query for entities.
        def run_query query, namespace = nil, consistency: nil, transaction: nil, read_time: nil, explain_options: nil
          if explain_options
            explain_options = ::Gapic::Protobuf.coerce(explain_options,
                                                       to: ::Google::Cloud::Datastore::V1::ExplainOptions)
          end

          gql_query = nil
          if query.is_a? Google::Cloud::Datastore::V1::GqlQuery
            gql_query = query
            query = nil
          end
          read_options = generate_read_options consistency, transaction, read_time
          if namespace
            partition_id = Google::Cloud::Datastore::V1::PartitionId.new(
              namespace_id: namespace
            )
          end

          service.run_query project_id: project,
                            database_id: database,
                            partition_id: partition_id,
                            read_options: read_options,
                            query: query,
                            gql_query: gql_query,
                            explain_options: explain_options
        end

        ## Query for aggregates
        def run_aggregation_query query, namespace = nil, consistency: nil, transaction: nil, read_time: nil,
                                  explain_options: nil
          if explain_options
            explain_options = ::Gapic::Protobuf.coerce(
              explain_options,
              to: ::Google::Cloud::Datastore::V1::ExplainOptions
            )
          end

          gql_query = nil
          if query.is_a? Google::Cloud::Datastore::V1::GqlQuery
            gql_query = query
            query = nil
          end
          read_options = generate_read_options consistency, transaction, read_time
          if namespace
            partition_id = Google::Cloud::Datastore::V1::PartitionId.new(
              namespace_id: namespace
            )
          end

          service.run_aggregation_query project_id: project,
                                        partition_id: partition_id,
                                        read_options: read_options,
                                        aggregation_query: query,
                                        gql_query: gql_query,
                                        explain_options: explain_options
        end

        ##
        # Begin a new transaction.
        def begin_transaction read_only: nil, previous_transaction: nil, read_time: nil
          if read_only
            transaction_options = Google::Cloud::Datastore::V1::TransactionOptions.new
            transaction_options.read_only =
              Google::Cloud::Datastore::V1::TransactionOptions::ReadOnly.new \
                read_time: read_time_to_timestamp(read_time)

          end
          if previous_transaction
            transaction_options ||= Google::Cloud::Datastore::V1::TransactionOptions.new
            rw = Google::Cloud::Datastore::V1::TransactionOptions::ReadWrite.new(
              previous_transaction: previous_transaction.encode("ASCII-8BIT")
            )
            transaction_options.read_write = rw
          end
          service.begin_transaction project_id: project, database_id: database, transaction_options: transaction_options
        end

        ##
        # Commit a transaction, optionally creating, deleting or modifying
        # some entities.
        def commit mutations, transaction: nil
          mode = transaction.nil? ? :NON_TRANSACTIONAL : :TRANSACTIONAL
          service.commit project_id: project, database_id: database, mode: mode,
                         mutations: mutations, transaction: transaction
        end

        ##
        # Roll back a transaction.
        def rollback transaction
          service.rollback project_id: project, database_id: database, transaction: transaction
        end

        def inspect
          "#{self.class}(#{@project})(#{database})"
        end

        protected

        ##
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

        def generate_read_options consistency, transaction, read_time
          if consistency == :eventual
            return Google::Cloud::Datastore::V1::ReadOptions.new(
              read_consistency: :EVENTUAL
            )
          elsif consistency == :strong
            return Google::Cloud::Datastore::V1::ReadOptions.new(
              read_consistency: :STRONG
            )
          elsif transaction
            return Google::Cloud::Datastore::V1::ReadOptions.new(
              transaction: transaction
            )
          elsif read_time
            return Google::Cloud::Datastore::V1::ReadOptions.new(
              read_time: read_time_to_timestamp(read_time)
            )
          end
          nil
        end

        ##
        # @private Converts a time-like object to a Google::Protobuf::Timestamp.
        #
        #   Any object that responds to `#to_time` is a valid input.
        #
        # @param time [Time, DateTime, Google::Protobuf::Timestamp, nil] The
        #   time object to convert. If `nil`, `nil` will be returned.
        #
        # @return [Google::Protobuf::Timestamp, nil] The converted Protobuf timestamp,
        #   or `nil` if the input was `nil`.
        #
        def read_time_to_timestamp time
          return nil if time.nil?

          # Force the object to be a Time object.
          time = time.to_time.utc

          Google::Protobuf::Timestamp.new(
            seconds: time.to_i,
            nanos: time.usec * 1000
          )
        end

        private

        def resolved_endpoint
          host ||
            V1::Datastore::Client.configure.endpoint ||
            configured_datastore_option(:endpoint)
        end

        def resolved_universe_domain
          @universe_domain ||
            V1::Datastore::Client.configure.universe_domain ||
            configured_datastore_option(:universe_domain)
        end

        def configured_datastore_option key
          return unless Google::Cloud.respond_to?(:configure) &&
                        Google::Cloud.configure.subconfig?(:datastore)

          config = Google::Cloud.configure.datastore
          config[key] if config.respond_to? key
        end
      end
    end
  end
end
