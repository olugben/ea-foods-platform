aws_region  = "eu-north-1"
environment = "production"

vpc_cidr = "10.30.0.0/16"

public_subnet_cidrs = [
  "10.30.1.0/24",
  "10.30.2.0/24"
]

private_subnet_cidrs = [
  "10.30.11.0/24",
  "10.30.12.0/24"
]

database_subnet_cidrs = [
  "10.30.21.0/24",
  "10.30.22.0/24"
]


