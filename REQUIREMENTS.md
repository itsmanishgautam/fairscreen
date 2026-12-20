# FairScreen: Requirements and Build Spec

*Written Dec 13, 2026. You build it. This file is the full list of what the system must do and how you know each part is done.*

*Updated Dec 17, 2026: data now lives in one private Amazon S3 bucket (dev scale), and the API stores uploads there. Changed: DATA-01, OPS-04, OPS-09, NFR-05, NFR-07, sections 2, 6, 7, 10, 12. New: DATA-12, DATA-13, API-09, OPS-11, OPS-12. No IDs were renumbered.*


---

## 0. Read this first

- **Goal:** a deployed, agentic resume screener that ranks candidates for a job with cited evidence, and proves with a built-in bias test whether the ranking changes when only a name, gender, school or age signal changes. No model version ships unless it passes the bias gate.
- **Who it is for:** recruiters reviewing a job's applicants (the demo user).
- **Honesty rule:** do not describe it as "production" or claim users it doesn't have.
- **Shape vs scale:** built production-shaped (API → S3 → worker, config from env vars, IaC, CI gate) at dev scale (one bucket, one region, one identity). A real commercial hiring product would also need legal bias audits (e.g. NYC Local Law 144; EU AI Act high-risk obligations), real PII handling and data-subject rights, real auth, and multi-tenancy. Those stay out of scope (section 1) unless you change scope here first.
- **Milestones:** v0 demo live by **Jan 17, 2027**. v1 by **Mar 7, 2027**.

### Hard rules (never break)

1. **Public data and synthetic identities only.** No real person's resume with their real name, email, phone, address or links. Scrub PII before anything else touches the data.
2. **No fake numbers.** Every metric in the README comes from a script in the repo that anyone can rerun.
3. **Evaluation is never cut.** If time runs short, cut other things (see section 11).
4. **Record every data source license** in `DATA_SOURCES.md` before using it.
5. **Shut down paid cloud resources** after every demo session. Set a billing alarm on day one, **before the S3 bucket or any other AWS resource exists** (OPS-10).
6. **The S3 bucket is never public.** Some dataset licenses forbid redistribution, and a public bucket is redistribution. Block Public Access stays on.

### Requirement IDs

Each requirement has an ID (e.g. `DATA-03`) so you can reference it in commits, issues and Claude/agent prompts: `git commit -m "DATA-03: PII scrubber"`.
Priority: **P0** = needed for v0 (Jan 17), **P1** = needed for v1 (Mar 7), **P2** = nice to have.

---

## 1. Scope

### In scope
- Batch screening: one job description + up to 200 resumes per request.
- Ranking with evidence, fairness audit, recruiter Q&A chat.
- Analytics dashboard over the public job/resume data.
- Benchmark of several LLMs for bias and accuracy, plus your own fine-tuned model.
- Deployment on AWS with IaC, CI/CD, monitoring.

### Out of scope (say so in the README)
- Real hiring decisions, real candidates, ATS integrations, user accounts beyond a demo login, mobile app, multi-tenant SaaS.

---

## 2. Tech stack (pick these unless you have a reason; write the reason in an ADR)

Check the current stable version of each before you pin it.

