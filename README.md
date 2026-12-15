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
| Move a live database, source MySQL only listens on 127.0.0.1 | create a reverse ssh tunnel on port 3307 so that the return traffic can travel back automatically |
| Reach a server with no public IP | <...> |
| Keep patient data in Canada | <...> |
| Run a legacy app without changing its code | <...> |
| Keep the database password out of code and images | create a config file which contains  password and use secret manager to proect it|
| Stop outsiders from opening the web app | <...> |
| Limit damage if the app is compromised | if the client program is hacked, in the database no UPDATE and DELETE permissions are allowed|

## What broke and how I fixed it

| Symptom | Cause | Fix |
| --- | --- | --- |
| Cloud SQL import failed with HTTP 412 | <...> | <...> |
| DMS sync failed on a view / definer | local user accounts do not exist on the cloud| Create user accounts in the cloud |
| `docker push` returned connection refused | <...> | <...> |
| Web page suddenly returned 500 | <...> | <...> |

## Demo

screenshot: web app running on Cloud Run:
<img width="2000" height="1174" alt="image" src="https://github.com/user-attachments/assets/e7b041bf-7d7e-4d24-9731-9ce7123f6b7f" />


screenshot: new requisition returns 302:
<img width="2465" height="474" alt="image" src="https://github.com/user-attachments/assets/04dfc5f2-e84e-4380-b742-882c61f49259" />
<img width="2049" height="1386" alt="image" src="https://github.com/user-attachments/assets/115ebbb8-1865-4d75-8aef-6c257c1fa288" />


screenshot: DELETE command denied:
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
