variable "aws_region" {
  description = "AWS region to deploy resources"
  type        = string
  default     = "us-east-1"
}

variable "vpc_cidr" {
  description = "CIDR block for the VPC"
  type        = string
  default     = "10.0.0.0/16"
}

variable "public_subnet_cidr" {
  description = "CIDR block for the public subnet"
  type        = string
  default     = "10.0.1.0/24"
}

variable "private_subnet_1_cidr" {
  description = "CIDR block for the first private subnet"
  type        = string
  default     = "10.0.2.0/24"
}

variable "private_subnet_2_cidr" {
  description = "CIDR block for the second private subnet"
  type        = string
  default     = "10.0.3.0/24"
}

variable "instance_type" {
  description = "EC2 instance type for the application server"
  type        = string
  default     = "t3.micro"
}

variable "key_name" {
  description = "Name of the SSH key pair to access the application server. Must exist in your AWS account."
  type        = string
}

variable "db_name" {
  description = "Database name"
  type        = string
  default     = "elitemart_db"
}

variable "db_username" {
  description = "Database master username"
  type        = string
  default     = "elitemart"
}

variable "db_password" {
  description = "Database master password"
  type        = string
  default     = "elitemart123"
  sensitive   = true
}
