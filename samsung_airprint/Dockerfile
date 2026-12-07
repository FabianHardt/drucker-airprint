FROM debian:bookworm-slim

ARG ULD_URL=https://ftp.hp.com/pub/softlib/software13/printers/SS/SL-M4580FX/uld_V1.00.39_01.17.tar.gz
ARG ULD_SHA256=0c38213b846644500526bf281caaa6e36c40b8f2241cac2f0398c97c3814540e

# The Samsung ULD filter only exists as an x86_64 binary; on ARM it runs under qemu-user
# against amd64 multiarch libraries, so no binfmt support is needed on the host.
RUN set -eux; \
    dpkg --add-architecture amd64; \
    apt-get update; \
    apt-get install -y --no-install-recommends \
        cups cups-filters ghostscript poppler-utils \
        avahi-daemon dbus libnss-mdns iproute2 jq curl ca-certificates \
        libc6:amd64 libstdc++6:amd64 libgcc-s1:amd64 libcups2:amd64 libcupsimage2:amd64; \
    if [ "$(dpkg --print-architecture)" != amd64 ]; then \
        apt-get install -y --no-install-recommends qemu-user-static; \
    fi; \
    curl -fsSL "$ULD_URL" -o /tmp/uld.tar.gz; \
    echo "$ULD_SHA256  /tmp/uld.tar.gz" | sha256sum -c -; \
    tar -xzf /tmp/uld.tar.gz -C /tmp; \
    install -D -m 755 /tmp/uld/x86_64/rastertospl /opt/smfp-common/printer/bin/rastertospl; \
    install -D -m 644 /tmp/uld/x86_64/libscmssc.so /opt/smfp-common/printer/lib/libscmssc.so; \
    mkdir -p /usr/share/cups/model/uld-samsung/cms; \
    cp /tmp/uld/noarch/share/ppd/cms/* /usr/share/cups/model/uld-samsung/cms/; \
    cp /tmp/uld/noarch/share/ppd/Samsung_C410_Series.ppd /usr/share/cups/model/uld-samsung/; \
    rm -rf /tmp/uld /tmp/uld.tar.gz /var/lib/apt/lists/*; \
    apt-get purge -y curl; apt-get autoremove -y

COPY rootfs/ /
RUN chmod 755 /run.sh /usr/lib/cups/filter/rastertospl

CMD ["/run.sh"]
