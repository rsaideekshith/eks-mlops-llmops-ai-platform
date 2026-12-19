# Production MLOps, LLMOps & GPU AI Platform on Amazon EKS (Project 3)

Completes the 55-tool DevOps & AI Platform roadmap with automated model training, S3 artifact tracking, Vector RAG ingestion, GPU Karpenter auto-scaling, and Canary model serving on Amazon EKS (`ap-southeast-2`).

## Architecture & Tools Covered
* **Terraform (`terraform/runtime/mlops-infra.tf`):** Encrypted S3 MLflow artifact bucket, OIDC IRSA role (`mlflow-sa`), and GPU Karpenter `NodePool` (`g4dn.xlarge` / `g5.xlarge` Spot with `https://nvidia.com` taint scaling to 0 when idle).
* **Wave 0 (`gitops/wave-0-mlops-operators.yaml`):** Argo Workflows, KubeRay Operator, Qdrant Vector Database, NVIDIA GPU Operator, and Langfuse LLMOps Observability.
* **Wave 1 (`gitops/wave-1-mlflow-inference.yaml`):** MLflow Model Registry & Tracking Server backed by S3.
* **Wave 2 (`gitops/wave-2-pipelines.yaml`):** KServe Canary `InferenceService` (90% stable / 10% canary rollout) and `WorkflowTemplate` DAG (`train-model` -> `ingest-rag-vectors`).
