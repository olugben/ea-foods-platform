variable "name" {
  description = "Name prefix for security groups"
  type        = string
}

variable "vpc_id" {
  description = "VPC where security groups will be created"
  type        = string
}

variable "orders_port" {
  description = "Django API port"
  type        = number
  default     = 8000
}

variable "notify_port" {
  description = "Node.js service port"
  type        = number
  default     = 3000
}

variable "tags" {
  description = "Common resource tags"
  type        = map(string)
  default     = {}
}
