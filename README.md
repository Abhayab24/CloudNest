# 🎮 CloudNest

Cloud File Sharing Platform built with the **MERN Stack** and automated with a complete **DevOps toolchain** (**Terraform**, **Docker & Docker Compose**, **Puppet**, **Nagios4**, **Jenkins**, and **GitHub**).

---

## 🚀 Project Overview

CloudNest is a cloud file sharing platform where users can:

- Register and log in with JWT authentication
- Upload files with `public` or `private` visibility
- View all public files and their own private files in a Minecraft-inspired dashboard
- Download authorized files securely
- Delete files they own

The infrastructure is provisioned on **AWS EC2 (Ubuntu 24.04 LTS)** using **Terraform**, containerized with **Docker Compose**, managed and kept running via **Puppet + systemd**, monitored with **Nagios4**, and built/deployed with **Jenkins**.

---

## ✨ Features

### 🔐 Authentication & Authorization
- User registration and login with `bcryptjs` password hashing
- Stateless JWT authentication (`Authorization` header and download query token)
- Owner-based access control for private downloads and file deletion

### 📁 File Management & Visibility
- File uploads handled via `multer` (`backend/uploads/`)
- **Public Files** → visible and downloadable by all authenticated users
- **Private Files** → visible and downloadable only by the file owner
- Dashboard displays file name, visibility, and uploader username

### 🎮 Minecraft-Inspired UI
- Retro block-style layout built with React and Tailwind CSS
- Pixel-styled controls and inventory-style file dashboard

---

## 🛠️ Tech Stack

### Frontend
- React 19 (`react`, `react-dom`)
- React Router DOM 7 (`react-router-dom`)
- Tailwind CSS 4 (`@tailwindcss/vite`)
- Vite 8 (`vite`)

### Backend
- Node.js 22 & Express 5 (`express`)
- MongoDB Atlas (`mongoose`)
- JSON Web Tokens (`jsonwebtoken`)
- Password Hashing (`bcryptjs`)
- File Uploads (`multer`)

### DevOps & Infrastructure
- **Terraform** (`>= 1.5.0`, AWS provider `~> 6.0`) — Provisions EC2 instance, key pair, and security group
- **Docker & Docker Compose** — Containerizes frontend (`:5173`) and backend (`:5000`) with persistent upload volume
- **Puppet 8** — Manages Docker, `cloudnest.service` systemd unit, Nagios4, and Apache2 configuration
- **Nagios4 & Monitoring Plugins** — Health monitoring for Frontend (`:5173`) and Backend (`:5000`) over Apache (`:80`)
- **Jenkins** — CI/CD pipeline for pulling, building, and restarting Docker containers

---

## 📂 Folder Structure

```text
CloudNest/
├── backend/
│   ├── middleware/
│   │   └── authMiddleware.js
│   ├── models/
│   │   ├── File.js
│   │   └── User.js
│   ├── .dockerignore
│   ├── dockerfile
│   ├── package.json
│   └── server.js
├── frontend/
│   ├── public/
│   ├── src/
│   │   ├── pages/
│   │   │   ├── Dashboard.jsx
│   │   │   ├── Login.jsx
│   │   │   └── Register.jsx
│   │   └── App.jsx
│   ├── .dockerignore
│   ├── .env.production
│   ├── dockerfile
│   ├── package.json
│   └── vite.config.js
├── jenkins/
│   └── JenkinsFile
├── nagios/
│   ├── cloudnest.cfg
│   └── nagios4-cgi.conf
├── puppet/
│   └── manifests/
│       └── cloudnest.pp
├── terraform/
│   ├── main.tf
│   ├── outputs.tf
│   ├── terraform.tf
│   └── variables.tf
├── docker-compose.yml
├── README.md
└── REPORT.md
```

---

## 🔌 Backend API Endpoints

