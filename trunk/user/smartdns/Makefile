SRC_NAME = smartdns-Release48.5
THISDIR = $(shell pwd)

all: config_test
	$(MAKE) -C $(SRC_NAME)/src \
		CC="$(CONFIG_CROSS_COMPILER_ROOT)/bin/mipsel-linux-uclibc-gcc" \
		AR="$(CONFIG_CROSS_COMPILER_ROOT)/bin/mipsel-linux-uclibc-ar" \
		CFLAGS="$(CFLAGS) -O2 -I$(STAGEDIR)/include" \
		LDFLAGS="$(LDFLAGS) -L$(STAGEDIR)/lib" \
		VER=48.5 NO_GIT_VER=1

extract_test:
	( if [ ! -d $(SRC_NAME) ]; then \
		tar -xf $(SRC_NAME).tar.gz ; \
	fi )

patch_test: extract_test
	( if [ ! -f ./patch_done ]; then \
		sed -i '/#include <linux\/in.h>/d' $(SRC_NAME)/src/dns_server/server_udp.c ; \
		sed -i 's|override LDFLAGS += -latomic|override LDFLAGS += -Wl,-Bstatic -latomic -Wl,-Bdynamic|' $(SRC_NAME)/src/Makefile ; \
		touch patch_done; \
	fi )

config_test: patch_test
	( if [ -f ./config_done ]; then \
		echo "the same configuration"; \
	else \
		touch config_done; \
	fi )

clean:
	if [ -f $(SRC_NAME)/src/Makefile ] ; then \
		$(MAKE) -C $(SRC_NAME)/src clean ; \
	fi ; \
	rm -f config_done patch_done

romfs:
	$(ROMFSINST) -p +x $(THISDIR)/$(SRC_NAME)/src/smartdns /usr/bin/smartdns
	$(ROMFSINST) -p +x $(THISDIR)/smartdns.sh /usr/bin/smartdns.sh
	mkdir -p $(INSTALLDIR)/etc_ro/ssl/certs
	$(ROMFSINST) -S $(THISDIR)/ca-certificates.crt /etc_ro/ssl/certs/ca-certificates.crt
