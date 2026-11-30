variable "name" {
  description = "Name prefix for database resources"
  type        = string
}

variable "database_subnet_ids" {
  description = "Private database subnet IDs across two availability zones"
  type        = list(string)
}

variable "rds_security_group_id" {
  description = "Security group controlling access to RDS"
  type        = string
}

variable "db_name" {
  description = "Initial database name"
  type        = string
  default     = "orders_db"
}

variable "master_username" {
  description = "RDS master username"
  type        = string
  default     = "orders_admin"
}

variable "instance_class" {
  description = "RDS instance size"
  type        = string
  default     = "db.t3.micro"
}

variable "allocated_storage" {
  description = "Initial database storage in GB"
  type        = number
  default     = 20
}

variable "backup_retention_period" {
  description = "Number of days to retain automated backups"
  type        = number
  default     = 7
}

variable "multi_az" {
  description = "Whether to deploy a standby database in another AZ"
  type        = bool
  default     = false
}

variable "deletion_protection" {
  description = "Prevent accidental database deletion"
  type        = bool
  default     = false
}

variable "skip_final_snapshot" {
  description = "Whether to skip the final snapshot when deleting"
  type        = bool
  default     = true
}

variable "tags" {
  description = "Common resource tags"
  type        = map(string)
  default     = {}
}
variable "final_snapshot_identifier" {
  description = "Identifier for the final RDS snapshot"
  type        = string
  default     = null
}