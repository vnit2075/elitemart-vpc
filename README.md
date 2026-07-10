# EliteMart VPC Deployment Guide (Manual AWS Setup - No Docker / No Kubernetes)

This project contains the complete codebase, Jenkins configuration, and VM initialization scripts to host the **EliteMart** Premium E-Commerce Application on AWS using secure VPC subnets:
- **Application Server (EC2)**: Deployed in a **Public Subnet** to accept public traffic on port `80` (HTTP) and `8080`.
- **Database Server (EC2)**: Deployed in a **Private Subnet** to ensure database isolation. It runs MySQL and accepts traffic *only* from the Application Server on port `3306`.
- **CI/CD Pipeline**: Managed by **Jenkins** to pull code, build the Java JAR, copy it to the application server via SSH, and restart the application service.

---

## Architecture Overview

```mermaid
graph TD
    subgraph AWS Cloud [AWS Cloud]
        subgraph VPC [VPC - 10.0.0.0/16]
            subgraph PublicSubnet [Public Subnet - 10.0.1.0/24]
                EC2_App[EC2 App Server: EliteMart]
            end
            
            subgraph PrivateSubnet [Private Subnet - 10.0.2.0/24]
                EC2_DB[EC2 DB Server: MySQL]
            end
        end
        IGW[Internet Gateway]
    end

    Internet((Public Users)) --> IGW
    IGW --> EC2_App
    EC2_App -->|Port 3306| EC2_DB
    Jenkins[Jenkins CI/CD] -->|Port 22 SSH / SCP| EC2_App
```

---

## Folder Structure

```text
.
├── pom.xml                 # Maven build configuration
├── src/                    # Spring Boot application source code
├── Jenkinsfile             # Jenkins Pipeline for build and SSH deployment
├── admincredentials        # Credentials to log in to application admin panel
└── scripts/                # Configuration and setup scripts
    ├── setup-app-server.sh # EC2 User Data script to install Java 17 and systemd
    ├── setup-db-server.sh  # EC2 User Data script to install & configure MySQL Server
    └── elitemart.service   # systemd unit template for EliteMart
```

---

## Step-by-Step Setup & Deployment Instructions

### Prerequisites
1. An active **AWS Account**.
2. A **Jenkins Server** set up with:
   - Java 17 (OpenJDK) and Maven installed.
   - Git installed.
   - **SSH Agent Plugin** installed.
3. A **GitHub Repository** to push this project.

---

### Step 1: Create AWS Network Infrastructure (VPC & Subnets)

1. Open the **AWS Console** and navigate to the **VPC Dashboard**.
2. Click **Create VPC**:
   - Select **VPC only**.
   - **Name tag**: `elitemart-vpc`
   - **IPv4 CIDR block**: `10.0.0.0/16`
   - Click **Create VPC**.
3. Create an **Internet Gateway**:
   - Go to **Internet Gateways** and click **Create internet gateway**.
   - Name it `elitemart-igw`.
   - Select the newly created gateway, click **Actions** -> **Attach to VPC**, and select `elitemart-vpc`.
4. Create **Subnets**:
   - Go to **Subnets** and click **Create subnet** (Select `elitemart-vpc`).
   - **Subnet 1 (Public)**: Name = `elitemart-public-subnet`, AZ = `us-east-1a`, CIDR = `10.0.1.0/24`.
   - **Subnet 2 (Private)**: Name = `elitemart-private-subnet`, AZ = `us-east-1a`, CIDR = `10.0.2.0/24`.
5. Enable Auto-Assign Public IP for Public Subnet:
   - Select `elitemart-public-subnet`, click **Actions** -> **Edit subnet settings**, check **Enable auto-assign public IPv4 address**, and click **Save**.
6. Configure Route Tables:
   - Go to **Route Tables** and select the route table associated with `elitemart-vpc`.
   - Rename it to `elitemart-public-rt`.
   - Under the **Routes** tab, click **Edit routes**, add a route for Destination `0.0.0.0/0` and Target = `Internet Gateway` (`elitemart-igw`). Save.
   - Under the **Subnet associations** tab, click **Edit subnet associations**, select `elitemart-public-subnet`, and save.

---

### Step 2: Create Security Groups

1. Go to **Security Groups** on the EC2 Dashboard and click **Create security group**:
   - **App Security Group**:
     - **Name**: `elitemart-app-sg`
     - **VPC**: `elitemart-vpc`
     - **Inbound Rules**:
       - HTTP (Port `80`) from `0.0.0.0/0`
       - Custom TCP (Port `8080`) from `0.0.0.0/0`
       - SSH (Port `22`) from your IP address (for security)
     - **Outbound Rules**: Keep default (All traffic to `0.0.0.0/0`).
