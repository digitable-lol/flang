# Differential corpus of the type-theory checker (stage T1).
#   make corpus    regenerate flang/tt/tests/corpus/t1/*.ttr from t1.terms (byte for byte)
#   make verdicts  ask the Lean kernel for every verdict, store them, regenerate
#   make check     run the Lean reader over the corpus and compare with `ожидается`
#   make check CHECKER='cmd {record}'   also run a second checker and compare
# The Lean reader is built by `make second-tt` in flang/proof/checker.
SOURCE = ../tests/corpus/t1.terms
OUT = ../tests/corpus/t1
VERDICTS = ../tests/corpus/t1-lean-verdicts.tsv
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