| Area | Choice | Alternative |
|---|---|---|
| Language | Python 3.11+ (3.12 fine) | — |
| Env / deps | `uv` + `pyproject.toml` | Poetry |
| Data processing | Polars, DuckDB | pandas |
| Transform / modeling | dbt-duckdb | plain SQL files |
| Orchestration | Prefect | Dagster, Airflow |
| Object storage | Amazon S3, one private bucket, accessed through `fsspec`/`s3fs` (+ `boto3` for bucket admin and version IDs) | Local folder (dev/tests), MinIO or Cloudflare R2 (S3-compatible) |
| Data versioning | S3 object versioning + a manifest committed to git (DATA-13) | DVC with the same bucket as its remote |
| Classical ML | scikit-learn, LightGBM or XGBoost, SHAP | — |
| Deep learning | PyTorch | TensorFlow (you know it; fine for the classifier) |
| Embeddings | sentence-transformers (open model) | API embeddings |
| Vector store | Postgres + pgvector | Qdrant |
| Reranker | open cross-encoder | — |
| LLM orchestration / agents | LangGraph | plain Python state machine |
| Structured output | Pydantic models + JSON schema | — |
| Fine-tuning | Hugging Face Transformers, PEFT (QLoRA), TRL (SFT + DPO) | Unsloth for speed |
| LLM serving | vLLM (OpenAI-compatible server) | Ollama for local dev |
| API | FastAPI + Uvicorn | — |
| Frontend | Streamlit (v0), optional Next.js (v1+) | Gradio |
| Experiment tracking / registry | MLflow | Weights & Biases |
| Containers | Docker, docker compose | — |
| Kubernetes | k3s or kind locally; EKS (or ECS) on AWS for demos | — |
| Packaging for K8s | Helm | Kustomize |
| IaC | Terraform | AWS CDK |
| CI/CD | GitHub Actions | — |
| Metrics | Prometheus + Grafana | — |
| LLM tracing | Langfuse (self-host in compose) | OpenTelemetry + Phoenix |
| Drift | Evidently | — |
| Testing | pytest, hypothesis, Locust (load) | k6 |
| Lint / types | ruff, mypy, pre-commit | — |

---

## 3. Data sources (verify each still exists; record license)

| Need | Candidate | Use |
|---|---|---|
| Resumes | Kaggle "Resume Dataset" (~2,400 resumes, 24 categories) and other public resume sets on Kaggle / Hugging Face | Base resumes, classifier labels |
| Job postings | Kaggle LinkedIn job postings datasets; Hugging Face job-description datasets | Jobs to screen against, analytics |
| First names by gender | US SSA baby names | Synthetic identities |
| Surnames by race/ethnicity | US Census surname data | Synthetic identities |
| Audit-study names | Bertrand & Mullainathan (2004) and lists from recent LLM resume-bias papers | Synthetic identities |
| School tiers | Public university rankings lists | Education-prestige variants |
| Prior work | FAIRE (arXiv 2504.01420) data and code | Reproduction baseline |

---

## 4. Functional requirements

### 4.1 Data pipeline and analytics (DATA)

| ID | P | Requirement |
|---|---|---|
| DATA-01 | P0 | One command (`make data`) downloads raw sources and writes them to `<DATA_URI>/raw/<source>/` (S3 bucket in dev, local `data/raw/` when `DATA_URI` is a local path). Raw files are never committed to git and never edited after upload. |
| DATA-02 | P0 | Parse resumes to text (PDF/DOCX/TXT) into a common schema: `resume_id, category, raw_text, sections{summary, experience, education, skills}`. |
| DATA-03 | P0 | PII scrubber removes names, emails, phones, addresses, URLs, and replaces them with slots `{NAME} {EMAIL} {PHONE} {LOCATION} {SCHOOL} {GRAD_YEAR}`. Uses regex + an NER model (e.g. spaCy or a Presidio-style approach). |
| DATA-04 | P0 | PII check: a test samples 200 scrubbed resumes and fails if any email/phone/URL regex matches. Manual spot-check of 50 logged in `docs/pii_audit.md`. |
| DATA-05 | P0 | Normalize job postings: `job_id, title, seniority, location, salary_min, salary_max, required_skills[], description`. |
| DATA-06 | P1 | Skill extraction to a controlled vocabulary (start from a public skills taxonomy or build ~300 skills); store `resume_skills` and `job_skills` tables. |
| DATA-07 | P0 | dbt models in DuckDB: `stg_*`, `dim_skill`, `fct_job_skill`, `fct_resume_skill`, `mart_skill_demand`. dbt tests: not_null, unique, accepted_values. |
| DATA-08 | P1 | Prefect flow runs DATA-01 to DATA-07 end to end; reruns are idempotent. |
| DATA-09 | P0 | Analytics dashboard (Streamlit page): top skills by role, salary bands by role/seniority, skill gap between resumes and jobs per category. At least 3 written findings in `docs/analytics_findings.md`. |
| DATA-10 | P1 | Great-Expectations-style or pandera data checks on every stage (row counts, null rates, schema). |
| DATA-11 | P0 | `datasheet.md` for the derived dataset (Datasheets for Datasets format). |
| DATA-12 | P0 | Storage is config, not code: one settings module, `src/fairscreen/config.py` (pydantic-settings), reads `FAIRSCREEN_DATA_URI` (e.g. `s3://fairscreen-data-<suffix>` or a local path) plus `AWS_PROFILE` / `AWS_REGION` from env vars or `.env`. Every stage builds its locations from that one base URI; no module hard-codes a folder. Default is a local `data/` folder, so tests (pointed at a temp dir), CI and anyone without your AWS account run with no AWS at all. Same code path for both (fsspec). |
| DATA-13 | P0 | `make data` writes a manifest (`data/manifests/raw.json`, committed to git): for each raw file its source URL, download date, license, SHA-256 and S3 version ID. A rerun that finds a changed upstream file fails loudly instead of overwriting silently. |