| Method | Endpoint | Auth | Description |
| :--- | :--- | :--- | :--- |
| `POST` | `/register` | Public | Register a new user (`username`, `email`, `password`) |
| `POST` | `/login` | Public | Authenticate user and return JWT + user object |
| `POST` | `/upload` | JWT Header | Upload a file (`file`, `visibility`: `public` \| `private`) |
| `GET` | `/files` | JWT Header | List all `public` files and the user's `private` files |
| `GET` | `/download/:filename?token=...` | JWT Query | Download a file if public or owned by the requester |
| `DELETE` | `/delete/:filename` | JWT Header | Delete a file from disk and MongoDB (owner only) |

---

## ⚙️ Environment Variables

Create `backend/.env` before starting the backend or Docker Compose:

```env
MONGO_URI=your_mongodb_connection_string
JWT_SECRET=your_secret_key
PORT=5000
```

Frontend production API URL is configured in [frontend/.env.production](frontend/.env.production) and [docker-compose.yml](docker-compose.yml):

```env
VITE_API_URL=http://13.232.39.108:5000
```

---

## 🐳 Docker Setup

Build and start containers in the background:

```bash
docker compose up -d --build
```

Check running containers:

```bash
docker compose ps
```

Stop containers:

```bash
docker compose down
```

---

## ☁️ Terraform Infrastructure Setup

Provisions an AWS EC2 `t3.micro` Ubuntu 24.04 LTS instance in `ap-south-1` with ports `22`, `80`, `443`, `5000`, and `5173` open:

```bash
cd terraform
terraform init
terraform plan
terraform apply
terraform output
```

> **Note:** [terraform/main.tf](terraform/main.tf) includes `lifecycle { ignore_changes = [ami] }` so future `terraform apply` runs do not replace the running EC2 instance when newer Ubuntu AMIs are published.

---

## 🤖 Puppet Configuration Management

[puppet/manifests/cloudnest.pp](puppet/manifests/cloudnest.pp) configures the EC2 host:

- Installs and enables `docker.io` and `docker-compose-v2`
- Creates `/etc/systemd/system/cloudnest.service` to start/stop `docker compose` automatically on boot
- Installs `nagios4` and `monitoring-plugins`
- Deploys [nagios/cloudnest.cfg](nagios/cloudnest.cfg) to `/etc/nagios4/conf.d/cloudnest.cfg`
- Deploys [nagios/nagios4-cgi.conf](nagios/nagios4-cgi.conf) to `/etc/apache2/conf-available/nagios4-cgi.conf`
- Ensures `apache2` and `nagios4` services stay running and enabled

Apply on the EC2 server:

```bash
sudo /opt/puppetlabs/bin/puppet apply /home/ubuntu/CloudNest/puppet/manifests/cloudnest.pp
```

---

## 📊 Nagios4 Monitoring

Nagios4 runs behind Apache2 on port `80` and monitors:

- **CloudNest Frontend:** `check_http!-p 5173`
- **CloudNest Backend:** `check_tcp!5000`

Dashboard URL on EC2:

```text
http://13.232.39.108/nagios4/
```

*(External commands via `cmd.cgi` remain protected with Digest authentication `Require valid-user`.)*

---

## 🔄 Jenkins CI/CD Pipeline

The pipeline in [jenkins/JenkinsFile](jenkins/JenkinsFile) automates:

1. **Clone Repository** (`main` branch from GitHub)
2. **Stop Old Containers** (`docker compose down`)
3. **Build Containers** (`docker compose build --no-cache`)
4. **Run Containers** (`docker compose up -d`)

---

## 🌐 Application URLs

- **EC2 Frontend:** `http://13.232.39.108:5173`
- **EC2 Backend:** `http://13.232.39.108:5000`
- **EC2 Nagios4 Dashboard:** `http://13.232.39.108/nagios4/`
- **Local Frontend:** `http://localhost:5173`
- **Local Backend:** `http://localhost:5000`
- **Netlify Frontend:** `https://cloudnest1.netlify.app/`

---

## 👨‍💻 Author

**Kumar Abhay Partap Singh**
