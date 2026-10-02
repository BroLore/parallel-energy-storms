TYPST      ?= typst
MAIN       ?= main.typ
OUT        ?= report.pdf
FONT_PATH  ?= font

.PHONY: all watch clean

all:
	$(TYPST) compile --font-path $(FONT_PATH) $(MAIN) $(OUT)

watch:
	$(TYPST) watch --font-path $(FONT_PATH) $(MAIN) $(OUT)

clean:
	rm -f $(OUT)