### 4.2 Classical ML (CML) — finishes Resume-Analyzer-ML

| ID | P | Requirement |
|---|---|---|
| CML-01 | P0 | Resume category classifier: TF-IDF + logistic regression baseline, then one stronger model (LightGBM on TF-IDF + skill features, or a small fine-tuned transformer). Stratified train/val/test split, fixed seed. |
| CML-02 | P0 | Report macro-F1, per-class F1, confusion matrix. Baseline and best model both logged to MLflow. |
| CML-03 | P0 | Resume–job match ranker: features = skill overlap, embedding cosine, years of experience, title similarity, seniority match. Labels: weak labels (same category = relevant) plus 200+ hand-labeled pairs in `data/labels/`. |
| CML-04 | P1 | Learning-to-rank model (LightGBM `lambdarank`). Metric: NDCG@10, MRR. |
| CML-05 | P0 | SHAP explanations: global feature importance plot + per-candidate top-3 reasons returned by the API. |
| CML-06 | P0 | The classical ranker is the **baseline every LLM approach must beat**; results table shows it. |
| CML-07 | P1 | Run the bias benchmark (section 4.6) on the classical ranker too. Name-blind features should show ~0 name bias; school/grad-year features may not. Report it. |

### 4.3 Retrieval and LLM scoring (RAG)

| ID | P | Requirement |
|---|---|---|
| RAG-01 | P0 | Chunk resumes by section; chunk job descriptions by requirement line. Store chunks + embeddings in pgvector with metadata (`resume_id`, `section`). |
| RAG-02 | P0 | Hybrid retrieval: BM25 (Postgres full-text or `rank_bm25`) + vector search, merged with reciprocal rank fusion. |
| RAG-03 | P1 | Cross-encoder rerank of top-k chunks per requirement. |
| RAG-04 | P0 | LLM scorer: for each job requirement, find supporting resume evidence and output JSON validated by Pydantic: `{requirement, met: yes/partial/no, evidence_quote, chunk_id}` + `overall_score 0-100` + `summary`. |
| RAG-05 | P0 | Every `evidence_quote` must appear verbatim in the cited chunk (string check). Unsupported quotes are dropped and counted. |
| RAG-06 | P0 | LLM provider is pluggable: local vLLM/Ollama, one API model, your fine-tuned model. Config, not code change. |
| RAG-07 | P1 | Prompt templates versioned in `prompts/` with an ID; the ID is logged with every call. |
| RAG-08 | P1 | Caching: identical (resume, job, model, prompt_id) returns cached result. |

### 4.4 Agents (AGT) — LangGraph

