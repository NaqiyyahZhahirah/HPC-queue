
FROM curlimages/curl:latest AS certs
FROM ubuntu:22.04
COPY --from=certs /etc/ssl/certs/ca-certificates.crt /etc/ssl/certs/ca-certificates.crt

ENV DEBIAN_FRONTEND=noninteractive

RUN apt-get update && apt-get install -y \
    nano \
    vim \
    openssh-server \
    openssh-client \
    iputils-ping \
    net-tools \
    sudo \
    util-linux \
    && rm -rf /var/lib/apt/lists/*

RUN mkdir -p /var/run/sshd /shared

RUN useradd -m -s /bin/bash -u 1000 clusteruser \
    && usermod -aG sudo clusteruser \
    && mkdir -p /home/clusteruser/.ssh \
    && chown -R clusteruser:clusteruser /shared \
    && chown -R clusteruser:clusteruser /home/clusteruser/.ssh \
    && chmod 700 /home/clusteruser/.ssh

COPY scripts/ /opt/hpc/scripts/

RUN sed -i 's|http://|https://|g' /etc/apt/sources.list \
    && apt-get update \
    && apt-get install -y \
        nano \
        vim \
        openssh-server \
        openssh-client \
        iputils-ping \
        net-tools \
        sudo \
        util-linux \
    && rm -rf /var/lib/apt/lists/*

EXPOSE 22

CMD ["bash", "-lc", "if [[ -z \"${CLUSTER_PASSWORD:-}\" ]]; then echo 'CLUSTER_PASSWORD belum diset' >&2; exit 1; fi; printf '%s\\n' \"clusteruser:${CLUSTER_PASSWORD}\" | chpasswd; ssh-keygen -A; exec /usr/sbin/sshd -D"]
