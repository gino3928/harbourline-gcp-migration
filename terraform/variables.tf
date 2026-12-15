variable "billing_account" { type = string }
variable "suffix" { type = string }
variable "region" { type = string }
variable "envs" { type = map(string) }
variable "admin_source_ranges" { type = list(string) }
variable "create_default_network" { type = bool }
variable "deletion_policy" { type = string }