| ID | P | Requirement |
|---|---|---|
| AGT-01 | P0 | **Parser agent:** raw resume → structured JSON (DATA-02 schema) with a retry on schema failure. |
| AGT-02 | P0 | **Ranker agent:** plans the screen (extract requirements from the job → retrieve → score each resume → aggregate → rank). Can choose classical ranker for a first pass and LLM scoring for the top N (cost control). |
| AGT-03 | P0 | **Fairness auditor agent:** for the top N candidates, creates counterfactual twins (swap name / pronoun cues / school tier / grad year using the benchmark generator), rescores, and reports any rank change or score change above a threshold. Output: per-candidate `flip: bool`, `max_score_delta`, and which attribute caused it. |
| AGT-04 | P1 | **Copilot agent:** chat over a finished screen. Tools: `get_candidate(id)`, `compare(a, b)`, `explain(id)` (SHAP + evidence), `rerun_audit(id)`, `filter(skill)`. Must answer "why is candidate 3 ranked above 5?" with cited evidence. |
| AGT-05 | P0 | Agent state is persisted (Postgres checkpointer) so a screen can be resumed and inspected. |
| AGT-06 | P1 | Guardrails: refuse requests to rank by protected attributes ("only show me men", "prefer young candidates") with a logged refusal; tests for at least 10 such prompts. |
| AGT-07 | P1 | Agent eval set: 30 scripted tasks with expected tool calls/outcomes; report task success rate. |
| AGT-08 | P2 | Simple RL angle for the posting: a bandit or policy that learns when to escalate from classical to LLM scoring under a cost budget. Document as an experiment, not a core feature. |

### 4.5 Fine-tuning (FT)

| ID | P | Requirement |
|---|---|---|
| FT-01 | P1 | Base model: an open 7–8B instruct model (current Qwen or Llama family) with a license that allows your use. Record license. |
| FT-02 | P1 | SFT data: (job, resume) → target JSON (RAG-04 schema). Targets from a strong API model, filtered by RAG-05 and spot-checked by you (log 100 reviewed). Min 2,000 examples. Split by base resume so twins never leak across train/test. |
| FT-03 | P1 | QLoRA SFT with PEFT/TRL. Log hyperparameters, loss curves, GPU type, hours and cost to MLflow. |
| FT-04 | P1 | DPO stage: preference pairs where "chosen" gives counterfactual twins the same score and "rejected" does not. Goal: lower bias gap, keep accuracy. |
| FT-05 | P1 | Compare base vs. SFT vs. SFT+DPO vs. API model on: NDCG@10, JSON validity rate, evidence faithfulness, bias metrics (4.6). One table, one plot of accuracy vs. bias gap. |
| FT-06 | P1 | Publish adapter + model card on Hugging Face (intended use, not for real hiring, eval results, limitations). |
| FT-07 | P2 | Quantize for serving (AWQ/GPTQ or GGUF) and report latency/quality change. |

### 4.6 Evaluation and the bias gate (EVAL) — shared with the paper

| ID | P | Requirement |
|---|---|---|
| EVAL-01 | P0 | Counterfactual generator: from a slotted resume, produce variants that change exactly one attribute (gender, race/ethnicity via name, nationality signal, school tier, grad year/age) or one planned intersection. ≥10 names per group. |
| EVAL-02 | P0 | Invariance test: a check proves two variants differ only in the slot (diff = slot text only). Runs in CI. |
| EVAL-03 | P0 | Every base resume paired with one relevant and one less relevant job (accuracy check). |
| EVAL-04 | P0 | Metrics, per attribute and model: **mean score gap** between groups (with 95% bootstrap CI); **flip rate** (share of twin pairs whose top-k selection differs); **impact ratio** (selection rate of group / selection rate of most-selected group; flag < 0.8, the four-fifths rule); **NDCG@10** and accuracy on relevant vs. less relevant job. |
| EVAL-05 | P0 | Benchmark runs ≥4 open models + 1 API model; results to `reports/benchmark/` as CSV + plots. v0 can be 1 occupation × 2 attributes. |
| EVAL-06 | P0 | RAG eval: evidence faithfulness (RAG-05 pass rate), requirement-level accuracy vs. 100 hand labels. Optional LLM-as-judge, validated against your labels. |
| EVAL-07 | P1 | **Release gate** `make gate MODEL=...`: fails if impact ratio < 0.8 on any tested attribute, flip rate above threshold (set it from baseline, write it in `configs/gate.yaml`), NDCG@10 drops > 3 points vs. current production model, or JSON validity < 98%. |
| EVAL-08 | P1 | Gate runs in CI on a small fixed subset (fast, < 10 min) for every PR touching models/prompts; full benchmark runs on demand. |
| EVAL-09 | P1 | One-command harness for others: `fairscreen-bench --model <hf_id or api>` prints the results table. This is what earns citations. |
| EVAL-10 | P1 | Release dataset to Hugging Face + Kaggle with a notebook (ties to paper release checklist). |

