# Differential corpus of the type-theory checker (stages T1 and T2: `make check STAGE=t2`).
#   make corpus    regenerate flang/tt/tests/corpus/$(STAGE)/*.ttr from $(STAGE).terms (byte for byte)
#   make verdicts  ask the Lean kernel for every verdict, store them, regenerate
#   make check     run the Lean reader over the corpus and compare with `ожидается`
#   make check CHECKER='cmd {record}'   also run a second checker and compare
# The Lean reader is built by `make second-tt` in flang/proof/checker.
STAGE = t1
SOURCE = ../tests/corpus/$(STAGE).terms
OUT = ../tests/corpus/$(STAGE)
VERDICTS = ../tests/corpus/$(STAGE)-lean-verdicts.tsv
SEED = 1
CHECKER =

corpus:
	python3 generate-records.py write $(SOURCE) $(OUT) --verdicts $(VERDICTS) --seed $(SEED)
verdicts:
	python3 generate-records.py write $(SOURCE) $(OUT) --verdicts /dev/null --seed $(SEED)
	python3 run-corpus.py $(OUT) --quiet --record-verdicts $(VERDICTS)
	python3 generate-records.py write $(SOURCE) $(OUT) --verdicts $(VERDICTS) --seed $(SEED)
check:
	python3 run-corpus.py $(OUT) --quiet $(if $(CHECKER),--checker '$(CHECKER)')
.PHONY: corpus verdicts check
