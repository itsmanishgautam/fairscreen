# FairScreen

**An agentic LLM resume screener that audits itself for bias.**

> **Status: early development.** This repo currently holds the project spec and plan. No code or results yet. Every number that appears here later will come from a script in this repo, and anything not measured yet is marked TBD.

## What it does

A recruiter gives FairScreen a job description and a set of resumes. A team of AI agents parses the resumes, ranks the candidates against the job, and cites the exact resume evidence for every requirement.

A fairness auditor agent then reruns the ranking with only one signal changed: the candidate's name, gender cue, school tier or graduation year. It reports whether anyone's rank or score moved. No model version ships unless it passes this bias test, and that gate runs in CI.

## Why it exists

Most published studies of LLM hiring bias use private data that nobody can rerun. FairScreen's evaluation layer is an open, reproducible, matched-pair benchmark for demographic bias in LLM resume screening, with a one-command harness. The rest of the system is built on top of it.

## Data and ethics

- Built only on public datasets and synthetic identities.
- PII is scrubbed before anything else touches the data, and a test checks it.
- This is a research demo. It is **not** a hiring product and never processes real candidates. The upload API exists to demo the flow with synthetic resumes.
- All data lives in one **private** S3 bucket (never public; some dataset licenses forbid redistribution). Uploaded resumes are PII-scrubbed by the worker and the raw files are deleted, with a 1-day expiry rule as a backstop.
- Every stage reads storage from one setting, `FAIRSCREEN_DATA_URI`. It defaults to the local `data/` folder, so you can clone and run everything with no AWS account.

## Planned architecture

Production-shaped, dev-scale: the same pieces a real system uses (API, object storage, worker, IaC, CI gate), sized for one person and synthetic data.

**Data flow (dev scale):** public datasets → `make data` → `s3://<bucket>/raw/` (versioned, checksummed in a committed manifest) → pipeline → `interim/`, `processed/`. At screen time: client → `POST /screens` (FastAPI) → `screens/<id>/raw/` in S3 → worker parses, scrubs PII, deletes raw, scores → `screens/<id>/results.json` → `GET /screens/{id}`.

| Layer | What it includes |
|---|---|
| Data | Ingestion of public resumes and job postings into a private S3 bucket, PII scrubber, dbt models in DuckDB, S3 versioning + checksum manifest, data quality tests |
| Analytics | Dashboard and written findings: skill demand, salary bands, skill gaps, dataset composition |
| Classical ML | TF-IDF + logistic regression baseline, LightGBM, learning-to-rank match ranker, SHAP explanations |
| RAG + agents | Hybrid retrieval (BM25 + pgvector + reranker), Pydantic-validated LLM scoring with verified evidence, LangGraph agents: Parser, Ranker, Fairness Auditor, Copilot |
| Evaluation | Counterfactual twins, invariance test, score gap with bootstrap CIs, flip rate, impact ratio, NDCG@10, CI release gate |
| Fine-tuning | QLoRA SFT and DPO on an open 7–8B model, compared with base and API models |
| Deployment | Docker Compose, GitHub Actions, MLflow, S3 (least-privilege IAM), Terraform on AWS, vLLM serving, canary release |
| Monitoring | Prometheus, Grafana, Langfuse traces, data drift and fairness drift checks, SLOs |

## Roadmap

| Milestone | Dates | Outcome |
|---|---|---|
| M1 Data + classical ML | Dec 15 – Dec 31, 2026 | Pipeline, PII scrub, dbt, analytics dashboard, baselines |
| M2 RAG + agents (v0 demo) | Jan 1 – Jan 17, 2027 | Live demo, video |
| M3 Bias evaluation | Jan 18 – Jan 31, 2027 | Benchmark of 4+ open models and 1 API model |
| M4 Fine-tuning | Feb 1 – Feb 14, 2027 | QLoRA + DPO model, model card |
| M5 Deploy + monitoring | Feb 15 – Feb 28, 2027 | AWS, CI gate, canary, dashboards |
| M6 v1 + write-up | by Mar 7, 2027 | Polished docs, ADRs, blog post |

## Results

TBD. Results will appear here once the benchmark runs.

## Docs in this repo

- [`REQUIREMENTS.md`](REQUIREMENTS.md): full spec, with requirement IDs, priorities and acceptance criteria
- [`FAIRSCREEN_LEARNING_MAP.md`](FAIRSCREEN_LEARNING_MAP.md): concepts and tools behind each part of the system
- [`PROGRESS.md`](PROGRESS.md): build log and concepts learned
