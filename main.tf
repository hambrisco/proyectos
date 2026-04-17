# ============================================================
# VPC en AWS - Equivalente Terraform de la Guía Paso a Paso
# Compatible con Windows (Terraform >= 1.0)
# ============================================================

terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
  required_version = ">= 1.0"
}

provider "aws" {
  region = "us-east-1" # Cambia si usas otra región
}

# ============================================================
# PASO 3: Crear la VPC
# ============================================================
resource "aws_vpc" "my_vpc" {
  cidr_block           = "10.0.0.0/16"
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name = "MyVPC"
  }
}

# ============================================================
# PASO 4: Crear Subredes
# ============================================================

# Subred Pública
resource "aws_subnet" "public_subnet" {
  vpc_id                  = aws_vpc.my_vpc.id
  cidr_block              = "10.0.1.0/24"
  availability_zone       = "us-east-1a"
  map_public_ip_on_launch = true # Instancias en esta subred obtienen IP pública

  tags = {
    Name = "PublicSubnet"
  }
}

# Subred Privada
resource "aws_subnet" "private_subnet" {
  vpc_id            = aws_vpc.my_vpc.id
  cidr_block        = "10.0.2.0/24"
  availability_zone = "us-east-1b"

  tags = {
    Name = "PrivateSubnet"
  }
}

# ============================================================
# PASO 5: Crear Internet Gateway y adjuntarlo a la VPC
# ============================================================
resource "aws_internet_gateway" "my_igw" {
  vpc_id = aws_vpc.my_vpc.id

  tags = {
    Name = "MyInternetGateway"
  }
}

# ============================================================
# PASOS 6 y 7: Tabla de enrutamiento pública
# ============================================================
resource "aws_route_table" "public_rt" {
  vpc_id = aws_vpc.my_vpc.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.my_igw.id
  }

  tags = {
    Name = "PublicRouteTable"
  }
}

# Asociar tabla pública a la subred pública
resource "aws_route_table_association" "public_assoc" {
  subnet_id      = aws_subnet.public_subnet.id
  route_table_id = aws_route_table.public_rt.id
}

# ============================================================
# PASO 8: NAT Gateway + Elastic IP
# ⚠️  COSTO: El NAT Gateway y la EIP generan cobros (ver README)
# ============================================================

# Elastic IP para el NAT Gateway
resource "aws_eip" "nat_eip" {
  domain = "vpc"

  tags = {
    Name = "NatGatewayEIP"
  }
}

# NAT Gateway (siempre en la subred PÚBLICA)
resource "aws_nat_gateway" "my_nat" {
  allocation_id = aws_eip.nat_eip.id
  subnet_id     = aws_subnet.public_subnet.id

  depends_on = [aws_internet_gateway.my_igw] # Esperar a que el IGW esté listo

  tags = {
    Name = "MyNATGateway"
  }
}

# ============================================================
# PASO 9: Tabla de enrutamiento privada (usa el NAT Gateway)
# ============================================================
resource "aws_route_table" "private_rt" {
  vpc_id = aws_vpc.my_vpc.id

  route {
    cidr_block     = "0.0.0.0/0"
    nat_gateway_id = aws_nat_gateway.my_nat.id
  }

  tags = {
    Name = "PrivateRouteTable"
  }
}

# Asociar tabla privada a la subred privada
resource "aws_route_table_association" "private_assoc" {
  subnet_id      = aws_subnet.private_subnet.id
  route_table_id = aws_route_table.private_rt.id
}

# ============================================================
# OUTPUTS útiles tras el apply
# ============================================================
output "vpc_id" {
  description = "ID de la VPC creada"
  value       = aws_vpc.my_vpc.id
}

output "public_subnet_id" {
  description = "ID de la Subred Pública"
  value       = aws_subnet.public_subnet.id
}

output "private_subnet_id" {
  description = "ID de la Subred Privada"
  value       = aws_subnet.private_subnet.id
}

output "internet_gateway_id" {
  description = "ID del Internet Gateway"
  value       = aws_internet_gateway.my_igw.id
}

output "nat_gateway_id" {
  description = "ID del NAT Gateway"
  value       = aws_nat_gateway.my_nat.id
}

output "elastic_ip" {
  description = "IP Elástica asignada al NAT Gateway"
  value       = aws_eip.nat_eip.public_ip
}
