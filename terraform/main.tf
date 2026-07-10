# VPC Configuration
resource "aws_vpc" "elitemart_vpc" {
  cidr_block           = var.vpc_cidr
  enable_dns_hostnames = true
  enable_dns_support   = true

  tags = {
    Name = "elitemart-vpc"
  }
}

# Internet Gateway for Public Subnet
resource "aws_internet_gateway" "igw" {
  vpc_id = aws_vpc.elitemart_vpc.id

  tags = {
    Name = "elitemart-igw"
  }
}

# Fetch availability zones in the current region
data "aws_availability_zones" "available" {
  state = "available"
}

# Public Subnet (App Server)
resource "aws_subnet" "public_subnet" {
  vpc_id                  = aws_vpc.elitemart_vpc.id
  cidr_block              = var.public_subnet_cidr
  availability_zone       = data.aws_availability_zones.available.names[0]
  map_public_ip_on_launch = true

  tags = {
    Name = "elitemart-public-subnet"
  }
}

# Private Subnet 1 (Database)
resource "aws_subnet" "private_subnet_1" {
  vpc_id            = aws_vpc.elitemart_vpc.id
  cidr_block        = var.private_subnet_1_cidr
  availability_zone = data.aws_availability_zones.available.names[0]

  tags = {
    Name = "elitemart-private-subnet-1"
  }
}

# Private Subnet 2 (Database - required for RDS Subnet Group in a different AZ)
resource "aws_subnet" "private_subnet_2" {
  vpc_id            = aws_vpc.elitemart_vpc.id
  cidr_block        = var.private_subnet_2_cidr
  availability_zone = data.aws_availability_zones.available.names[1]

  tags = {
    Name = "elitemart-private-subnet-2"
  }
}

# Route Table for Public Subnet
resource "aws_route_table" "public_rt" {
  vpc_id = aws_vpc.elitemart_vpc.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.igw.id
  }

  tags = {
    Name = "elitemart-public-route-table"
  }
}

# Associate Route Table with Public Subnet
resource "aws_route_table_association" "public_assoc" {
  subnet_id      = aws_subnet.public_subnet.id
  route_table_id = aws_route_table.public_rt.id
}

# RDS DB Subnet Group
resource "aws_db_subnet_group" "db_subnet_group" {
  name       = "elitemart-db-subnet-group"
  subnet_ids = [aws_subnet.private_subnet_1.id, aws_subnet.private_subnet_2.id]

  tags = {
    Name = "elitemart-db-subnet-group"
  }
}

# Security Group for Application Server (EC2)
resource "aws_security_group" "app_sg" {
  name        = "elitemart-app-sg"
  description = "Security group for EliteMart Application Server"
  vpc_id      = aws_vpc.elitemart_vpc.id

  ingress {
    description = "Allow HTTP"
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    description = "Allow Tomcat Port"
    from_port   = 8080
    to_port     = 8080
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    description = "Allow SSH"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"] # In production, restrict to your public IP
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "elitemart-app-sg"
  }
}

# Security Group for Database (RDS)
resource "aws_security_group" "db_sg" {
  name        = "elitemart-db-sg"
  description = "Security group for EliteMart Database"
  vpc_id      = aws_vpc.elitemart_vpc.id

  ingress {
    description     = "Allow MySQL traffic from App Server"
    from_port       = 3306
    to_port         = 3306
    protocol        = "tcp"
    security_groups = [aws_security_group.app_sg.id]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "elitemart-db-sg"
  }
}

# AMI Lookup for Ubuntu 22.04 LTS
data "aws_ami" "ubuntu" {
  most_recent = true
  owners      = ["099720109477"] # Canonical

  filter {
    name   = "name"
    values = ["ubuntu/images/hvm-ssd/ubuntu-jammy-22.04-amd64-server-*"]
  }

  filter {
    name   = "virtualization-type"
    values = ["hvm"]
  }
}

# EC2 Instance for the Application
resource "aws_instance" "app_server" {
  ami                    = data.aws_ami.ubuntu.id
  instance_type          = var.instance_type
  subnet_id              = aws_subnet.public_subnet.id
  vpc_security_group_ids = [aws_security_group.app_sg.id]
  key_name               = var.key_name

  # Provision script setup
  user_data = file("${path.module}/../scripts/setup-app-server.sh")

  tags = {
    Name = "elitemart-app-server"
  }
}

# RDS MySQL Database Instance (Private Subnet)
resource "aws_db_instance" "mysql_db" {
  identifier             = "elitemart-mysql"
  engine                 = "mysql"
  engine_version         = "8.0"
  instance_class         = "db.t3.micro"
  allocated_storage      = 20
  max_allocated_storage  = 100
  db_name                = var.db_name
  username               = var.db_username
  password               = var.db_password
  db_subnet_group_name   = aws_db_subnet_group.db_subnet_group.name
  vpc_security_group_ids = [aws_security_group.db_sg.id]
  skip_final_snapshot    = true
  publicly_accessible    = false

  tags = {
    Name = "elitemart-database"
  }
}
