# PII Remediation Email Template

Subject: Action Required – PII detected in ${dataset} upload on ${date}

Dear ${contact_name},

Our automated checks identified personal or sensitive data in the file `${object_key}` uploaded on ${date}. In line with our data sharing agreement, the file has been quarantined and will be deleted after 30 days.

Please review the attached Macie findings summary and remove all personal identifiers before attempting another upload. If you believe this is a false positive, reply with supporting evidence and we will investigate.

Key details:
- Dataset: ${dataset}
- Execution ID: ${execution_id}
- Findings: ${findings_summary}
- Next steps: cleanse source data, re-run validation locally if possible, then re-upload

Support contacts:
- Platform Operations: platform-ops@example.com
- Data Contracts: data-contracts@example.com

Kind regards,
UKHSA Data Platform Team
