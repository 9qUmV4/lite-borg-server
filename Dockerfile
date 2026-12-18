FROM alpine:3.25.1

RUN apk add --no-cache \
    openssh-server=10.6_p2-r0 \
    borgbackup=1.4.5-r1 \
    jq=1.8.2-r0 \
    check-jsonschema=0.37.4-r0 \
    su-exec=0.3-r0

COPY rootfs /

RUN chmod 755 \
    /usr/local/bin/entrypoint.sh \
    /usr/local/bin/reload.sh

RUN chmod 700 \
    /usr/local/bin/entrypoint-root.sh

RUN addgroup -g 1001 backup && adduser -D -H -h / -u 1001 -G backup -s /bin/sh backup

RUN mkdir -p -m 700 /backup /keys

USER backup

VOLUME ["/keys"]
VOLUME ["/backup"]
EXPOSE 2222
HEALTHCHECK --interval=10s --timeout=2s --start-period=10s --retries=3 \
    CMD nc -z -w 1 127.0.0.1 2222

USER root
ENTRYPOINT ["/usr/local/bin/entrypoint-root.sh"]
CMD ["/usr/sbin/sshd", "-D", "-e"]