2. Click **Create security group** again:
   - **DB Security Group**:
     - **Name**: `elitemart-db-sg`
     - **VPC**: `elitemart-vpc`
     - **Inbound Rules**:
       - MySQL/Aurora (Port `3306`) from Source = `elitemart-app-sg` (Select the App SG ID).
       - SSH (Port `22`) from Source = `elitemart-app-sg` (To allow administration access from the app instance).
     - **Outbound Rules**: Keep default (All traffic to `0.0.0.0/0`).

---

### Step 3: Launch Database Server (EC2 DB in Private Subnet)

1. Navigate to the **EC2 Dashboard** and click **Launch instance**:
   - **Name**: `elitemart-db-server`
   - **AMI**: Ubuntu Server 22.04 LTS (64-bit x86).
   - **Instance type**: `t2.micro` or `t3.micro` (Free Tier).
   - **Key pair**: Create/select your SSH private key pair (e.g., `elitemart-key.pem`).
   - **Network settings**:
     - VPC: `elitemart-vpc`
     - Subnet: `elitemart-private-subnet`
     - Auto-assign public IP: Disable (Keeps it internal).
     - Firewall (security groups): Select existing security group `elitemart-db-sg`.
   - **Advanced details** (Scroll to the bottom):
     - In the **User data** box, paste the contents of the [setup-db-server.sh](file:///Users/apple/.gemini/antigravity/scratch/elitemart-vpc/scripts/setup-db-server.sh) script to automatically install and configure MySQL Server.
2. Click **Launch instance**.
3. Once running, copy the **Private IPv4 address** of the database instance (e.g. `10.0.2.15`).

---

### Step 4: Launch Application Server (EC2 App in Public Subnet)

1. Navigate to the **EC2 Dashboard** and click **Launch instance**:
   - **Name**: `elitemart-app-server`
   - **AMI**: Ubuntu Server 22.04 LTS (64-bit x86).
   - **Instance type**: `t2.micro` or `t3.micro` (Free Tier).
   - **Key pair**: Select the same SSH private key pair.
   - **Network settings**:
     - VPC: `elitemart-vpc`
     - Subnet: `elitemart-public-subnet`
     - Auto-assign public IP: Enable.
     - Firewall (security groups): Select existing security group `elitemart-app-sg`.
   - **Advanced details** (Scroll to the bottom):
     - In the **User data** box, paste the contents of the [setup-app-server.sh](file:///Users/apple/.gemini/antigravity/scratch/elitemart-vpc/scripts/setup-app-server.sh) script to automatically install Java 17 and configure the systemd service.
2. Click **Launch instance**.
3. Once running, copy the **Public IPv4 address** of the application instance (e.g. `54.210.82.11`).

---

### Step 5: Configure Jenkins and Trigger Deployment

1. **Add SSH Credentials to Jenkins**:
   - Go to Jenkins Dashboard -> **Manage Jenkins** -> **Credentials** -> **System** -> **Global credentials (unrestricted)** -> **Add Credentials**.
   - Kind: SSH Username with private key.
   - ID: `elitemart-ssh-key` (Must match the variable in `Jenkinsfile`).
   - Username: `ubuntu`.
   - Private Key: Paste the contents of your EC2 SSH private key (`.pem` file). Save.
2. **Update environment block in `Jenkinsfile`**:
   Open the `Jenkinsfile` in this project and paste your actual IP values:
   ```groovy
    environment {
        SSH_CREDENTIAL_ID = 'elitemart-ssh-key'
        APP_SERVER_IP     = 'PASTE_YOUR_APP_SERVER_PUBLIC_IP'
        SSH_USER          = 'ubuntu'
        DEPLOY_PATH       = '/opt/elitemart'
        DB_HOST           = 'PASTE_YOUR_DB_SERVER_PRIVATE_IP'
        DB_NAME           = 'elitemart_db'
        DB_USER           = 'elitemart'
        DB_PASS           = 'elitemart123'
    }
   ```
3. **Commit & Push to GitHub**:
   ```bash
   git add .
   git commit -m "Configure production variables in Jenkinsfile"
   git push origin main
   ```
4. **Trigger build**:
   - Create a Pipeline job in Jenkins pointing to your repository with the script path `Jenkinsfile`.
   - Run the build. The pipeline will build the jar, copy it to the EC2 server, configure environment variables, and start the app as a systemd service.
   - Access the site at `http://<EC2_PUBLIC_IP>:8080`.
