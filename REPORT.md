# CloudNest — Project & DevOps Deployment Report

**Project Name:** CloudNest (Cloud File Sharing Platform)  
**Author:** Kumar Abhay Partap Singh  
**Repository:** `https://github.com/Abhayab24/CloudNest.git`  
**Cloud Environment:** AWS EC2 (`ap-south-1`, Ubuntu 24.04 LTS, `t3.micro`)  
**Date:** December 1, 2026  

---

## 1. Executive Summary

CloudNest is a full-stack cloud file sharing web application built on the **MERN stack** (MongoDB Atlas, Express.js, React, Node.js) with a retro Minecraft-inspired interface. Beyond application functionality (user authentication, file upload/download/deletion, and public/private visibility controls), the project demonstrates end-to-end **Infrastructure as Code (IaC)**, **containerization**, **configuration management**, **continuous integration/deployment**, and **service monitoring** on AWS EC2.

---

## 2. Objectives

1. Build a secure multi-user file sharing platform with JWT authentication and role/ownership enforcement.
2. Containerize both frontend and backend services for consistent execution across local and cloud environments.
3. Provision AWS infrastructure reproducibly using Terraform.
4. Automate host setup, container startup on boot, and monitoring configuration using Puppet and systemd.
5. Monitor application uptime continuously using Nagios4 and Apache2.
6. Automate container builds and deployments using Jenkins.

---

## 3. System Architecture

```mermaid
flowchart LR
    User["User Browser / SSH Client"] -->|"Port 5173 (HTTP)"| Frontend["cloudnest-frontend (React + Vite)"]
    User -->|"Port 5000 (HTTP)"| Backend["cloudnest-backend (Express + Multer)"]
    User -->|"Port 80 (HTTP)"| Apache["Apache2 + Nagios4 (/nagios4)"]
    Frontend -->|"VITE_API_URL"| Backend
    Backend -->|"Mongoose"| MongoDB["MongoDB Atlas"]
    Backend -->|"Volume Mount"| Uploads["./backend/uploads"]
    Apache -->|"check_http :5173"| Frontend
    Apache -->|"check_tcp :5000"| Backend
```

### Infrastructure & Control Plane
- **AWS Provisioning:** Terraform (`terraform/main.tf`) provisions an Ubuntu 24.04 LTS EC2 instance (`i-02fd8321a1d8dc4f7`), SSH key pair (`cloudnest-terraform-key`), and security group (`sg-0e7d334c8ca84a915`).
- **Container Orchestration:** Docker Compose (`docker-compose.yml`) runs `cloudnest-backend` (`node:22`) and `cloudnest-frontend` (`node:22`) with `restart: unless-stopped`.
- **Host Automation:** Puppet 8 (`puppet/manifests/cloudnest.pp`) installs Docker, configures `cloudnest.service` in systemd, installs Nagios4 + `monitoring-plugins`, and deploys Nagios4 service checks and Apache CGI configuration.

---

## 4. Application Implementation

### 4.1 Backend (`backend/`)
- **Framework & Middleware:** Express 5 (`backend/server.js`) with CORS enabled, JSON body parsing, `dotenv` configuration, and `multer` disk storage writing uploaded files to `backend/uploads/` with timestamp-prefixed filenames.
- **Data Models:**
  - `User` (`backend/models/User.js`): `username`, unique `email`, and `bcryptjs`-hashed `password`.
  - `File` (`backend/models/File.js`): `fileName`, `owner` (`ObjectId` referencing `User`), `uploadedBy`, `visibility` (`public` or `private`, default `private`), and Mongoose `timestamps`.
- **Authentication & Authorization (`backend/middleware/authMiddleware.js`):**
  - Verifies JWT passed in the `Authorization` header (or `req.query.token` for `/download/:filename`).
  - Enforces ownership on `DELETE /delete/:filename` and restricts `private` file downloads to the owning user (`403 Access denied`).

