# EPIC-003: Monitoring and Alerting

## Epic Description
Implement comprehensive monitoring, logging, and alerting capabilities

## User Stories

### STORY-008: CloudWatch Monitoring
**As a** Platform Administrator  
**I want** comprehensive monitoring of all platform components  
**So that** I can ensure system health and performance

**Acceptance Criteria:**
- [ ] Terraform module `cloudwatch` provisions dashboards for Lambda, Glue, DLQ depth per environment
- [ ] Alarms configured for validation failures (>5%), DLQ depth (>10), Glue failure rate (>5%)
- [ ] Metrics emitted for pass/fail counts, latency, and PII hits
- [ ] Cost anomaly detection integrated with SNS topics
- [ ] Dashboards linked in runbook

**Technical Requirements:**
- CloudWatch metric math aggregations, alarm actions to SNS
- Structured logging (JSON) to support analytical queries
- Terraform-managed budgets via AWS Budgets or Athena workgroup spend limits
- Tagging for cost allocation

**Dependencies:** All platform components
**Effort:** 8 story points

### STORY-009: Email Notification System
**As a** Data Uploader  
**I want** to receive notifications about my file processing status  
**So that** I know if my data was successfully processed or if there are issues

**Acceptance Criteria:**
- [ ] Notifications Lambda publishes success, validation failure, and PII alerts via SNS
- [ ] Email templates stored in `docs/email-templates/` and referenced in SES configuration
- [ ] DLQ processor publishes operational alerts when retries exhausted
- [ ] Weekly summary job backlog documented (optional Phase 2)
- [ ] Preference mapping documented for DA contacts

**Technical Requirements:**
- SES verified identities (`no-reply-<env>@ukhsa.gov.uk`)
- SNS topics `system-validation-events-{env}` and `system-security-events-{env}`
- Terraform-managed Lambda configuration with environment-specific recipients
- Handling for bounces/complaints via SNS subscriptions

**Dependencies:** Lambda validation functions
**Effort:** 8 story points

### STORY-010: Audit and Compliance Logging
**As a** Compliance Officer  
**I want** complete audit trails of all platform activities  
**So that** I can demonstrate compliance with data governance requirements

**Acceptance Criteria:**
- [ ] CloudTrail org trail captures management + data events for upload bucket
- [ ] Validation logs persisted to `system-validation-logs-{env}` with 400-day retention and Glacier archive
- [ ] Step Functions execution history exported for lineage traces
- [ ] Access logs available for S3, Athena, and Glue
- [ ] Retention policies documented and automated via Terraform

**Technical Requirements:**
- CloudTrail + S3 access logging configuration managed via Terraform modules
- Structured logging (JSON) across Lambda/Glue with correlation IDs
- Athena or OpenSearch queries defined for compliance audits
- Retention enforcement verified quarterly

**Dependencies:** All platform components
**Effort:** 5 story points
