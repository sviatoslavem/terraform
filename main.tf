# VPC
resource "aws_vpc" "main" {
  cidr_block = "10.0.0.0/16"
  tags = {
    Name = "HWitHillelVPC"
  }
}

# Public Subnet
resource "aws_subnet" "public" {
  vpc_id                  = aws_vpc.main.id
  cidr_block              = "10.0.1.0/24"
  availability_zone       = "us-east-1a"
  map_public_ip_on_launch = true
  tags = {
    Name = "HWitHillelPublic"
  }
}

# Private Subnet 1
resource "aws_subnet" "private1" {
  vpc_id            = aws_vpc.main.id
  cidr_block        = "10.0.2.0/24"
  availability_zone = "us-east-1b"
  tags = {
    Name = "HWitHillelPrivate"
  }
}

# Private Subnet 2 (для RDS, у іншому AZ для HA)
resource "aws_subnet" "private2" {
  vpc_id            = aws_vpc.main.id
  cidr_block        = "10.0.3.0/24"
  availability_zone = "us-east-1c"
  tags = {
    Name = "HWitHillelPrivate2"
  }
}

# Internet Gateway
resource "aws_internet_gateway" "gw" {
  vpc_id = aws_vpc.main.id
  tags = {
    Name = "HWitHillelIGW"
  }
}

# Public Route Table
resource "aws_route_table" "public" {
  vpc_id = aws_vpc.main.id
  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.gw.id
  }
  tags = {
    Name = "HWitHillelPublicRT"
  }
}

resource "aws_route_table_association" "public_assoc" {
  subnet_id      = aws_subnet.public.id
  route_table_id = aws_route_table.public.id
}

# Private Route Table
resource "aws_route_table" "private" {
  vpc_id = aws_vpc.main.id
  tags = {
    Name = "HWitHillelPrivateRT"
  }
}

resource "aws_route_table_association" "private1_assoc" {
  subnet_id      = aws_subnet.private1.id
  route_table_id = aws_route_table.private.id
}

resource "aws_route_table_association" "private2_assoc" {
  subnet_id      = aws_subnet.private2.id
  route_table_id = aws_route_table.private.id
}

# Key Pair
resource "aws_key_pair" "key" {
  key_name   = "HWitHillelKey"
  public_key = var.public_key
}

# Security Group for EC2
resource "aws_security_group" "ec2_sg" {
  name   = "HWitHillel-SG-EC2"
  vpc_id = aws_vpc.main.id
  ingress {
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }
  ingress {
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }
  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
  tags = {
    Name = "WebTier-sg"
  }
}

# AMI for Amazon Linux 2 (з CloudFormation)
data "aws_ssm_parameter" "amazon_linux_2" {
  name = "/aws/service/ami-amazon-linux-latest/amzn2-ami-hvm-x86_64-ebs"
}

# EC2 Instance with user_data for app installation
resource "aws_instance" "ec2" {
  ami                    = data.aws_ssm_parameter.amazon_linux_2.value
  instance_type          = "t2.micro" # Відповідно до CloudFormation
  key_name               = aws_key_pair.key.key_name
  vpc_security_group_ids = [aws_security_group.ec2_sg.id]
  subnet_id              = aws_subnet.public.id
  associate_public_ip_address = true
  user_data = <<-EOF
    #!/bin/bash
    yum -y install httpd php mysql php-mysql
    case $(ps -p 1 -o comm | tail -1) in
      systemd) systemctl enable --now httpd ;;
      init) chkconfig httpd on; service httpd start ;;
      *) echo "Error starting httpd (OS not using init or systemd)." 2>&1
    esac
    if [ ! -f /var/www/html/bootcamp-app.tar.gz ]; then
      cd /var/www/html
      wget https://s3.amazonaws.com/immersionday-labs/bootcamp-app.tar
      tar xvf bootcamp-app.tar
      chown apache:root /var/www/html/rds.conf.php
    fi
    yum -y update
  EOF
  tags = {
    Name = "Webserver"
  }
  depends_on = [aws_db_instance.mysql]
}

# Elastic IP for EC2
resource "aws_eip" "eip" {
  instance = aws_instance.ec2.id
  tags = {
    Name = "HWitHillelEIP"
  }
}

# DB Subnet Group
resource "aws_db_subnet_group" "db_subnets" {
  name       = "hwithillel-dbsubnets"
  subnet_ids = [aws_subnet.private1.id, aws_subnet.private2.id]
  tags = {
    Name = "hwithillel-dbsubnets"
  }
}

# Security Group for RDS
resource "aws_security_group" "rds_sg" {
  name   = "HWitHillel-SG-RDS"
  vpc_id = aws_vpc.main.id
  ingress {
    from_port       = 3306
    to_port         = 3306
    protocol        = "tcp"
    security_groups = [aws_security_group.ec2_sg.id]
  }
  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
  tags = {
    Name = "DBTier-sg"
  }
}

# RDS Parameter Group
resource "aws_db_parameter_group" "param_group" {
  name   = "hwithillel-paramgroup"
  family = "mysql5.7"
  parameter {
    name  = "character_set_database"
    value = "utf32"
  }
  tags = {
    Name = "tut"
  }
}

# RDS Instance
resource "aws_db_instance" "mysql" {
  identifier             = "rdsdb"
  engine                 = "mysql"
  engine_version         = "5.7.44-rds.20240408"
  instance_class         = "db.t3.micro"
  allocated_storage      = 20
  db_name                = "mydb"
  username               = var.db_username
  password               = var.db_password
  db_subnet_group_name   = aws_db_subnet_group.db_subnets.name
  vpc_security_group_ids = [aws_security_group.rds_sg.id]
  parameter_group_name   = aws_db_parameter_group.param_group.name
  publicly_accessible    = false
  skip_final_snapshot    = true
  tags = {
    Name = "HWitHillel-MySQL"
  }
}

# Outputs
output "website_url" {
  value       = "http://${aws_eip.eip.public_ip}/"
  description = "Webserver URL"
}

output "rds_endpoint" {
  value       = aws_db_instance.mysql.endpoint
  description = "RDS DB instance endpoint"
}