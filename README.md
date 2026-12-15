# Harbourline Clinic Migration to Google Cloud

Migrated a legacy clinic application and MySQL database from a simulated on-premises environment to Google Cloud, using Database Migration Service (DMS), Cloud SQL, and Cloud Run to support secure data migration, continuous replication, and application modernization.

> Guided cloud migration lab with a simulated healthcare client. All patient and clinical records are synthetic.

## Overview

Harbourline Clinic is a simulated healthcare organization facing increasing data storage demands and heavy system usage during peak clinic hours. The existing on-premises infrastructure presents challenges in scalability, availability, and ongoing maintenance.

The project focused on migrating the clinic's MySQL database and legacy Flask application to Google Cloud while minimizing disruption to daily operations. I used Database Migration Service (DMS) for continuous data replication and cutover, Cloud SQL for managed database hosting, and Cloud Run to deploy the existing application without modifying its source code.

The infrastructure was built using Terraform, with additional security controls implemented through IAM, private networking, and Secret Manager. The migration exercise included validating 60,224 requisition records at the cutover checkpoint and testing restricted access to both the application and database.

Core design principle: Prioritize data security, integrity, and operational continuity throughout the migration by keeping database traffic on controlled network paths, enforcing least-privilege access, protecting credentials, and minimizing service disruption during the transition to Google Cloud.
## Architecture

~~~mermaid
flowchart LR
    U["Clinic staff"] -->|"authenticated request (IAM)"| CR["Cloud Run: clinic-tracker"]
    S["Secret Manager: config.ini"] --> CR
    CB["Cloud Build"] --> AR["Artifact Registry"] --> CR
    subgraph VPC["GCP dev VPC (Toronto)"]
        DB[("Cloud SQL for MySQL 8.4, private IP")]
        RL["hl-relay VM"]
    end
    subgraph HQ["Simulated on-prem"]
        OLD["Flask app + MySQL on 127.0.0.1"]
    end
    CR -->|"Direct VPC egress"| DB
    OLD -.->|"reverse SSH tunnel (migration only)"| RL
    DB -.->|"DMS replication through the tunnel (migration only)"| RL
~~~

## Engineering problems solved

| Challenge | What I did |
| --- | --- |
| Move a live database, source MySQL only listens on 127.0.0.1 | Configured a reverse SSH tunnel using port 3307 to provide a secure connection path for Database Migration Service (DMS), enabling data migration and continuous replication without exposing MySQL port 3306 publicly. |
| Reach a server with no public IP | Used Google Cloud Identity-Aware Proxy (IAP) TCP forwarding to securely connect to the on-premises simulation server and hl-relay VM over SSH without assigning public IP addresses.|
| Keep patient data in Canada | Deployed regional resources, including Cloud SQL and Cloud Run, in the Toronto region (northamerica-northeast2) and configured regional Secret Manager storage. |
| Run a legacy app without changing its code | Containerized the existing Flask application with Docker, built the image using Cloud Build, stored it in Artifact Registry, and deployed it to Cloud Run while preserving the application's original configuration path. |
| Keep the database password out of code and images | Stored the database configuration in Google Cloud Secret Manager and mounted it into Cloud Run at /opt/clinic/config.ini, keeping credentials out of the application source code and container image.|
| Stop outsiders from opening the web app | Disabled unauthenticated Cloud Run access and granted roles/run.invoker to an authorized service account. Verified that direct requests without valid authentication were denied with HTTP 403. |
| Limit damage if the app is compromised | Applied the principle of least privilege by granting the clinic_app MySQL user only SELECT and INSERT permissions. Verified that an attempted DELETE operation was rejected by the database.|

## What broke and how I fixed it

| Symptom | Cause | Fix |
| --- | --- | --- |
| Cloud SQL import failed with HTTP 412 | The Cloud SQL service account lacked permission to read the database export file from the Cloud Storage bucket.| Granted the Cloud SQL service account the Storage Object Viewer role on the required bucket, then retried the import successfully. |
| DMS sync failed on a view / definer | A database view referenced a MySQL account that was not available in the destination Cloud SQL instance.| Reviewed the view's DEFINER dependency and addressed the missing account or definition before validating the migrated view. |
| `docker push` returned connection refused | The local Docker client could not establish a successful connection to the registry endpoint during the image upload.| Switched to Google Cloud Build to build and publish the container image directly to Artifact Registry, avoiding the failed local push path. |
| Web page suddenly returned 500 | The application could not connect to its database because the Cloud SQL instance was stopped during a troubleshooting exercise. | Investigated Cloud Run logs to identify the database connection failure and confirmed that database availability was required for the application to function. |

## Demo

web app running on Cloud Run:
<img width="2000" height="1174" alt="image" src="https://github.com/user-attachments/assets/e7b041bf-7d7e-4d24-9731-9ce7123f6b7f" />


new requisition returns 302:
<img width="2465" height="474" alt="image" src="https://github.com/user-attachments/assets/04dfc5f2-e84e-4380-b742-882c61f49259" />
<img width="2049" height="1386" alt="image" src="https://github.com/user-attachments/assets/115ebbb8-1865-4d75-8aef-6c257c1fa288" />


DELETE command denied:
<img width="2464" height="502" alt="image" src="https://github.com/user-attachments/assets/92e8a0b1-6257-4b7e-bc60-ede7dbf7929a" />

direct URL returns Forbidden:
<img width="1760" height="334" alt="image" src="https://github.com/user-attachments/assets/4b29b466-15b1-4199-a9b3-784f8e2424b0" />


