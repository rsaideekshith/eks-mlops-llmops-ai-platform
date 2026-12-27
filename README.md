# Enterprise MLOps, LLMOps & Agentic AI Platform on Amazon EKS (`55-Tool Production Blueprint`)

Production-grade **AI Infrastructure, LLMOps & MLOps Platform** built on **Amazon EKS (`ap-southeast-2`)** using **100% Python, Terraform (HCL), and Kubernetes/Argo CD GitOps YAML**. Designed for zero-trust security, multi-model GPU inference (`vLLM`, `NVIDIA Triton`, `TensorRT-LLM`, `Amazon Bedrock`), event-driven `0 → N → 0` FinOps autoscaling (`KEDA` + `Karpenter` Spot GPUs), and automated CI/CD evaluation gates (`Promptfoo`, `RAGAS`, `DeepEval`).

---

## End-to-End Architecture Flow

```text
1. OUTSIDE EKS (AWS Edge, Global CDN, Security & Identity)
   User (www.sai.com) ──► Route 53 ──► CloudFront + Edge WAF + ACM (us-east-1)
                                          │
                                          ▼
                         AWS ALB + Regional WAF + ACM (ap-southeast-2) + Amazon Cognito (OIDC/JWT)

2. IN-CLUSTER MESH, API GOVERNANCE & SAFETY GATE
   AWS ALB ──► Kong AI Gateway (Rate Limits/Keys) ──► Cilium eBPF + Istio STRICT mTLS
                                                          │
                                                          ▼
                                            FastAPI + Guardrails AI (Input Validator)
                                              ├── ❌ Unsafe / Prompt Injection ──► HTTP 400 (Zero GPU used)
                                              └── ✅ Safe ──► LangGraph Cyclic ("Zig-Zag") Router

3. AGENTIC ROUTING, RAG, MCP & GPU INFERENCE
   LangGraph StateGraph
     ├── 📚 Docs / RAG ──► LlamaIndex ──► Qdrant Vector DB + BGE-M3 Reranker
     ├── 🔧 Live Tools ──► MCP Client ──► MCP Server (K8s, Prometheus, SQL, GitHub)
     └── ⚡ Synthesis  ──► LiteLLM Proxy ──► Redis Semantic Cache (15 ms HIT)
                                               └── ❌ MISS ──► vLLM (AWQ/FP8) / NVIDIA Triton / KubeRay
                                                               (NVIDIA GPU Operator + MIG/Time-Slicing + DCGM)
                                                               (Auto-fallback to Amazon Bedrock during cold starts)

4. ASYNC EVENT PIPELINES, OBSERVABILITY & FINOPS
   • Async Jobs:   FastAPI Producer ──► Strimzi Apache Kafka ──► KEDA (0 -> 10 -> 0) ──► Python Consumers
   • Observability: Output Guardrails AI ──► Langfuse + OpenTelemetry + Prometheus + Grafana + OpenCost
   • Security/IDP:  Falco (eBPF Runtime Security) + Robusta (AIOps Auto-Heal) + Backstage Portal
```

---

## Complete 55-Tool Stack by Layer

| Layer | Tools Covered | Repository Location |
| :--- | :--- | :--- |
| **1. Cloud, Edge & Identity (14)** | AWS VPC, Subnets, NAT Gateway, Amazon EKS, IAM/IRSA, Amazon ECR, Amazon S3, Terraform Remote State, Route 53, CloudFront, Dual-Region ACM, AWS WAFv2, Amazon Cognito, AWS Secrets Manager | `terraform/persistent/` & `terraform/runtime/` |
| **2. Python AI & Agents (8)** | FastAPI, Pydantic, Guardrails AI, LangGraph, LlamaIndex, MCP (Client & FastMCP Server), `aiokafka`, RAGAS / DeepEval / Evidently AI | `app/` & `evals/` |
| **3. GitOps, CI/CD & Policy (9)** | GitHub Actions, Trivy, Argo CD (`App-of-Apps`), Argo Workflows (`CronWorkflow`), Karpenter, AWS Load Balancer Controller, ExternalDNS, cert-manager, External Secrets Operator, Kyverno | `.github/workflows/`, `gitops/`, `manifests/` |
| **4. Mesh, Gateway & Runtime Sec (5)** | Cilium eBPF CNI, Hubble Observability, Istio Service Mesh (`mTLS`), Kong AI Gateway, Falco Runtime Security | `gitops/wave-2-*.yaml` & `manifests/security/` |
| **5. GPU & Inference Engines (8)** | NVIDIA GPU Operator, MIG / Time-Slicing, DCGM Exporter, vLLM, AWQ/FP8 Quantization, NVIDIA Triton, TensorRT-LLM + AWS EFA/NCCL, KubeRay / Ray Serve, Amazon Bedrock | `manifests/genai-gateway/` & `gitops/wave-0-*.yaml` |
| **6. Data, Caching & MLOps (6)** | LiteLLM Proxy, Redis Semantic Cache, Qdrant Vector DB (`StatefulSet`), BGE-M3 Embeddings & Reranker, Strimzi Apache Kafka, KEDA (`0 → N → 0`), MLflow, KServe, Feast | `manifests/genai-gateway/`, `manifests/agentic-rag/`, `manifests/mlops-async/` |
| **7. Observability, FinOps & IDP (5)** | Prometheus & Alertmanager, Grafana (`Loki` & `Tempo`), OpenTelemetry, Langfuse, OpenCost, Robusta AIOps, Backstage IDP | `gitops/wave-0-robusta.yaml` & `gitops/wave-3-*.yaml` |

---

## Key Engineering & FinOps Highlights
* **Zero Idle Compute Cost (`$0.00` at Rest):** Split Terraform state (`persistent` vs. `runtime`) paired with **KEDA (`minReplicaCount: 0`)** and **Karpenter Spot GPU provisioning** eliminates idle GPU and cluster spend.
* **Sub-20ms Repeated Query Latency:** **LiteLLM + Redis Semantic Cache** serves semantically similar queries in `~15 ms` while automatically failing over from Spot **vLLM** to **Amazon Bedrock** during node scale-up or Spot interruptions.
* **Defense-in-Depth AI Security:** **AWS WAFv2 + Cognito** at the edge, **Kong** rate limits, **Istio mTLS + Cilium** pod isolation, **Falco** syscall monitoring, and dual **Input/Output Guardrails AI** safety gates.
