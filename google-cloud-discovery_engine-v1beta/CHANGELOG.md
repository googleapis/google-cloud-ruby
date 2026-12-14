# Changelog

### 0.33.0 (2026-12-03)

#### Features

* update API sources and regenerate ([#36761](https://github.com/googleapis/google-cloud-ruby/issues/36761)) 

### 0.32.0 (2026-11-04)

#### Features

* update API sources and regenerate ([#36692](https://github.com/googleapis/google-cloud-ruby/issues/36692)) 

### 0.31.0 (2026-10-26)

#### Features

* regenerate with gapic-generator-cloud 0.53.0 (gapic-common ~&gt; 1.5) ([#36635](https://github.com/googleapis/google-cloud-ruby/issues/36635)) 
* regenerate with gapic-generator-cloud 0.54.0 (gapic-common ~&gt; 1.6) ([#36658](https://github.com/googleapis/google-cloud-ruby/issues/36658)) 
* update API sources and regenerate ([#36650](https://github.com/googleapis/google-cloud-ruby/issues/36650)) 

### 0.30.0 (2026-08-27)

#### Features

* update API sources and regenerate ([#36469](https://github.com/googleapis/google-cloud-ruby/issues/36469)) 

### 0.29.0 (2026-08-24)

#### Features

* expose StreamAssistRequest agents_spec and agent_id ([#36315](https://github.com/googleapis/google-cloud-ruby/issues/36315)) 

### 0.28.1 (2026-08-05)

#### Bug Fixes

* generate double-wildcard path patterns with capture groups ([#35052](https://github.com/googleapis/google-cloud-ruby/issues/35052)) 

### 0.28.0 (2026-06-17)

#### Features

* regenerate v1beta proto snapshot for feature parity with v1 ([#34615](https://github.com/googleapis/google-cloud-ruby/issues/34615)) 

### 0.27.0 (2026-06-11)

#### Features

* update gapic-common dependency to 1.3 and document retry jitter ([#34045](https://github.com/googleapis/google-cloud-ruby/issues/34045)) 

### 0.26.0 (2026-04-15)

#### Features

* add AUTO condition to SearchAsYouTypeSpec in v1alpha and v1beta ([#33829](https://github.com/googleapis/google-cloud-ruby/issues/33829)) 

### 0.25.0 (2026-03-31)

#### Features

* Update DataStoreSpec and add BoostSpec to SearchService ([#33322](https://github.com/googleapis/google-cloud-ruby/issues/33322)) 

### 0.24.0 (2026-03-19)

#### Features

* Upgrade dependencies for Ruby v4.0 and drop Ruby v3.1 support

### 0.23.1 (2025-10-27)

#### Documentation

* add warning about loading unvalidated credentials 

### 0.23.0 (2025-10-08)

#### Features

* add ListOperations partial success flag ([#31577](https://github.com/googleapis/google-cloud-ruby/issues/31577)) 
* add ListOperations unreachable resources 

### 0.22.0 (2025-09-11)

#### Features

* Added `ranking_expression_backed` and `rank_signals` fields related to the Custom Ranking feature ([#31003](https://github.com/googleapis/google-cloud-ruby/issues/31003)) 
* update gapic-common dependency for generated libraries to 1.2 which requires google-protobuf v4.26+ 

### 0.21.0 (2025-07-28)

#### Features

* add SessionService ([#30728](https://github.com/googleapis/google-cloud-ruby/issues/30728)) 

### 0.20.1 (2025-07-15)

#### Documentation

* Clarify documentation for cases when multiple parameters are mutually exclusive for an RPC method ([#30624](https://github.com/googleapis/google-cloud-ruby/issues/30624)) 

### 0.20.0 (2025-05-12)

#### Features

* Updated core dependencies including gapic-common 
* Updated required Ruby version to 3.1 

### 0.19.1 (2025-04-29)

#### Bug Fixes

* Fixed several issues with validating credential configs 

### 0.19.0 (2025-02-07)

### ⚠ BREAKING CHANGES

* Fixed incorrect pagination on certain REST RPC methods ([#28824](https://github.com/googleapis/google-cloud-ruby/issues/28824))

#### Bug Fixes

* Fixed incorrect pagination on certain REST RPC methods ([#28824](https://github.com/googleapis/google-cloud-ruby/issues/28824)) 

### 0.18.0 (2025-01-28)

#### Features

* Update Ruby version requirement to 3.0 
#### Documentation

* Clarify behavior of protobuf message fields that are part of mutually-exclusive sets 
* Include note about validating externally-provided credentials 

### 0.17.0 (2024-12-10)

#### Features

* Provide opt-in debug logging 

### 0.16.0 (2024-11-07)

#### Features

* Add AdvancedCompleteQuery API 
* Add BillingEstimation in data store 
* Add GroundedGenerationService API ([#27537](https://github.com/googleapis/google-cloud-ruby/issues/27537)) 
* Add lite search API to allow public website search with API key 
* Add one_box_page_size on search 
* Add Sitemap APIs to preview channel 
* Support advanced boost search 
* Support Google Workspace search 
* Support natural language understanding search 
* support query regex in control match rules 
* Support search personalization to preview channel 
#### Documentation

* deprecate asynchronous mode in answer generation 
* deprecate extractive_answers in answer generation 
* keep the API doc up-to-date with recent changes 

### 0.15.0 (2024-09-11)

#### Features

* Support for Document index status 
* Support for jail-breaking queries 
* Support for latitude/longitude inferred from the input query 
* Support for one-box search results 
* Support for search query segments 
* Support for the batch_get_documents_metadata RPC 
* Support for the gcs_source, inline_source, and error_config parameters to the purge_documents RPC 
* Support for the relevance_threshold parameter to the search RPC 
* Support for UnstructuredDocumentInfo::ChunkContent#relevance_score 

### 0.14.2 (2024-08-30)

#### Documentation

* Add field `experimental_features` to message `PythonSettings` ([#27007](https://github.com/googleapis/google-cloud-ruby/issues/27007)) 

### 0.14.1 (2024-08-08)

#### Documentation

* Formatting updates to README.md ([#26627](https://github.com/googleapis/google-cloud-ruby/issues/26627)) 

### 0.14.0 (2024-08-02)

#### Features

* Support for AnswerSkippedReason::NO_RELEVANT_CONTENT and SummarySkippedReason::NO_RELEVANT_CONTENT 
* Support for CustomTuningModel::ModelState::NO_IMPROVEMENT 
* Support for CustomTuningModel#metrics 
* Support for DataStore#language_info 
* Support for SearchResponse#natural_language_query_understanding_info 
* Support for SearchResult#struct_data 
* Support for the alloy_db_source parameter to the import_documents RPC 
* Support for the import_completion_suggestions and purge_completion_suggestions RPCs 
* Support for the language_code, region_code, natural_language_query_understanding_spec, search_as_you_type, session, and session_spec parameters to the search RPC 
* Support for the purge_user_events RPC 
* Support for the skip_default_schema_creation parameter to the create_data_store RPC 
* Support for the user_labels parameter to the answer_query RPC 
#### Documentation

* Deprecate CustomTuningModel#create_time 

### 0.13.0 (2024-07-22)

#### Features

* Support for chunked responses 
* Support for EvaluationService calls 
* Support for SampleQueryService calls 
* Support for SampleQuerySetService calls 

### 0.12.0 (2024-05-29)

#### Features

* Add control service APIs ([#25970](https://github.com/googleapis/google-cloud-ruby/issues/25970)) 
* Add custom model list API 
* Add provision project API 
* Support cancelling import operations 
* Support writing user events for blended engines 

### 0.11.0 (2024-04-19)

#### Features

* Support advanced search boosting and advanced engine model 
* Support answer generation API 
* Support data import from Cloud Spanner, BigTable, SQL and Firestore ([#25671](https://github.com/googleapis/google-cloud-ruby/issues/25671)) 
* Support standalone grounding and standalone ranking 

### 0.10.0 (2024-03-18)

#### Features

* add document processing config services ([#25354](https://github.com/googleapis/google-cloud-ruby/issues/25354)) 
* add search tuning services ([#25354](https://github.com/googleapis/google-cloud-ruby/issues/25354)) 
* allow setting schema on schema creation ([#25354](https://github.com/googleapis/google-cloud-ruby/issues/25354)) 
* support boost in multi-turn search ([#25354](https://github.com/googleapis/google-cloud-ruby/issues/25354)) 
#### Documentation

* keep the API doc up-to-date with recent changes ([#25354](https://github.com/googleapis/google-cloud-ruby/issues/25354)) 

### 0.9.0 (2024-02-26)

#### Features

* Updated minimum Ruby version to 2.7 ([#24869](https://github.com/googleapis/google-cloud-ruby/issues/24869)) 

### 0.8.0 (2024-02-10)

#### Features

* add engine support for multi-turn search and search APIs ([#24790](https://github.com/googleapis/google-cloud-ruby/issues/24790)) 
* add suggestion deny list import/purge APIs ([#24790](https://github.com/googleapis/google-cloud-ruby/issues/24790)) 
* support search summarization with citations and references ([#24790](https://github.com/googleapis/google-cloud-ruby/issues/24790)) 
#### Documentation

* keep the API doc up-to-date with recent changes ([#24790](https://github.com/googleapis/google-cloud-ruby/issues/24790)) 

### 0.7.2 (2024-02-01)

#### Bug Fixes

* Eliminated a harmless but annoying warning in the protobuf class files 

### 0.7.1 (2024-01-12)

#### Bug Fixes

* Ensure endpoints are correct for mixin clients ([#24032](https://github.com/googleapis/google-cloud-ruby/issues/24032)) 

### 0.7.0 (2024-01-11)

#### Features

* Support for universe_domain ([#23778](https://github.com/googleapis/google-cloud-ruby/issues/23778)) 

### 0.6.0 (2023-09-12)

#### Features

* Support for channel pool configuration ([#22919](https://github.com/googleapis/google-cloud-ruby/issues/22919)) 

### 0.5.0 (2023-09-07)

#### Features

* Support embedding_spec field in search request ([#22869](https://github.com/googleapis/google-cloud-ruby/issues/22869)) 
* Support Local Client ([#22869](https://github.com/googleapis/google-cloud-ruby/issues/22869)) 
* Support user_labels in converse conversations ([#22869](https://github.com/googleapis/google-cloud-ruby/issues/22869)) 

### 0.4.0 (2023-07-28)

#### Features

* add include_tail_suggestions to query 
* support conversational search service 

### 0.3.0 (2023-06-20)

#### Features

* support extractive content in search 

### 0.2.1 (2023-06-06)

#### Bug Fixes

* Don't use self-signed JWT credentials if the global configuration endpoint has been modified 
#### Documentation

* Fixed the product documentation link ([#22071](https://github.com/googleapis/google-cloud-ruby/issues/22071)) 

### 0.2.0 (2023-05-31)

#### Features

* Support for auto_generate_ids and id_field when importing documents ([#21684](https://github.com/googleapis/google-cloud-ruby/issues/21684)) 
* Uses binary protobuf definitions for better forward compatibility 
#### Bug Fixes

* Fixes to HTTP bindings 

### 0.1.0 (2023-05-23)

#### Features

* Initial generation of google-cloud-discovery_engine-v1beta
