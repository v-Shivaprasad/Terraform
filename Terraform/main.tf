provider "aws" {
    region = "ap-south-1"
    access_key = ""
    secret_key = ""
}

# 1. VPC
resource "aws_vpc" "prod_vpc" {
  cidr_block = "10.0.0.0/16"

  tags = {
    Name = "production"
  }
}

# 2. Internet Gateway
resource "aws_internet_gateway" "prod_gw" {
  vpc_id = aws_vpc.prod_vpc.id

  tags = {
    Name = "prod_gateway"
  }
}

# 3. Route Table
resource "aws_route_table" "prod_rt" {
  vpc_id = aws_vpc.prod_vpc.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.prod_gw.id
  }

  tags = {
    Name = "prod"
  }
}

# 4. Subnet
resource "aws_subnet" "subnet_1" {
  vpc_id                  = aws_vpc.prod_vpc.id
  cidr_block              = "10.0.1.0/24"
  availability_zone       = "ap-south-1a"
  map_public_ip_on_launch = true

  tags = {
    Name = "prod_subnet"
  }
}

# 5. Associate route table with subnet
resource "aws_route_table_association" "rt_assoc" {
  subnet_id      = aws_subnet.subnet_1.id
  route_table_id = aws_route_table.prod_rt.id
}

# 6. Security Group
resource "aws_security_group" "allow_web" {
  name   = "allow_web"
  vpc_id = aws_vpc.prod_vpc.id
}

resource "aws_vpc_security_group_ingress_rule" "http_in" {
  security_group_id = aws_security_group.allow_web.id
  from_port         = 80
  to_port           = 80
  ip_protocol       = "tcp"
  cidr_ipv4         = "0.0.0.0/0"
}

resource "aws_vpc_security_group_ingress_rule" "https_in" {
  security_group_id = aws_security_group.allow_web.id
  from_port         = 443
  to_port           = 443
  ip_protocol       = "tcp"
  cidr_ipv4         = "0.0.0.0/0"
}

# SSH (dangerous but OK for learning)
resource "aws_vpc_security_group_ingress_rule" "ssh_in" {
  security_group_id = aws_security_group.allow_web.id
  from_port         = 22
  to_port           = 22
  ip_protocol       = "tcp"
  cidr_ipv4         = "0.0.0.0/0"
}

resource "aws_vpc_security_group_egress_rule" "all_out" {
  security_group_id = aws_security_group.allow_web.id
  ip_protocol       = "-1"
  cidr_ipv4         = "0.0.0.0/0"
}

# 7. EC2 Instance (NO ENI - simpler!)
resource "aws_instance" "web_server" {
  ami                         = "ami-02b8269d5e85954ef"
  instance_type               = "t3.micro"
  availability_zone           = "ap-south-1a"
  key_name                    = "Terraform-Basics"
  subnet_id                   = aws_subnet.subnet_1.id
  vpc_security_group_ids      = [aws_security_group.allow_web.id]
  associate_public_ip_address = true

  user_data = <<-EOF
    #!/bin/bash
    sudo apt update -y
    sudo apt install apache2 -y
    sudo systemctl start apache2
    sudo systemctl enable apache2
    echo "your very first web server" | sudo tee /var/www/html/index.html
  EOF

  tags = {
    Name = "web-server"
  }
}

# 8. Elastic IP (optional - instance already has public IP)
resource "aws_eip" "web_eip" {
  instance = aws_instance.web_server.id
  domain   = "vpc"

  depends_on = [aws_internet_gateway.prod_gw]
}

# Outputs
output "instance_public_ip" {
  value       = aws_instance.web_server.public_ip
  description = "Public IP address of the web server"
}

output "elastic_ip" {
  value       = aws_eip.web_eip.public_ip
  description = "Elastic IP address"
}

output "website_url" {
  value       = "http://${aws_eip.web_eip.public_ip}"
  description = "URL to access the web server"
}