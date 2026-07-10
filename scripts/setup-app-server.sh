#!/bin/bash
set -e

# Update and install Java 17
sudo apt-get update -y
sudo apt-get install -y openjdk-17-jre-headless

# Create deployment directory
sudo mkdir -p /opt/elitemart
sudo chown ubuntu:ubuntu /opt/elitemart
sudo chmod 755 /opt/elitemart

# Create log directory
sudo mkdir -p /var/log/elitemart
sudo chown ubuntu:ubuntu /var/log/elitemart

# Create placeholder for environment file
sudo touch /opt/elitemart/elitemart.env
sudo chown ubuntu:ubuntu /opt/elitemart/elitemart.env
sudo chmod 600 /opt/elitemart/elitemart.env

# Write basic environment variables template (Jenkins or manual setup can overwrite this)
cat << 'EOF' > /opt/elitemart/elitemart.env
# Database Credentials
SPRING_DATASOURCE_URL=jdbc:mysql://DB_HOST:3306/elitemart_db?useSSL=false&serverTimezone=UTC&allowPublicKeyRetrieval=true&createDatabaseIfNotExist=true
SPRING_DATASOURCE_USERNAME=elitemart
SPRING_DATASOURCE_PASSWORD=elitemart123
EOF

# Create Systemd Service file
cat << 'EOF' | sudo tee /etc/systemd/system/elitemart.service
[Unit]
Description=EliteMart Premium E-Commerce Application
After=network.target

[Service]
User=ubuntu
WorkingDirectory=/opt/elitemart
EnvironmentFile=/opt/elitemart/elitemart.env
ExecStart=/usr/bin/java -jar /opt/elitemart/elitemart.jar
SuccessExitStatus=143
StandardOutput=syslog
StandardError=syslog
SyslogIdentifier=elitemart
Restart=always
RestartSec=10

[Install]
WantedBy=multi-user.target
EOF

# Reload and enable service (will fail to start until jar is uploaded)
sudo systemctl daemon-reload
sudo systemctl enable elitemart.service || true
echo "App server setup complete."
