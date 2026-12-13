BIT_MD = bitacora.md
BIT_PDF = bitacora.pdf

.PHONY: bitacora check

bitacora: $(BIT_PDF)

$(BIT_PDF): $(BIT_MD)
	TEXINPUTS=../informe/iflatex: pandoc $(BIT_MD) -o $(BIT_PDF) --pdf-engine=pdflatex -V documentclass=ifreport

check:
	test -f $(BIT_PDF)
