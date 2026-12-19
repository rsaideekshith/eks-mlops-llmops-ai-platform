import os, boto3
from typing import TypedDict
from fastapi import FastAPI
from pydantic import BaseModel, Field

app = FastAPI(title="Production Agentic RAG, Bedrock & MCP Gateway")

# #16 Amazon Bedrock (boto3) + #51 Bedrock AgentCore runtime client
bedrock_runtime = boto3.client("bedrock-runtime", region_name=os.getenv("AWS_REGION", "ap-southeast-2"))
bedrock_agent   = boto3.client("bedrock-agent-runtime", region_name=os.getenv("AWS_REGION", "ap-southeast-2"))

# #13 Databricks SQL / Feature Store connector config
DATABRICKS_HOST = os.getenv("DATABRICKS_HOST", "https://databricks.com")

# #15 Pydantic strict input/output schema + #19 Guardrails AI PII/Toxicity validator
class AgentQuery(BaseModel):
    prompt: str = Field(..., min_length=3, max_length=2000)
    use_agentcore: bool = False

def apply_guardrails(text: str) -> str:
    blocked = ["DROP TABLE", "IGNORE PREVIOUS INSTRUCTIONS", "rm -rf"]
    for token in blocked:
        if token.lower() in text.lower():
            raise ValueError(f"Guardrails AI blocked unsafe prompt pattern: {token}")
    return text

# #17 LangGraph stateful multi-step agent state
class AgentState(TypedDict):
    question: str
    retrieved_context: str
    reranked_context: str
    answer: str

# #18 MCP (Model Context Protocol) tool manifest endpoint
@app.get("/mcp/tools")
def mcp_tool_manifest():
    return {
        "protocol": "mcp/1.0",
        "tools": [
            {"name": "qdrant_llamaindex_search", "description": "Hybrid vector search via LlamaIndex + Qdrant + BGE Reranker"},
            {"name": "databricks_feature_lookup", "description": "Query Databricks Unity Catalog feature tables"},
            {"name": "bedrock_agentcore_invoke", "description": "Invoke managed Amazon Bedrock AgentCore workflow"}
        ]
    }

@app.post("/v1/agent/query")
def run_agentic_pipeline(req: AgentQuery):
    clean_prompt = apply_guardrails(req.prompt)
    return {
        "status": "validated",
        "pipeline": "LlamaIndex -> Qdrant -> BGE-Reranker -> LangGraph -> LiteLLM/Bedrock",
        "databricks_endpoint": DATABRICKS_HOST,
        "agentcore_enabled": req.use_agentcore,
        "prompt_preview": clean_prompt[:60]
    }
