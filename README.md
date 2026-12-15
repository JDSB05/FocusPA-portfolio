# Focuspa: AI-assisted SOC for Windows logs

**Two local LLMs that find suspicious activity in Windows Sysmon logs and investigate it the way an analyst would.**

Built for my Master's in Computer Engineering (Polytechnic University of Viseu, 2026). Public-sector security teams get far more logs than they can read, so this project automates the first two jobs of a SOC analyst: spotting what looks wrong, then working out whether it really is an attack. Every model runs on-premises, so no log leaves the organization.

![Security dashboard](docs/img/dashboard.png)

## How it works

```
Sysmon logs ─► Elasticsearch ─► Stage 1: LogLLM detector ─► Stage 2: RCA investigator ─► Forensic report
                                 (is this window odd?)       (is it really an attack?)     (root cause, MITRE TTPs,
                                                                                            severity, mitigation)
```

| Stage 1: the detector | Stage 2: one investigation, with the evidence guard |
|---|---|
| ![Detector](docs/img/fig_detector.png) | ![Investigation flow](docs/img/fig_investigation.png) |

1. **Detection.** A fine-tuned **LogLLM** model (BERT + Llama-3-8B with LoRA, quantized to 4-bit) reads windows of 128 events per host and labels each one *normal* or *anomalous* in about 1.5 s per cycle.
2. **Investigation.** An agentic **Gemma 26B** model (via Ollama) gets each alert. It queries Elasticsearch and the policy store through **MCP tools** to correlate related events, then writes a JSON forensic report: whether an attack happened, the root-cause event, the MITRE ATT&CK techniques and the recommended mitigation.
3. **Triage UI.** A **Flask** web app where analysts review anomalies, track investigations, check compliance against internal policies (RAG over ChromaDB) and run the detection service.

## Results (LMD-2023 dataset)

| | |
|---|---|
| Detector F1 on the fixed test set (5,160 windows) | **96.3%** (specificity 98.9%) |
| Real attacker actions confirmed by the investigator | **97.2%** |
| Investigator precision after auditing the dataset's label errors | **99.7%** |
| 4-bit vs 16-bit detector | same F1 (±0.04 pts) with **60% less GPU memory** |
| Continuous 6 h 45 min run | 739 investigations, ~26 s each; the queue never grew |

Not every result was positive, and I reported the negative ones too. On LMD-2023 the detector does not generalize to a machine it has never seen. I traced the cause to the dataset itself: each machine holds almost only one class, so the model learns *which machine* it is looking at. On DARPA OpTC, where every machine has both benign and attack activity, I retrained the detector with labels produced by the investigator, with no human labeling. There it **beats the best training-free baseline on every held-out machine**:

![Leave-one-host-out on OpTC](docs/img/fig_generalization.png)

## Screenshots

| Anomaly triage | Investigation with RCA report |
|---|---|
| ![Anomalies](docs/img/anomalies.png) | ![Investigation](docs/img/investigation.png) |

*The screenshots use fictitious demo data.*

## Tech stack

| Area | Technologies |
|---|---|
| **ML / AI** | PyTorch, Hugging Face Transformers, PEFT/LoRA, bitsandbytes (NF4), Ollama, Model Context Protocol (MCP), RAG with ChromaDB and sentence-transformers |
| **Backend** | Python, Flask, SQLAlchemy, PostgreSQL, Elasticsearch |
| **Ops** | Docker Compose with GPU passthrough, tested on a single RTX 5090 (both models share 32 GB of VRAM) |

## Run it

```bash
cp app/.env.example app/.env      # set SECRET_KEY, ADMIN_PASSWORD, POSTGRES_PASSWORD
docker compose up -d --build      # Flask, MCP server, detector daemon, Ollama and the data services
```

The model weights (Llama-3-8B, BERT, Gemma) are not included; see [docs/TECHNICAL.md](docs/TECHNICAL.md) for the full setup, architecture, the evaluation method and known pitfalls.

## Author

**Jesús Manuel dos Santos Betancourt**, Polytechnic University of Viseu.
Builds on [LogLLM](https://arxiv.org/abs/2411.08561) (Guan et al., 2024) and the [LMD-2023](https://doi.org/10.1007/s10207-023-00725-8) dataset (Smiliotopoulos et al., 2023).
