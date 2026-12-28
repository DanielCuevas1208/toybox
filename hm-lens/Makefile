MLTON ?= mlton
MLKIT ?= mlkit

.PHONY: all build test build-mlkit test-mlkit demo demo-mlkit examples examples-mlkit clean

all: build

build:
	$(MLTON) -output hm-lens hm-lens.mlb

test:
	$(MLTON) -output hm-lens-test tests.mlb
	./hm-lens-test

build-mlkit:
	$(MLKIT) -o hm-lens-mlkit mlkit.mlb

test-mlkit:
	$(MLKIT) -o hm-lens-test-mlkit tests.mlb
	./hm-lens-test-mlkit

demo: build
	./hm-lens "let val id = fn x => x in {a = id 1, b = id true} end"

demo-mlkit: build-mlkit
	./hm-lens-mlkit "let val id = fn x => x in {a = id 1, b = id true} end"

examples: build
	./hm-lens --file examples/identity.hm
	./hm-lens --file examples/polymorphism.hm
	./hm-lens --file examples/records.hm
	./hm-lens --file examples/show.hm
	./hm-lens --file examples/adt-option.hm
	./hm-lens --file examples/adt-list.hm
	-./hm-lens --file examples/type-error.hm

examples-mlkit: build-mlkit
	./hm-lens-mlkit --file examples/identity.hm
	./hm-lens-mlkit --file examples/polymorphism.hm
	./hm-lens-mlkit --file examples/records.hm
	./hm-lens-mlkit --file examples/show.hm
	./hm-lens-mlkit --file examples/adt-option.hm
	./hm-lens-mlkit --file examples/adt-list.hm
	-./hm-lens-mlkit --file examples/type-error.hm

clean:
	rm -f hm-lens hm-lens-test hm-lens-mlkit hm-lens-test-mlkit
	find . -type d -name MLB -prune -exec rm -rf {} +