### 4.2 Frontend (`frontend/`)
- **Routing (`frontend/src/App.jsx`):** Uses `react-router-dom` with routes `/` (Login), `/login`, `/register`, and token-gated `/dashboard`.
- **Pages:** `Login.jsx`, `Register.jsx`, and `Dashboard.jsx`, styled with Tailwind CSS (`@tailwindcss/vite`).
- **API Integration:** Configured via `VITE_API_URL` (`http://13.232.39.108:5000`) in `frontend/.env.production` and `docker-compose.yml`.

---

## 5. DevOps & Infrastructure Implementation

### 5.1 Terraform (`terraform/`)
- `terraform.tf`: Requires Terraform `>= 1.5.0` and `hashicorp/aws ~> 6.0` in region `ap-south-1`.
- `main.tf`:
  - Queries default VPC, default subnets, and latest Ubuntu 24.04 LTS (`ubuntu-noble-24.04-amd64-server-*`) AMI.
  - Creates `aws_key_pair.cloudnest` from `~/.ssh/cloudnest-ec2.pub`.
  - Configures `aws_security_group.cloudnest` (`sg-0e7d334c8ca84a915`) allowing TCP ingress on ports `22` (`var.ssh_allowed_cidr`, default `0.0.0.0/0`), `80`, `443`, `5000`, and `5173`.
  - Launches `t3.micro` instance with a 12 GB `gp3` root volume and `lifecycle { ignore_changes = [ami] }` to prevent accidental instance replacement on newer AMI releases.
- `outputs.tf`: Outputs `instance_id`, `public_ip`, `public_dns`, and `ssh_command`.

### 5.2 Docker & Docker Compose (`docker-compose.yml`, `backend/dockerfile`, `frontend/dockerfile`)
- Both services build from `node:22` images using `.dockerignore` to exclude `node_modules` and local artifacts.
- `cloudnest-backend`: Exposes port `5000`, loads environment variables from `./backend/.env`, mounts `./backend/uploads:/app/uploads`, and sets `restart: unless-stopped`.
- `cloudnest-frontend`: Exposes port `5173`, injects `VITE_API_URL=http://13.232.39.108:5000`, depends on `backend`, and runs `npm run dev -- --host`.

### 5.3 Puppet Configuration Management (`puppet/manifests/cloudnest.pp`)
Manages host-level idempotency across two layers:
1. **Docker & Application Service:**
   - Installs `docker.io` and `docker-compose-v2`, ensures `docker` service is running/enabled.
   - Provisions `/etc/systemd/system/cloudnest.service` (`ExecStart=/usr/bin/docker compose up -d`, `ExecStop=/usr/bin/docker compose down` in `/home/ubuntu/CloudNest`), triggers `systemctl daemon-reload`, and enables/starts `cloudnest`.
2. **Nagios4 & Apache2 Monitoring:**
   - Installs `nagios4` and `monitoring-plugins`.
   - Syncs `/etc/nagios4/conf.d/cloudnest.cfg` from `nagios/cloudnest.cfg` and reloads `nagios4`.
   - Syncs `/etc/apache2/conf-available/nagios4-cgi.conf` from `nagios/nagios4-cgi.conf` and reloads `apache2`.

### 5.4 Nagios4 Monitoring (`nagios/`)
- `nagios/cloudnest.cfg`: Defines service checks on `localhost`:
  - **CloudNest Frontend:** `check_http!-p 5173`
  - **CloudNest Backend:** `check_tcp!5000`
- `nagios/nagios4-cgi.conf`: Grants read access (`Require all granted`) to `/nagios4` across networks while restricting `cmd.cgi` with Apache Digest authentication (`Require valid-user`).

### 5.5 Jenkins CI/CD (`jenkins/JenkinsFile`)
Declarative pipeline executing:
1. `Clone Repository` (`main` branch)
2. `Stop Old Containers` (`docker compose down`)
3. `Build Containers` (`docker compose build --no-cache`)
4. `Run Containers` (`docker compose up -d`)

---

## 6. Verification & Observed Results