Cutover check: 60,224 requisitions on both the source and Cloud SQL.

## Security

The project applies the principle of least privilege at both the cloud infrastructure and database levels. Google Cloud IAM controls service identities and access to cloud resources, while MySQL permissions restrict the operations the application can perform on clinical data.

| Identity | Can do | Cannot do |
| --- | --- | --- |
| Service account `clinic-app` (Cloud Run) | Run the Cloud Run application under a dedicated service identity and access the authorized clinic-config secret through Secret Manager. | Does not receive broad Secret Manager administrative permissions or database root privileges through the documented configuration. |
| Database user `clinic_app` | Connect to the clinic database from the configured application subnet and execute SELECT and INSERT operations. | Cannot execute UPDATE or DELETE operations or perform database administration under its granted privileges. |

Security controls implemented and tested:

Cloud Run authentication: Unauthenticated requests to the application endpoint were rejected with HTTP 403.

IAM authorization: Granted roles/run.invoker to the authorized relay VM service account instead of allowing public access.

Credential protection: Stored the database configuration in Secret Manager and mounted it into Cloud Run at /opt/clinic/config.ini.

Database least privilege: Restricted clinic_app to SELECT and INSERT. A test DELETE statement returned MySQL error 1142 (permission denied).

Private database networking: Configured Cloud SQL with a private IP and allowed application connectivity through the VPC.

These controls reduce the application's attack surface but do not establish full production security or regulatory compliance.

## Infrastructure as code

Terraform was used to provision the foundational Google Cloud infrastructure for the development and production environments, including GCP projects, VPC networks, subnets, firewall rules, and application service accounts.

Repository structure:

terraform/   # Terraform configurations for GCP projects,
             # networking, firewall rules, and service accounts

app/         # Dockerfile for containerizing the legacy Flask application
             # Vendor-owned app.py is excluded from this repository

Resources configured outside Terraform using gcloud or the Google Cloud Console:

Cloud SQL for MySQL: Managed database hosting with private IP connectivity.

Database Migration Service (DMS): Continuous data replication and database cutover.

Compute Engine: Relay VM for secure migration connectivity.

Cloud Storage: Temporary storage for database export and import.

Cloud Build & Artifact Registry: Container image building and storage.

Cloud Run: Deployment of the containerized Flask application.

Secret Manager: Secure storage of database credentials.

IAM: Service permissions for Cloud Run access and secret retrieval.

Future improvement: Extend Terraform coverage to the remaining cloud resources to improve deployment consistency, reduce manual configuration, and manage infrastructure changes through version-controlled code.

## AWS to GCP mapping

| AWS | GCP | One real difference |
| --- | --- | --- |
| ECS Fargate | Cloud Run | Both support containerized applications without managing servers. Cloud Run provides request-driven scaling, including scaling to zero, while ECS on Fargate runs containers as ECS tasks or services with separately configured scaling. |
| ECR | Artifact Registry | Both store container images. Artifact Registry also supports additional package formats, such as Python and Maven packages, through its repository types. |
| Secrets Manager | Secret Manager | Both protect sensitive configuration values. In this project, Google Cloud Secret Manager provides the database configuration as a mounted file at the path expected by the legacy application. |
| RDS + AWS DMS | Cloud SQL + Database Migration Service | Both provide managed relational databases and migration capabilities. This GCP project used a private-IP Cloud SQL instance and DMS continuous replication through a reverse SSH tunnel before cutover. |

## Current scope and next steps

**Completed in the Guided Lab**

Provisioned separate development and production GCP foundations using Terraform.

Migrated a simulated on-premises MySQL database to Cloud SQL using an initial export/import trial followed by DMS continuous replication and cutover.

Validated a 60,224-record migration checkpoint and verified that a new test requisition replicated through Change Data Capture (CDC).

Containerized the legacy Flask application without modifying the vendor-owned application source code.

Built and stored the container image using Cloud Build and Artifact Registry.

Deployed the application to Cloud Run with private database connectivity.

Integrated Secret Manager to protect database credentials.

Verified that unauthenticated Cloud Run access and unauthorized database DELETE operations were rejected.

Investigated application failures using Cloud Run logs and database availability checks.

**Known Limitations**

Scheduled jobs: The original on-premises application service was disabled after migration. However, the migration did not establish cloud replacements for all on-premises cron jobs. These scheduled tasks still need to be inventoried, reviewed, and migrated separately if required.

Production readiness: This is a guided lab using synthetic healthcare records, not a production-certified clinical system.

Infrastructure coverage: Some GCP resources were created manually with gcloud and are not yet managed by Terraform.

Disaster recovery: Production backup restoration, automated recovery, and disaster recovery procedures have not been fully validated.

Security validation: Additional testing, monitoring, access reviews, and regulatory assessment would be required before handling real patient information.

**Next Steps:**

Migrate scheduled workloads: Review the existing on-premises cron jobs and evaluate Cloud Scheduler with Cloud Run Jobs or another suitable managed execution service.

Expand Terraform coverage: Import or recreate manually configured resources under version-controlled Terraform and establish a controlled deployment workflow.

Improve observability: Add Cloud Monitoring alerts for Cloud Run failures, database connectivity, and application health.

Strengthen reliability: Test Cloud SQL backups and restoration procedures and evaluate high-availability requirements.

Complete production security reviews: Review IAM permissions, service identities, network exposure, audit logs, and applicable healthcare data protection requirements.

Automate deployments: Establish a CI/CD pipeline for building, testing, and deploying container images with controlled approvals.
