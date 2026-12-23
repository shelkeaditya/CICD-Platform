variable "region" {
  type    = string
  default = "ap-south-1"
}

variable "github_repo" {
  type    = string
  default = "shelkeaditya/CICD-Platform"
}

variable "alert_email" {
  type        = string
  description = "Email for budget alerts"
}

variable "monthly_budget_usd" {
  type    = number
  default = 5
}

variable "webhook_param_name" {
  type    = string
  default = "/cicd-platform/discord-webhook"
}

# Remote state
variable "state_bucket" {
  type        = string
  description = "S3 bucket for Terraform remote state"
}

variable "state_lock_table" {
  type        = string
  description = "DynamoDB table for Terraform state locking"
}

# OCI (Oracle Cloud) variables for provisioning the k3s instance
variable "oci_tenancy_ocid" {
  type        = string
  description = "OCI tenancy OCID"
}

variable "oci_user_ocid" {
  type        = string
  description = "OCI user OCID"
}

variable "oci_fingerprint" {
  type        = string
  description = "OCI API key fingerprint"
}

variable "oci_private_key_path" {
  type        = string
  description = "Path to OCI API private key"
}

variable "oci_region" {
  type    = string
  default = "ap-mumbai-1"
}

variable "oci_compartment_ocid" {
  type        = string
  description = "OCI compartment OCID for the k3s instance"
}

variable "oci_instance_shape" {
  type    = string
  default = "VM.Standard.A1.Flex"  # Oracle A1 ARM64 (always-free eligible)
}

variable "oci_ssh_public_key" {
  type        = string
  description = "SSH public key for the k3s instance"
}

variable "oci_boot_image_ocid" {
  type        = string
  description = "OCI boot image OCID (Ubuntu 24.04) for the k3s instance"
}
