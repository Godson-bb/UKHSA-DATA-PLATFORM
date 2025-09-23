# EPIC-002: Data Processing Pipeline

## Epic Description
Implement data validation, transformation, and loading processes

## User Stories

### STORY-004: Lambda Validation Functions
**As a** Data Engineer  
**I want** automated data validation for uploaded files  
**So that** only quality data enters the system

**Acceptance Criteria:**
- [ ] Lambda path validates small files (<5 GB) using data contracts (JSON schema + rule engine)
- [ ] Glue path validates large files (>5 GB) via PySpark job
- [ ] Step Functions orchestration captures status and retries (3x backoff)
- [ ] Validation outcomes written to `system-validation-logs-{env}` and surfaced through SNS/SES
- [ ] Failed validations route to DLQ + quarantine workflow
- [ ] Terraform deployment module `lambda/validation-function` parameterised via tfvars

**Technical Requirements:**
- Python 3.11 runtime with `pandera` and regex-based PII pre-checks
- S3 Select sampling to reduce transfer costs
- Integration with Step Functions state machine and DLQ processor
- CloudWatch metrics (pass/fail, latency) and structured logging
- Notification fan-out via SNS/SES templates (`docs/email-templates/*`)

**Dependencies:** S3 buckets, IAM roles
**Effort:** 21 story points

### STORY-005: AWS Glue ETL Jobs
**As a** Data Analyst  
**I want** processed data available in queryable format  
**So that** I can create reports and dashboards

**Acceptance Criteria:**
- [ ] Glue validation job normalises metadata for large files and feeds standardisation job
- [ ] Standardisation job outputs Snappy Parquet partitioned by `ingest_date` and `region`
- [ ] Jobs registered in terraform module `glue/*` with max concurrency controls
- [ ] Catalog tables updated and available to Athena
- [ ] Schedules configured (event-driven + 02:00 cron) with success/error notifications

**Technical Requirements:**
- Glue 4.0 / Spark 3.3
- Parquet output compression (Snappy) 128–512 MB target files
- Job bookmarks + idempotent reruns
- Metrics exported to CloudWatch, alarms thresholded at 5% failure rate

**Dependencies:** Validated data in S3
**Effort:** 13 story points

### STORY-006: Step Functions Orchestration
**As a** Platform Engineer  
**I want** a state machine coordinating scan → validate → ETL → distribution  
**So that** the ingestion pipeline is observable and resilient

**Acceptance Criteria:**
- [ ] Terraform module `step-functions/state-machine` deployed per environment
- [ ] Macie → size-based branching → Glue → distribution tasks implemented with retries and catches
- [ ] SNS notifications issued for success, validation failure, and generic failure paths
- [ ] Execution metadata persisted for observability (CloudWatch + validation log references)
- [ ] Orchestrator starter Lambda available and wired to S3 event notifications

**Technical Requirements:**
- Step Functions Standard workflow with tracing enabled
- SNS integration for notifications, SQS DLQ for failures, CloudWatch logging
- Orchestrator starter Lambda to call `StartExecution` with S3 event payload
- Unit/integration tests covering success and failure branches

**Dependencies:** Lambda validation, Glue jobs, SNS topics
**Effort:** 8 story points

### STORY-007: Athena Query Setup
**As a** Business User  
**I want** to query processed data using SQL  
**So that** I can perform ad-hoc analysis

**Acceptance Criteria:**
- [ ] Athena workgroup configuration
- [ ] Query result location setup
- [ ] Performance optimization (partitioning)
- [ ] Cost controls and query limits
- [ ] Sample queries for common use cases

**Technical Requirements:**
- Dedicated S3 bucket for query results
- Workgroup with resource limits
- Partition projection for performance
- Query result encryption
- Cost allocation tags

**Dependencies:** Glue data catalog
**Effort:** 5 story points
