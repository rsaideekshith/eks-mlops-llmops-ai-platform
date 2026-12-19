import os
from fastapi import FastAPI
from pydantic import BaseModel

app = FastAPI(title="EKS MLOps & RAG Inference Gateway")
MODEL_VERSION = os.getenv("MODEL_VERSION", "v1-stable")

class PredictRequest(BaseModel):
    features: list[float]

@app.get("/health")
def health():
    return {"status": "healthy", "model_version": MODEL_VERSION}

@app.post("/v1/models/fraud-detector:predict")
def predict(req: PredictRequest):
    score = round(sum(req.features) / max(len(req.features), 1), 4)
    return {"model_version": MODEL_VERSION, "risk_score": score, "fraud": score > 0.5}
