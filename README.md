# EliteMart VPC Deployment Guide (Manual AWS Setup - No Docker / No Kubernetes)

This project contains the complete codebase, Jenkins configuration, and VM initialization scripts to host the **EliteMart** Premium E-Commerce Application on AWS using secure VPC subnets:
- **Application Server (EC2)**: Deployed in a **Public Subnet** to accept public traffic on port `80` (HTTP) and `8080`.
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
   - **Subnet 2 (Private 1)**: Name = `elitemart-private-subnet-1`, AZ = `us-east-1a`, CIDR = `10.0.2.0/24`.
   - **Subnet 3 (Private 2)**: Name = `elitemart-private-subnet-2`, AZ = `us-east-1b`, CIDR = `10.0.3.0/24` *(RDS requires a subnet group spanning at least two Availability Zones)*.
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
       - MySQL/Aurora (Port `3306`) from Source = `elitemart-app-sg` (Select the security group name/ID).
     - **Outbound Rules**: Keep default (All traffic to `0.0.0.0/0`).

---

### Step 3: Launch RDS MySQL Database (Private Subnet)

1. Navigate to the **RDS Dashboard** in AWS Console.
2. Create DB Subnet Group:
   - Click **Subnet groups** -> **Create DB subnet group**.
   - **Name**: `elitemart-db-subnet-group`
   - **VPC**: Select `elitemart-vpc`.
   - **Add subnets**: Select availability zones `us-east-1a` and `us-east-1b`. Check the subnets with CIDRs `10.0.2.0/24` and `10.0.3.0/24`. Click **Create**.
3. Create Database:
   - Click **Databases** -> **Create database**.
   - **Choose a database creation method**: Standard create.
   - **Engine options**: MySQL (Version 8.0.x is recommended).
   - **Templates**: Free Tier (to avoid charges).
   - **DB instance identifier**: `elitemart-mysql`
   - **Credentials Settings**:
     - Master username: `elitemart`
     - Master password: `elitemart123`
   - **Connectivity**:
     - Virtual private cloud (VPC): `elitemart-vpc`
     - DB Subnet Group: `elitemart-db-subnet-group`
     - Public access: **No** (Ensures it is inside the private subnet).
     - VPC security group: Choose existing, select `elitemart-db-sg` and remove the default one.
   - **Additional configuration** -> **Initial database name**: `elitemart_db`.
   - Click **Create database**.
   - Once the DB is created, copy the **Endpoint** (e.g. `elitemart-mysql.xxxxxx.us-east-1.rds.amazonaws.com`).

---

### Step 4: Launch EC2 Application Server (Public Subnet)

1. Navigate to the **EC2 Dashboard** and click **Launch instance**:
   - **Name**: `elitemart-app-server`
   - **Application and OS Images (AMI)**: Ubuntu Server 22.04 LTS (64-bit x86).
   - **Instance type**: `t3.micro` or `t2.micro` (Free Tier).
   - **Key pair**: Create/select your SSH private key pair (e.g., `elitemart-key.pem`).
   - **Network settings**:
     - VPC: `elitemart-vpc`
     - Subnet: `elitemart-public-subnet`
     - Auto-assign public IP: Enable.
     - Firewall (security groups): Select existing security group `elitemart-app-sg`.
   - **Advanced details** (Scroll to the very bottom):
     - In the **User data** box, paste the complete contents of the [setup-app-server.sh](file:///Users/apple/.gemini/antigravity/scratch/elitemart-vpc/scripts/setup-app-server.sh) script. This will automatically install Java 17 and configure the systemd application service when the VM boots.
2. Click **Launch instance**.
3. Once running, copy the **Public IPv4 address** of the instance (e.g. `54.210.82.11`).

---

### Step 5: Configure Jenkins and Trigger Deployment

1. **Add SSH Credentials to Jenkins**:
   - Go to Jenkins Dashboard -> **Manage Jenkins** -> **Credentials** -> **System** -> **Global credentials (unrestricted)** -> **Add Credentials**.
   - Kind: SSH Username with private key.
   - ID: `elitemart-ssh-key` (Must match the variable in `Jenkinsfile`).
   - Username: `ubuntu`.
   - Private Key: Paste the contents of your EC2 SSH private key (`.pem` file). Save.
2. **Update environment block in `Jenkinsfile`**:
   Open the `Jenkinsfile` in this project and paste your actual IP and DB Host values:
   ```groovy
    environment {
        SSH_CREDENTIAL_ID = 'elitemart-ssh-key'
        APP_SERVER_IP     = 'PASTE_YOUR_EC2_PUBLIC_IP'
        SSH_USER          = 'ubuntu'
        DEPLOY_PATH       = '/opt/elitemart'
        DB_HOST           = 'PASTE_YOUR_RDS_ENDPOINT'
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
   - Run the build. The pipeline will build the jar, copy it to the EC2 server, set the database variables, and start the app as a systemd service.
   - Access the site at `http://<EC2_PUBLIC_IP>:8080`.
