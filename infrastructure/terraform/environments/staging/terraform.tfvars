aws_region  = "eu-north-1"
environment = "staging"

vpc_cidr = "10.20.0.0/16"

public_subnet_cidrs = [
  "10.20.1.0/24",
  "10.20.2.0/24"
]

private_subnet_cidrs = [
  "10.20.11.0/24",
  "10.20.12.0/24"
]

database_subnet_cidrs = [
  "10.20.21.0/24",
  "10.20.22.0/24"
]
cluster_public_access_cidrs = ["196.220.67.251/32"]
domain_name                 = "staging.example.com"
route53_zone_id             = "Z0000000000EXAMPLE"