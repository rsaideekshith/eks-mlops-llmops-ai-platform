import os
from llama_index.core import Document, VectorStoreIndex, StorageContext
from llama_index.vector_stores.qdrant import QdrantVectorStore
from qdrant_client import QdrantClient

QDRANT_URL = os.getenv("QDRANT_URL", "http://mlops.svc")
COLLECTION = "eks_agentic_runbooks"

def run_llamaindex_qdrant_ingestion():
    client = QdrantClient(url=QDRANT_URL)
    vector_store = QdrantVectorStore(client=client, collection_name=COLLECTION)
    storage_context = StorageContext.from_defaults(vector_store=vector_store)

    docs = [
        Document(text="Karpenter Spot interruption SQS queue gracefully cordons and drains nodes within 2 minutes."),
        Document(text="VPC CNI Prefix Delegation assigns /28 IPv4 prefixes to increase m7i-flex.large pod capacity from 29 to 110."),
        Document(text="Istio STRICT mTLS enforces mutual TLS encryption across all sidecar-injected pods in the mesh.")
    ]
    index = VectorStoreIndex.from_documents(docs, storage_context=storage_context)
    print(f"Indexed {len(docs)} documents via LlamaIndex into Qdrant collection '{COLLECTION}'!", flush=True)
    return index

if __name__ == "__main__":
    run_llamaindex_qdrant_ingestion()