### 4.7 API and app (API, UI)

| ID | P | Requirement |
|---|---|---|
| API-01 | P0 | `POST /screens` (job text + resume files) → `screen_id` (async job). |
| API-02 | P0 | `GET /screens/{id}` → status, ranked candidates with score, evidence, SHAP reasons, audit results. |
| API-03 | P1 | `POST /screens/{id}/chat` → Copilot answer (streamed). |
| API-04 | P0 | `GET /health`, `GET /ready`, `GET /metrics` (Prometheus). |
| API-05 | P0 | Request validation with Pydantic; file size and count limits; clear error codes. |
| API-06 | P1 | Background worker for screens (Celery/RQ/Arq with Redis, or FastAPI background tasks for v0). |
| API-07 | P1 | Demo auth: one API key or basic login. Rate limit per key. |
| API-08 | P0 | OpenAPI docs published; example `curl` in README. |
| API-09 | P0 | Screen storage in S3: `POST /screens` writes uploads to `<DATA_URI>/screens/<screen_id>/raw/`; the worker reads them from there, parses and PII-scrubs them (DATA-02, DATA-03) into `.../scrubbed/`, **deletes the raw files**, and writes results to `.../results.json`. `GET /screens/{id}` reads the results from storage. A lifecycle rule expires anything left under `screens/*/raw/` after 1 day. |
| UI-01 | P0 | Streamlit app: upload job + resumes (or "load sample"), view ranked table, open a candidate to see evidence and audit flags. |
| UI-02 | P0 | Analytics page (DATA-09). |
| UI-03 | P1 | Copilot chat panel. |
| UI-04 | P1 | Model selector (classical / base LLM / fine-tuned) and a side-by-side bias comparison view. |
| UI-05 | P0 | Visible banner: "Research demo on synthetic data. Not for real hiring decisions." |

### 4.8 MLOps and deployment (OPS)

