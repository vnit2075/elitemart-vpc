# EliteMart VPC Deployment Guide (No Docker / No Kubernetes)

This project contains the complete codebase and Infrastructure as Code (IaC) configuration to deploy the **EliteMart** Premium E-Commerce Application on AWS using secure VPC subnets:
- **Application Server (EC2)**: Deployed in a **Public Subnet** to accept public traffic on ports `80` (HTTP) and `8080`.
- **Database (RDS MySQL)**: Deployed in a **Private Subnet** to ensure database isolation. It only accepts traffic from the Application Server on port `3306`.
- **CI/CD Pipeline**: Managed by **Jenkins** to pull code, build the Java JAR, copy it to the application server via SSH, and restart the application service.

---

## Architecture Overview

```mermaid
graph TD
    subgraph AWS Cloud [AWS Cloud]
        subgraph VPC [VPC - 10.0.0.0/16]
            subgraph PublicSubnet [Public Subnet - 10.0.1.0/24]
                EC2[EC2 App Server: EliteMart]
            end
            
            subgraph PrivateSubnets [Private Subnets - 10.0.2.0/24 & 10.0.3.0/24]
                RDS[(RDS MySQL Database)]
            end
        end
        IGW[Internet Gateway]
    end

    Internet((Public Users)) --> IGW
    IGW --> EC2
    EC2 -->|Port 3306| RDS
    Jenkins[Jenkins CI/CD] -->|Port 22 SSH / SCP| EC2
```

### Security Configurations
- **Application Security Group (`elitemart-app-sg`)**:
  - Inbound: Port `80` (HTTP) & `8080` (Tomcat) from `0.0.0.0/0` (public access).
  - Inbound: Port `22` (SSH) from `0.0.0.0/0` (should be restricted in production).
  - Outbound: All traffic.
- **Database Security Group (`elitemart-db-sg`)**:
  - Inbound: Port `3306` (MySQL) **only** from the Application Security Group.
  - Outbound: All traffic.

---

## Folder Structure

```text
.
├── pom.xml                 # Maven build configuration
├── src/                    # Spring Boot application source code
├── Jenkinsfile             # Jenkins Pipeline for build and SSH deployment
├── terraform/              # Infrastructure-as-code configurations
│   ├── providers.tf        # AWS provider settings
│   ├── variables.tf        # Variable definitions (CIDRs, credentials)
│   ├── main.tf             # VPC, subnets, EC2, RDS, Security Groups
│   └── outputs.tf          # Public IP and DB addresses
└── scripts/                # Configuration and setup scripts
    ├── setup-app-server.sh # EC2 User Data script to install Java 17 and systemd
    └── elitemart.service   # systemd unit template for EliteMart
```

---

## Setup & Deployment Instructions

### Prerequisites
1. **AWS CLI** installed and configured with appropriate permissions.
2. **Terraform CLI** installed.
3. **Jenkins Server** set up with:
   - Java 17 (OpenJDK) and Maven installed.
   - Git installed.
   - **SSH Agent Plugin** installed.

---

### Step 1: Provision AWS Infrastructure (Terraform)

1. Open your terminal and navigate to the `terraform/` directory:
   ```bash
   cd terraform
   ```
2. Initialize Terraform:
   ```bash
   terraform init
   ```
3. Generate a plan and apply the configuration. Ensure you specify your pre-existing AWS EC2 Key Pair name for SSH access:
   ```bash
   terraform apply -var="key_name=YOUR_SSH_KEY_NAME"
   ```
4. Once completed, note down the outputs displayed in the terminal:
   - `app_server_public_ip` (e.g. `54.210.82.11`)
   - `database_address` (e.g. `elitemart-mysql.c123456789.us-east-1.rds.amazonaws.com`)

---

### Step 2: Configure Jenkins Credentials

1. Go to your Jenkins Dashboard.
2. Navigate to **Manage Jenkins** -> **Credentials** -> **System** -> **Global credentials (unrestricted)**.
3. Click **Add Credentials**:
   - **Kind**: SSH Username with private key.
   - **Scope**: Global.
   - **ID**: `elitemart-ssh-key` (Must match the variable in `Jenkinsfile`).
   - **Username**: `ubuntu` (Default for AWS Ubuntu instance).
   - **Private Key**: Paste the contents of your SSH private key (`.pem` file) matching the key pair name used in Terraform.
4. Save credentials.

---

### Step 3: Update `Jenkinsfile` Configuration

Edit the `Jenkinsfile` at the root of the project to match your infrastructure outputs from Step 1:

```groovy
    environment {
        SSH_CREDENTIAL_ID = 'elitemart-ssh-key'
        APP_SERVER_IP     = 'PASTE_YOUR_app_server_public_ip_HERE'
        SSH_USER          = 'ubuntu'
        DEPLOY_PATH       = '/opt/elitemart'
        DB_HOST           = 'PASTE_YOUR_database_address_HERE'
        DB_NAME           = 'elitemart_db'
        DB_USER           = 'elitemart'
        DB_PASS           = 'elitemart123'
    }
```

Commit this change to your repository.

---

### Step 4: Push to GitHub & Trigger Jenkins Build

1. Initialize git in the root folder (if not already done):
   ```bash
   git init
   ```
2. Add your GitHub remote:
   ```bash
   git remote add origin https://github.com/YOUR_USERNAME/YOUR_REPOSITORY.git
   ```
3. Commit and push the code:
   ```bash
   git add .
   git commit -m "Initialize EliteMart VPC architecture and Jenkins CD"
   git branch -M main
   git push -u origin main
   ```
4. Create a new **Pipeline** project in Jenkins:
   - Under **Build Triggers**, select **GitHub hook trigger for GITScm polling** (requires setting up a webhook on GitHub pointing to `http://<your-jenkins-ip>:8080/github-webhook/`).
   - Under **Pipeline**, set **Definition** to `Pipeline script from SCM`.
   - Choose **Git** as SCM, paste your repository URL, and specify credentials if private.
   - Set **Script Path** to `Jenkinsfile`.
5. Run the pipeline! Once completed, you will be able to access the application at `http://<app_server_public_ip>:8080`.
