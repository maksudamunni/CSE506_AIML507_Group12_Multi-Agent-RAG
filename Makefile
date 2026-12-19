PY ?= python
export PYTHONPATH := src
GROUP := $(shell $(PY) -c "import yaml;print(yaml.safe_load(open('project_meta.yaml'))['group'])")
HOT = hotpotqa=hf:hotpotqa/hotpot_qa:distractor:validation
WIKI = 2wiki=hf:Salesforce/ContextualBench:2WikiMultihopQA:dev

test:            ## offline unit tests
	$(PY) -m unittest discover -s tests -v

smoke:           ## offline plumbing check with BM25 + mock LLM (numbers are meaningless, never report them)
	$(PY) -m trio_rag.cli prepare --config configs/mock.yaml --source hotpotqa=data/sample/sample_hotpot.json
	$(PY) -m trio_rag.cli index   --config configs/mock.yaml
	$(PY) -m trio_rag.cli ask     --config configs/mock.yaml "In which city was the engineer whose company built the Eiffel Tower born?"
	$(PY) -m trio_rag.cli eval    --config configs/mock.yaml

data:            ## download + sample HotpotQA and 2Wiki; writes evaluation/test_questions.csv
	$(PY) -m trio_rag.cli prepare --source $(HOT) --source $(WIKI)

index:
	$(PY) -m trio_rag.cli index

eval:            ## full experiment (GPU): baselines, multi-agent, ablations, faithfulness judge
	$(PY) evaluation/run_evaluation.py

report:          ## generate report text, tables, examples and slide data from results/main
	$(PY) -m trio_rag.cli report

pdf:             ## compile report/source/main.tex -> report/Group<NN>_Report.pdf (needs LaTeX with IEEEtran, or use Overleaf)
	cd report/source && latexmk -pdf -interaction=nonstopmode main.tex
	cp report/source/main.pdf report/Group$(GROUP)_Report.pdf

slides:          ## fill the deck -> slides/Group<NN>_Slides.pptx and export slides/Group<NN>_Slides.pdf
	$(PY) slides/source/fill_deck.py results/main slides/source/template.pptx slides/Group$(GROUP)_Slides.pptx
	soffice --headless --convert-to pdf --outdir slides slides/Group$(GROUP)_Slides.pptx || echo "Export the PDF manually: PowerPoint > File > Export > PDF"

demo-save:       ## write demo/ sample inputs and outputs from the real run
	$(PY) scripts/save_demo.py

finalize:        ## put repository URL / group into README.md
	$(PY) scripts/finalize.py

verify:          ## fail if anything required is missing, misnamed, unfilled or secret
	$(PY) scripts/check_deliverables.py

all: data index eval report pdf slides demo-save finalize verify

demo:
	$(PY) -m trio_rag.cli ask "$(Q)"