| Component | Verification Method | Result |
| :--- | :--- | :--- |
| **Terraform** | `terraform apply -auto-approve` | Applied cleanly (`0 added, 1 changed, 0 destroyed` on `sg-0e7d334c8ca84a915`) |
| **Network & SSH** | `Test-NetConnection 13.232.39.108` (`22`, `5000`, `5173`) & `ssh` | All ports reachable (`True`); SSH login succeeded |
| **Docker Compose** | `docker compose ps` on EC2 | `cloudnest-backend` (`:5000`) and `cloudnest-frontend` (`:5173`) running |
| **Puppet** | `puppet apply /home/ubuntu/CloudNest/puppet/manifests/cloudnest.pp` | Catalog compiled (`0.50s`) and applied (`0.99s`) with zero errors |
| **Apache & Nagios4** | `apache2ctl -t` & `curl -sI http://13.232.39.108/nagios4/` | `Syntax OK`; returned `HTTP/1.1 200 OK` |

---

## 7. Challenges Encountered & Resolutions

1. **Repeated SSH & App Port Timeouts on Dynamic Client IPs**
   - *Cause:* `aws_security_group.cloudnest` previously allowed ports `22`, `5000`, and `5173` only from single `/32` IPs (`117.251.86.146/32`, `47.15.164.78/32`, `210.89.61.42/32`). Whenever the client switched Wi-Fi/hotspots, connections timed out.
   - *Resolution:* Updated `terraform/variables.tf` (`ssh_allowed_cidr = "0.0.0.0/0"`) and `terraform/main.tf` (added `5000` and `5173` on `0.0.0.0/0`, plus `lifecycle { ignore_changes = [ami] }`), then applied via Terraform.

2. **Nagios4 Web UI Returning `403 Forbidden`**
   - *Cause:* `/etc/apache2/conf-available/nagios4-cgi.conf` restricted access to private subnets and a stale `/32` client IP (`128.185.168.204/32`), blocking `128.185.168.211`.
   - *Resolution:* Created `nagios/nagios4-cgi.conf` with `Require all granted` for dashboard viewing and `Require valid-user` on `cmd.cgi`, and added it to `puppet/manifests/cloudnest.pp` so Apache reloads automatically.

3. **Configuration Drift Between EC2 and GitHub**
   - *Cause:* `docker-compose.yml`, Puppet manifests, and Nagios configs were edited directly on EC2 without GitHub push credentials configured on the server.
   - *Resolution:* Synced all EC2 configuration files into version control, pushed to `origin/main`, and fast-forwarded the EC2 checkout to match GitHub.

---

## 8. Limitations & Future Improvements

- **Static Server IP:** EC2 currently uses a standard dynamic public IPv4 (`13.232.39.108`), which changes if the instance is stopped and started; attaching an AWS Elastic IP (`aws_eip`) and custom domain would keep URLs fixed.
- **HTTPS / Reverse Proxy:** Putting Nginx or an Application Load Balancer with TLS (Let's Encrypt / ACM) in front of ports `5173`, `5000`, and `/nagios4` would encrypt all traffic.
- **Cloud Object Storage:** Migrating `backend/uploads/` from local container-bound disk storage to AWS S3 would allow stateless scaling and durability.
- **Nagios Authentication:** Enabling `use_authentication=1` in `/etc/nagios4/cgi.cfg` and populating `/etc/nagios4/htdigest.users` would require login for dashboard viewing in addition to `cmd.cgi`.
- **Linux Jenkins Compatibility:** [jenkins/JenkinsFile](jenkins/JenkinsFile) currently uses `bat` steps for a Windows Jenkins agent; switching to `sh` (or parameterized steps) is needed to run directly on a Linux Jenkins node.

---

## 9. Conclusion

CloudNest successfully integrates a working MERN file-sharing application with automated cloud provisioning (Terraform), containerization (Docker Compose), host and monitoring configuration management (Puppet + systemd), health monitoring (Nagios4), and CI/CD scripting (Jenkins). All infrastructure and configuration files are now version-controlled in GitHub and synchronized across both the local workspace and the live AWS EC2 server.
