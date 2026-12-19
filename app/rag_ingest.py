import os
from qdrant_client import QdrantClient
from qdrant_client.models import Distance, VectorParams, PointStruct

client = QdrantClient(url=os.getenv("QDRANT_URL", "http://mlops.svc"))
COLLECTION = "platform_runbooks"

client.recreate_collection(
    collection_name=COLLECTION,
    vectors_config=VectorParams(size=4, distance=Distance.COSINE),
)

docs = [
    PointStruct(id=1, vector=[0.9, 0.1, 0.2, 0.0], payload={"doc": "Karpenter Spot interruption SQS drain runbook"}),
    PointStruct(id=2, vector=[0.1, 0.9, 0.1, 0.3], payload={"doc": "VPC CNI Prefix Delegation 110 pods per node guide"}),
    PointStruct(id=3, vector=[0.2, 0.2, 0.9, 0.1], payload={"doc": "Falco AL2023 kmod driver syscall security rules"}),
]
client.upsert(collection_name=COLLECTION, points=docs)
print(f"Ingested {len(docs)} platform runbook embeddings into Qdrant!", flush=True)
