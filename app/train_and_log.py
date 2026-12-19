import os, mlflow, mlflow.sklearn
from sklearn.datasets import make_classification
from sklearn.ensemble import RandomForestClassifier
from sklearn.metrics import accuracy_score

mlflow.set_tracking_uri(os.getenv("MLFLOW_TRACKING_URI", "http://mlops.svc"))
mlflow.set_experiment("eks-fraud-detection-prod")

with mlflow.start_run():
    X, y = make_classification(n_samples=1000, n_features=10, random_state=42)
    clf = RandomForestClassifier(n_estimators=50, max_depth=5, random_state=42).fit(X, y)
    acc = accuracy_score(y, clf.predict(X))
    mlflow.log_param("n_estimators", 50)
    mlflow.log_metric("train_accuracy", acc)
    mlflow.sklearn.log_model(clf, artifact_path="model", registered_model_name="FraudDetector")
    print(f"Logged model to MLflow + S3 with accuracy={acc:.4f}", flush=True)