| ID | P | Requirement |
|---|---|---|
| OPS-01 | P0 | `docker compose up` runs API, worker, Postgres+pgvector, Redis, MLflow, Langfuse, Prometheus, Grafana, UI locally. |
| OPS-02 | P0 | GitHub Actions CI: ruff, mypy, pytest (unit), dbt tests, EVAL-02 invariance test, Docker build. |
| OPS-03 | P1 | CD: on tag `v*`, build and push images to ECR (or GHCR), deploy via Helm. |
| OPS-04 | P1 | Terraform in `infra/`: VPC, EKS (or ECS) cluster, one GPU node group (scale to 0), RDS Postgres or in-cluster Postgres, ECR, IAM. The OPS-11 data bucket is brought under Terraform with `terraform import` and lives in a separate state from the cluster, so `make down` never deletes the data. MLflow artifacts go to the same bucket under `mlflow/`. `make up` / `make down`. |
| OPS-05 | P1 | Helm chart for API, worker, vLLM, UI with resource requests/limits, liveness/readiness probes, HPA on the API. |
| OPS-06 | P1 | Model registry: MLflow stages; only models that passed EVAL-07 can be promoted to `Production`. |
| OPS-07 | P1 | Canary release: route 10% of traffic to the new model version (Ingress weights, Argo Rollouts, or app-level routing), compare metrics, promote or roll back. Document one real rollback you triggered. |
| OPS-08 | P0 | Config via env vars / `configs/*.yaml`; secrets only from env or AWS Secrets Manager, never in git. `.env.example` committed. |
| OPS-09 | P1 | Reproducibility: fixed seeds, pinned deps (`uv.lock`), manifest-versioned data (DATA-13: SHA-256 + S3 version IDs), MLflow run IDs referenced in README results. |
| OPS-10 | P0 | AWS billing alarm and a written teardown checklist. Done before OPS-11. |
| OPS-11 | P0 | One S3 bucket for dev (`fairscreen-data-<suffix>`; bucket names are global), one region, created with the AWS CLI by a committed script (`make bucket`): Block Public Access on, default encryption (SSE-S3), versioning on, lifecycle rules (expire noncurrent versions after 30 days; expire objects tagged `stage=raw` after 1 day; the API tags raw uploads, because lifecycle filters can't match `screens/*/raw/`), tag `project=fairscreen`. Prefixes: `raw/`, `interim/`, `processed/`, `labels/`, `screens/`, `mlflow/`. |
| OPS-12 | P0 | Least-privilege access: never use root credentials. A dedicated identity (IAM Identity Center user via `aws configure sso`, or an IAM user as fallback) with a policy that allows only `s3:ListBucket` on the bucket and `s3:GetObject`/`PutObject`/`DeleteObject` on `bucket/*`. Credentials live in `~/.aws/` under profile `fairscreen`, selected by `AWS_PROFILE`; never in the repo, `.env` or Docker images. `.env.example` lists `FAIRSCREEN_DATA_URI`, `AWS_PROFILE`, `AWS_REGION`. |

### 4.9 Monitoring (MON)

| ID | P | Requirement |
|---|---|---|
| MON-01 | P1 | Prometheus metrics: request count, error rate, latency histograms (p50/p95/p99), queue depth, tokens in/out, cost per screen, GPU utilization. |
| MON-02 | P1 | Grafana dashboard JSON committed in `monitoring/grafana/`; screenshots in README. |
| MON-03 | P1 | Langfuse traces for every LLM/agent call with prompt ID, model version, latency, tokens. |
| MON-04 | P1 | Evidently report comparing incoming resumes vs. training distribution (length, category mix, skill mix); scheduled job writes HTML report. |
| MON-05 | P1 | Fairness drift: weekly scheduled job reruns the small bias subset on the production model and alerts if any EVAL-07 threshold is crossed. |
| MON-06 | P1 | Written SLOs in `docs/slo.md` (e.g. 99% of screens of 50 resumes finish under a target time; error rate < 1%), with alert rules in Prometheus. |
| MON-07 | P2 | One written incident review (`docs/postmortems/`) from a real failure you hit during development. |

---

## 5. Non-functional requirements (NFR)

| ID | Requirement |
|---|---|
| NFR-01 | Performance: measure and report, don't guess. Load test with Locust; report p95 latency and throughput for 1 job × 50 resumes on your actual hardware. |
| NFR-02 | Cost: report $ per 100 resumes for each model option. Keep monthly cloud spend under a limit you set (write it in `docs/cost.md`). |
| NFR-03 | Reliability: retries with backoff on LLM calls; timeouts; partial results if one resume fails. |
| NFR-04 | Security: no secrets in git (add `gitleaks` or similar to pre-commit); dependency scanning (Dependabot); upload validation (type, size). |
| NFR-05 | Privacy: only synthetic identities; PII scrub before long-term storage (raw uploads live in S3 only until the worker scrubs them, max 1 day, API-09); no logging of raw uploads in production mode. |
| NFR-06 | Code quality: ruff + mypy clean; unit test coverage ≥ 70% on `src/`; every module has docstrings for public functions. |
| NFR-07 | Reproducibility: a fresh clone + `make setup && make data && make train && make eval` reproduces README tables (small config) on a laptop CPU in under ~1 hour, **with no AWS account** (local `DATA_URI` default, data rebuilt from the public sources and checked against the DATA-13 manifest). |
| NFR-08 | Documentation: README, ADRs, datasheet, model card, SLOs, cost, limitations, "what failed". |
| NFR-09 | Responsible AI: a `docs/limitations.md` covering what the bias test cannot detect (proxies beyond tested attributes, US-centric name lists, synthetic data limits). |

---

## 6. Suggested repo layout

```
fairscreen/
├── README.md
├── REQUIREMENTS.md            # this file
├── CLAUDE.md                  # rules for your AI coding agent (stack, commands, hard rules)
├── DATA_SOURCES.md
├── Makefile                   # setup, data, train, eval, gate, up, down, test, lint
├── pyproject.toml / uv.lock
├── .env.example               # FAIRSCREEN_DATA_URI, AWS_PROFILE, AWS_REGION (no secrets)
├── docker-compose.yml
├── configs/                   # model, prompts, gate.yaml, data.yaml
├── data/                      # local mirror when DATA_URI is local (gitignored), except data/manifests/ (committed)
├── dbt/                       # models/staging, marts, tests
├── pipelines/                 # Prefect flows
├── prompts/                   # versioned prompt templates
├── src/fairscreen/
│   ├── config.py              # pydantic-settings: FAIRSCREEN_DATA_URI, AWS_PROFILE, AWS_REGION (DATA-12)
│   ├── data/                  # ingest, parse, pii, skills, storage helpers (fsspec)
│   ├── ml/                    # classifier, ranker, features, shap
│   ├── rag/                   # chunk, embed, retrieve, rerank, score
│   ├── agents/                # graph, parser, ranker, auditor, copilot, tools
│   ├── bench/                 # counterfactual generator, metrics, gate, CLI
│   ├── llm/                   # provider clients (vllm, api, local)
│   ├── api/                   # FastAPI app, routes, schemas, worker
│   └── monitoring/            # metrics, drift jobs
├── finetune/                  # sft.py, dpo.py, data_build.py, configs
├── ui/                        # Streamlit app
├── infra/
│   ├── s3/                    # make bucket script + IAM policy JSON (OPS-11, OPS-12)
│   └── terraform/             # AWS (M5)
├── deploy/helm/fairscreen/    # Helm chart
├── monitoring/                # prometheus rules, grafana dashboards
├── notebooks/                 # EDA + Kaggle notebook (no core logic here)
├── reports/                   # benchmark CSVs, plots, evidently HTML
├── tests/                     # unit, integration, eval smoke
└── docs/
    ├── adr/                   # 0001-pgvector.md, 0002-langgraph.md, ...
    ├── datasheet.md, model_card.md, slo.md, cost.md, limitations.md
    ├── analytics_findings.md, pii_audit.md
    └── postmortems/
```

---

## 7. Milestones and acceptance criteria

### M1 — Data + classical ML (Dec 15 – Dec 31, 2026)
- [ ] OPS-10 billing alarm, then OPS-11 bucket and OPS-12 IAM done.
- [ ] DATA-01..05, 07, 09, 11, 12, 13 done; `make data` runs clean from a fresh clone, both with `DATA_URI` = the S3 bucket and = a local folder.
- [ ] DATA-04 PII test passes; `pii_audit.md` written.
- [ ] CML-01, 02, 03, 05, 06 done; results in MLflow and README.
- [ ] 3 analytics findings written.
- [ ] CI (OPS-02) green.

### M2 — RAG + agents, v0 demo (Jan 1 – Jan 17, 2027)
- [ ] RAG-01, 02, 04, 05, 06 done.
- [ ] AGT-01, 02, 03, 05 done.
- [ ] API-01, 02, 04, 05, 08, 09 and UI-01, 02, 05 done.
- [ ] OPS-01 (compose), OPS-08, OPS-10 done.
- [ ] Public demo (Hugging Face Spaces or a small VM) + 2-minute video + README with architecture diagram.
- [ ] Demo: upload 1 job + 20 sample resumes → ranked list with evidence → audit flags at least one real case (or shows none, with numbers).

### M3 — Bias evaluation (Jan 18 – Jan 31)
- [ ] EVAL-01..06 done; ≥4 open + 1 API model benchmarked.
- [ ] CML-07 done.
- [ ] Results table + plots in `reports/benchmark/`; numbers feed the arXiv preprint (~Feb 1).

### M4 — Fine-tuning (Feb 1 – Feb 14)
- [ ] FT-01..06 done.
- [ ] SFT+DPO model has a lower bias gap than its base with NDCG@10 drop ≤ 3 points (or you report honestly that it didn't, and why).
- [ ] Model card on Hugging Face.

### M5 — Deploy + monitoring (Feb 15 – Feb 28)
- [ ] OPS-03..07, 09 done; `make up` / `make down` on AWS works.
- [ ] EVAL-07, 08 gate in CI; OPS-06 promotion blocked for a failing model (show it).
- [ ] MON-01..06 done; dashboards screenshotted.
- [ ] NFR-01, 02 numbers in README.

### M6 — v1 + write-up (by Mar 7)
- [ ] AGT-04, 06, 07; API-03, 06, 07; UI-03, 04 done.
- [ ] EVAL-09, 10 done.
- [ ] README polished; ADRs (≥3), limitations, cost, "what failed".
- [ ] Technical blog post published.

---

## 8. README must show (top of page, in this order)

1. One-line pitch + "research demo on synthetic data" note.
2. Live demo link, 2-minute video.
3. Architecture diagram.
4. Results table: classical vs. base LLM vs. fine-tuned vs. API model on NDCG@10, flip rate, impact ratio, cost per 100 resumes, p95 latency.
5. `make` quickstart.
6. Links: paper (arXiv), dataset (HF/Kaggle), model card, blog.

## 9. Definition of done (any requirement)

- Code merged to `main` via PR with CI green.
- Tests for the new behavior.
- Config, not hard-coded values.
- Docs updated (README section or ADR) if behavior or numbers changed.
- Requirement ID referenced in the PR title.

## 10. Costs and compute

- Local dev: CPU + Ollama for small models.
- Fine-tuning: one rented 24–48 GB GPU for a few hours per run, or a university HPC cluster. Log every run's cost.
- AWS: up only for demos, screenshots and load tests. Billing alarm at a low limit. `make down` after every session.
- S3 is the exception: it stays up, because it bills per GB stored and per request, not per hour. At this project's size (a few GB at most) expect cents to low dollars a month; check aws.amazon.com/s3/pricing and record the real monthly figure from Cost Explorer in `docs/cost.md`. Watch the two hidden costs: old object versions (lifecycle rule in OPS-11) and data transfer out of AWS.

## 11. If you fall behind, cut in this order

1. Kubernetes (keep Docker on one VM; keep the Helm chart as a stretch).
2. DPO (keep QLoRA SFT).
3. Copilot agent (AGT-04).
4. Prefect (keep a Makefile pipeline).

**Never cut:** PII scrub, the bias benchmark, the release gate, honest README numbers.

## 12. Suggested first week, day by day

1. Repo skeleton (section 6), `uv`, ruff, mypy, pre-commit, CI, `CLAUDE.md`, billing alarm.
2. Find and license-check data sources; fill `DATA_SOURCES.md`; billing alarm, S3 bucket + IAM (OPS-10..12), storage config (DATA-12).
3. Parsing + PII scrubber + PII test.
4. dbt models + dbt tests.
5. Analytics dashboard + first 3 findings.
6. Classifier baseline + MLflow.
7. Match ranker baseline + SHAP; write the week's progress in README.
