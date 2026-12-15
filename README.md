# Harbourline Clinic Migration to Google Cloud

Migrate data such as patient documents from local clinic physical server to Google Cloud

> Guided lab with a simulated client. All patient data is fake.

## Overview

The main client is a clinic owner who is concerted about  the physical data strorage getting larger and also the clinic is very busy during morning so data trafficing is busy
so I was asked to find a way to migrate data to GCP during this circumstances.

**Core design principle:**  Have to prevent patient data leaking during migration, accomplish client's requirement such as system requirement. In cloud, permissions have to be 
properly configured following the least privilege.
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

| Identity | Can do | Cannot do |
| --- | --- | --- |
| Service account `clinic-app` (Cloud Run) | <...> | <...> |
| Database user `clinic_app` | <...> | <...> |

## Infrastructure as code

    terraform/   # dev and prod projects, VPC, subnet, SSH firewall rule, app service account
    app/         # Dockerfile (the vendor's application code is not included)

Created with `gcloud`, not yet in Terraform: <...>

## AWS to GCP mapping

| AWS | GCP | One real difference |
| --- | --- | --- |
| ECS Fargate | Cloud Run | <...> |
| ECR | Artifact Registry | <...> |
| Secrets Manager | Secret Manager | <...> |
| RDS + AWS DMS | Cloud SQL + Database Migration Service | <...> |

## Current scope and next steps

- <what works today>
- <the on-prem cron jobs: are they moved? what would they need?>
- <what you did NOT test>
