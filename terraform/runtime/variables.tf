variable "region" {
  type        = string
  description = "AWS region for EKS runtime infrastructure"
  default     = "ap-southeast-2"
}

variable "environment" {
  type        = string
  description = "Deployment environment (dev, staging, prod)"
  default     = "prod"
}

variable "cluster_name" {
  type        = string
  description = "Name of the Amazon EKS cluster"
  default     = "mlops-ai-prod"
}

variable "cluster_version" {
  type        = string
  description = "Kubernetes control plane version for EKS"
  default     = "1.31"
}

variable "app_metrics_port" {
  type        = number
  description = "Port exposed by FastAPI workloads for Prometheus metrics scraping"
  default     = 8000
}
