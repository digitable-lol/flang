# Differential corpus of the type-theory checker (stages T1 and T2: `make check STAGE=t2`).
#   make corpus    regenerate flang/tt/tests/corpus/$(STAGE)/*.ttr from $(STAGE).terms (byte for byte)
#   make verdicts  ask the Lean kernel for every verdict, store them, regenerate
#   make check     run the Lean reader over the corpus and compare with `ожидается`
#   make check CHECKER='cmd {record}'   also run a second checker and compare
# The Lean reader is built by `make second-tt` in flang/proof/checker.
# The run is the plan «Корпус» of run-corpus.fscript (needs bootstrap/flang and jq).
# GAP: generate-records.py is not in git (the commit hook refuses new Python) and has no `.fscript`
# port yet; without a local copy `corpus` and `verdicts` stop with an explicit message.
STAGE = t1
SOURCE = ../tests/corpus/$(STAGE).terms
OUT = ../tests/corpus/$(STAGE)
VERDICTS = ../tests/corpus/$(STAGE)-lean-verdicts.tsv
SEED = 1
CHECKER =
FLANG = ../../../bootstrap/flang
run_corpus = e=$$(mktemp) && $(FLANG) io run-corpus.fscript --plan Корпус -- $(1) 2> "$$e" | jq -jr .result; \
	m=$$(grep '^{' "$$e" | jq -jr '.error // tostring'); rm -f "$$e"; [ -z "$$m" ] || { printf '%s' "$$m"; exit 1; }

corpus: generator
	python3 generate-records.py write $(SOURCE) $(OUT) --verdicts $(VERDICTS) --seed $(SEED)
verdicts: generator
	python3 generate-records.py write $(SOURCE) $(OUT) --verdicts /dev/null --seed $(SEED)
	@$(call run_corpus,$(OUT) --quiet --record-verdicts $(VERDICTS))
	python3 generate-records.py write $(SOURCE) $(OUT) --verdicts $(VERDICTS) --seed $(SEED)
check:
	@$(call run_corpus,$(OUT) --quiet $(if $(CHECKER),--checker '$(CHECKER)'))
generator:
	@test -f generate-records.py || { echo 'нет generate-records.py: генератор корпуса не в git и ещё не перенесён в .fscript'; exit 2; }
.PHONY: generator corpus verdicts check
