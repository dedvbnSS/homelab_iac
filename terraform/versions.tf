terraform {
  required_version = ">= 1.6"

  required_providers {
    vsphere = {
      source  = "hashicorp/vsphere"
      version = "~> 2.12"
    }
  }

  # State is stored in GitLab (GitLab-managed Terraform state).
  # The address and credentials come from TF_HTTP_* variables set in .gitlab-ci.yml.
  # For a local run without GitLab use: terraform init -backend=false
  backend "http" {}
}
