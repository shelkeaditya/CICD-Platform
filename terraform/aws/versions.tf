terraform {
  required_version = ">= 1.6"

  required_providers {
    aws     = { source = "hashicorp/aws", version = ">= 5.81" }
    archive = { source = "hashicorp/archive", version = ">= 2.4" }
    oci     = { source = "hashicorp/oci", version = ">= 5.0" }
  }

  backend "s3" {
    bucket         = var.state_bucket
    key            = "cicd-platform/aws.tfstate"
    region         = var.region
    dynamodb_table = var.state_lock_table
    encrypt        = true
  }
}

provider "aws" {
  region = var.region
  default_tags {
    tags = { Project = "cicd-platform", ManagedBy = "terraform" }
  }
}

# OCI provider for provisioning the k3s compute instance (Oracle A1)
provider "oci" {
  tenancy_ocid     = var.oci_tenancy_ocid
  user_ocid        = var.oci_user_ocid
  fingerprint      = var.oci_fingerprint
  private_key_path = var.oci_private_key_path
  region           = var.oci_region
}
