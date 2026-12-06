# Differential corpus of the type-theory checker (stages T1 and T2: `make check STAGE=t2`).
#   make corpus    regenerate flang/tt/tests/corpus/$(STAGE)/*.ttr from $(STAGE).terms (byte for byte)
#   make verdicts  ask the Lean kernel for every verdict, store them, regenerate
#   make check     run the Lean reader over the corpus and compare with `ожидается`
#   make check CHECKER='cmd {record}'   also run a second checker and compare
# The Lean reader is built by `make second-tt` in flang/proof/checker.
# GAP: generate-records.py and run-corpus.py are not in git (the commit hook refuses new Python)
# and have no `.fscript` port yet; without local copies every target stops with this message.
STAGE = t1
SOURCE = ../tests/corpus/$(STAGE).terms
OUT = ../tests/corpus/$(STAGE)
VERDICTS = ../tests/corpus/$(STAGE)-lean-verdicts.tsv
SEED = 1
CHECKER =
SCRIPTS = generate-records.py run-corpus.py
MISSING = $(filter-out $(wildcard $(SCRIPTS)),$(SCRIPTS))

scripts:
	@test -z '$(MISSING)' || { echo 'нет $(MISSING): скрипты корпуса не в git и ещё не перенесены в .fscript'; exit 2; }

corpus: scripts
	python3 generate-records.py write $(SOURCE) $(OUT) --verdicts $(VERDICTS) --seed $(SEED)
verdicts: scripts
	python3 generate-records.py write $(SOURCE) $(OUT) --verdicts /dev/null --seed $(SEED)
	python3 run-corpus.py $(OUT) --quiet --record-verdicts $(VERDICTS)
	python3 generate-records.py write $(SOURCE) $(OUT) --verdicts $(VERDICTS) --seed $(SEED)
check: scripts
	python3 run-corpus.py $(OUT) --quiet $(if $(CHECKER),--checker '$(CHECKER)')
.PHONY: scripts corpus verdicts check
