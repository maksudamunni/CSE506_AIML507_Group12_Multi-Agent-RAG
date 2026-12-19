# TRIO-Inspired Multi-Agent RAG for Multi-Hop QA

**Group {{GROUP}}** | CSE506 / AIML507 (AI506) midterm project | MSc in Artificial Intelligence and Machine Learning
**Repository:** {{REPO_URL}}
**Authors:** Fhamida Haque Bristy (2026-1-96-001), Maksuda Yasmin (2026-1-96-026)

A prompt-based, multi-agent Retrieval-Augmented Generation system, compared against conventional single-agent RAG on the
**same corpus, retriever, LLM and questions**. Inspired by *TRIO: Task Refinement with Individual Optimization for
Retrieval-Augmented Generation* (Y. Ren et al., Findings of EMNLP 2026, pp. 19765-19782,
<https://aclanthology.org/2026.findings-emnlp.937.pdf>).

## What the system does

```
question -> retrieve(question) -> Judge Agent: Sufficient? --yes--> Answer Agent -> answer + passage ids (or INSUFFICIENT)
                                      | no (at most 3 rounds)
                                      v
              Query Extension Agent writes ONE new keyword query -> retriever adds top-k chunks -> back to Judge
```

| Agent | Responsibility | Input | Output |
|---|---|---|---|
| Query Extension Agent | find what is *missing* | question + query pool + chunks | one new query, <= 8 keywords, not a duplicate |
| Judge Agent | decide when to stop retrieving | question + query pool + chunks | `Sufficient` / `Insufficient` |
| Answer Agent | grounded answer with citations | question + query pool + chunks | `ANSWER:` and `EVIDENCE: D1, D4`, or `INSUFFICIENT` |

A thin orchestrator routes messages and enforces limits (3 rounds, 20-chunk cap, de-duplication); every handoff is logged and shown by the demo.

| | TRIO paper | This project |
|---|---|---|
| Roles and loop | Query ext. -> retrieve -> judge -> answer, <= 3 rounds, <= 20 chunks | **Adopted** |
| Agent training | each agent trained (GRPO / SFT), 58-93 H100-hours | **Adapted**: no training, role-specialised prompts on one open LLM |
| Corpus | full Wikipedia | **Adapted**: pooled gold + distractor paragraphs of the selected questions |
| Answer format | short answer | **Extended**: answer + citations + explicit abstention |
| Evaluation | EM/F1 vs other methods | **Extended**: equal-budget baselines, faithfulness, citation precision, retrieval recall, latency/tokens, ablations, significance tests |

## Repository layout

```
README.md  requirements.txt  .env.example  Makefile  project_meta.yaml  configs/
src/trio_rag/       agents, retrieval, pipelines, LLM backends, metrics, evaluation, report generator, CLI
data/               sample data and download instructions (data/README.md); data/processed/ = sampled test set + corpus
evaluation/         test_questions.csv (questions + reference answers) and run_evaluation.py
results/main/       measured results: summary.md/json, tables, figure, per-question logs, agent traces, examples
demo/               sample inputs and outputs (full agent traces)
report/             Group<NN>_Report.pdf and source/ (LaTeX, generated text)
slides/             Group<NN>_Slides.pdf and .pptx, source/ (deck builder + filler)
tests/ scripts/ notebooks/ docs/
```

## Setup

```bash
git clone {{REPO_URL}} && cd $(basename {{REPO_URL}})
python -m venv .venv && source .venv/bin/activate        # Windows: .venv\Scripts\activate
pip install -r requirements.txt && pip install -e .
cp .env.example .env                                     # optional; the defaults need no keys
make test                                                # 17 offline unit tests
```

Dependencies are listed in `requirements.txt` (numpy, pyyaml, requests, sentence-transformers, torch, transformers,
accelerate, datasets, matplotlib, python-pptx, pypdf). A GPU with >= 10 GB (for example a Colab T4) is needed for the real run.

## Run

```bash
# 1. set group and github_url in project_meta.yaml
make data          # download + sample HotpotQA and 2Wiki -> data/processed/, evaluation/test_questions.csv
make index         # chunk (100 words, 1-sentence overlap) + embed with intfloat/e5-base-v2
make eval          # python evaluation/run_evaluation.py  -> results/main/
make report pdf    # report text from the measured results -> report/Group<NN>_Report.pdf
make slides        # slides/Group<NN>_Slides.pptx + .pdf
make demo-save     # demo/sample_inputs.txt and demo/sample_outputs/
make finalize verify
```
`make all` runs every step. Or run `notebooks/run_all_colab.ipynb` on Google Colab (T4 GPU). A single question:
`python -m trio_rag.cli ask "<question>" --system multi_agent` (or `--system baseline_k5`).

### LLM backends (`configs/*.yaml`)

| Situation | Setting |
|---|---|
| GPU >= 10 GB | `backend: hf`, `model: Qwen/Qwen3-4B-Instruct-2507`, `dtype: float16` (default; ~8 GB, transformers >= 4.51) |
| Ollama / vLLM / LM Studio | `--config configs/ollama.yaml` (key via `.env`, never in files) |
| Other model | `--set llm.model=<hub-id>` |

All agents and baselines share the same weights, greedy decoding and answer prompt.

## Evaluation

Systems: `baseline_k5` (one retrieval, top-5), `baseline_k20` (one retrieval, top-20: same maximum chunk budget as the
multi-agent system), `multi_agent`, and ablations `ablate_fixed1/2/3` (judge removed, N rounds always).
Metrics: exact match, token F1; faithfulness (LLM judge on cited passages, 20 judgments exported to
`results/main/faithfulness_audit.csv`); citation precision; gold-document recall of the context; latency, LLM calls,
rounds and tokens. 95 % bootstrap CIs, paired bootstrap and exact McNemar against each baseline.
Test questions never tune prompts (the 20 + 20 dev questions do). Results: `results/main/summary.md`.

## Sample inputs and outputs
`demo/sample_inputs.txt` and `demo/sample_outputs/` (baseline vs multi-agent traces for a success, a failure and an agreement case).

## Limitations
Prompted agents are weaker than the paper's trained agents; the corpus is a distractor-augmented pool, not full Wikipedia, so
absolute scores are not comparable with the paper; the faithfulness judge is an LLM; 50 test questions give wide intervals.
