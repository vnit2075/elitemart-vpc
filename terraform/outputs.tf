output "app_server_public_ip" {
  description = "Public IP address of the Application Server EC2 instance"
  value       = aws_instance.app_server.public_ip
}

output "app_server_public_dns" {
  description = "Public DNS of the Application Server EC2 instance"
  value       = aws_instance.app_server.public_dns
}

output "database_endpoint" {
  description = "Connection endpoint for the RDS MySQL Database"
  value       = aws_db_instance.mysql_db.endpoint
}

output "database_address" {
  description = "Hostname of the RDS MySQL Database"
  value       = aws_db_instance.mysql_db.address
}
