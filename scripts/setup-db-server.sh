#!/bin/bash
set -e

# Update package index
echo "Updating package index..."
sudo apt-get update -y

# Install MySQL Server non-interactively
echo "Installing MySQL Server..."
sudo DEBIAN_FRONTEND=noninteractive apt-get install -y mysql-server

# Configure MySQL to listen on all network interfaces (bind-address = 0.0.0.0)
echo "Configuring MySQL to allow remote connections..."
sudo sed -i 's/bind-address\s*=\s*127.0.0.1/bind-address = 0.0.0.0/' /etc/mysql/mysql.conf.d/mysqld.cnf

# Restart MySQL to apply changes
echo "Restarting MySQL service..."
sudo systemctl restart mysql
sudo systemctl enable mysql

# Create database, user and grant privileges
echo "Setting up database schemas and users..."
sudo mysql -e "CREATE DATABASE IF NOT EXISTS elitemart_db;"
sudo mysql -e "CREATE USER IF NOT EXISTS 'elitemart'@'%' IDENTIFIED BY 'elitemart123';"
sudo mysql -e "GRANT ALL PRIVILEGES ON elitemart_db.* TO 'elitemart'@'%';"
sudo mysql -e "FLUSH PRIVILEGES;"

echo "Database server setup complete! MySQL is running and configured."
