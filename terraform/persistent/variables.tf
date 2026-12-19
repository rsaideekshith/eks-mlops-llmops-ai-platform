variable "region" {
  default = "ap-southeast-2"
}

variable "project_name" {
  default = "ai-platform-prod"
}

variable "github_repo" {
  description = "Your GitHub username/repo-name for OIDC authentication"
  default     = "rsaideekshith/eks-gitops-finops-platform"
}

variable "alert_email" {
  description = "Email for $25 AWS Budget alert"
  default     = "rsaideekshith@gmail.com"
}

variable "create_velero_bucket" {
  description = "Create the Velero backup bucket. Set to false when an SCP denies s3:CreateBucket."
  type        = bool
  default     = false
}

variable "velero_bucket_name" {
  description = "Name of an existing bucket to use for Velero backups when create_velero_bucket is false. Leave empty to skip Velero."
  type        = string
  default     = ""
}
