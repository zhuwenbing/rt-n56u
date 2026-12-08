THISDIR := $(shell pwd)

all:
	@echo "porkbun-ddns build ok!"

clean:
	@echo "porkbun-ddns clean ok!"

romfs:
	$(ROMFSINST) -p +x $(THISDIR)/porkbun-ddns.sh /usr/bin/porkbun-ddns.sh
