FROM ubuntu:jammy AS builder

ENV DEBIAN_FRONTEND=noninteractive
ENV NODE_MAJOR=18
ENV PATH="/usr/local/curl/bin:/usr/local/openssl/bin:$PATH"
ENV PKG_CONFIG_PATH="/usr/local/curl/lib/pkgconfig:/usr/local/openssl/lib64/pkgconfig"
ENV LD_LIBRARY_PATH="/usr/local/curl/lib:/usr/local/openssl/lib64"

# Install system dependencies including build tools
RUN apt-get update && apt-get install -y \
    curl \
    wget \
    git \
    build-essential \
    cmake \
    autotools-dev \
    automake \
    autoconf \
    libtool \
    pkg-config \
    ca-certificates \
    gnupg \
    python3 \
    python3-pip \
    python3-setuptools \
    python3-wheel \
    ninja-build \
    meson \
    flex \
    bison \
    libsctp-dev \
    libgnutls28-dev \
    libgcrypt-dev \
    libssl-dev \
    libidn2-dev \
    libidn11-dev \
    libmongoc-dev \
    libbson-dev \
    libyaml-dev \
    libmicrohttpd-dev \
    libnghttp2-dev \
    libtins-dev \
    libtalloc-dev \
    libpsl-dev \
    zlib1g-dev \
    && rm -rf /var/lib/apt/lists/*

# Install Node.js
RUN mkdir -p /etc/apt/keyrings && \
    curl -fsSL https://deb.nodesource.com/gpgkey/nodesource-repo.gpg.key | gpg --dearmor -o /etc/apt/keyrings/nodesource.gpg && \
    echo "deb [signed-by=/etc/apt/keyrings/nodesource.gpg] https://deb.nodesource.com/node_$NODE_MAJOR.x nodistro main" | tee /etc/apt/sources.list.d/nodesource.list && \
    apt-get update && apt-get install nodejs -y

# Build OpenSSL 3.5 with PQC support
RUN git clone --depth 1 --branch openssl-3.5 https://github.com/openssl/openssl.git /tmp/openssl && \
    cd /tmp/openssl && \
    ./Configure --prefix=/usr/local/openssl --openssldir=/usr/local/openssl/ssl \
    shared zlib enable-fips && \
    make -j$(nproc) && \
    make install && \
    echo "/usr/local/openssl/lib64" > /etc/ld.so.conf.d/openssl.conf && \
    ldconfig

# Clone and build curl against custom OpenSSL
RUN git clone --depth 1 https://github.com/curl/curl.git /tmp/curl && \
    cd /tmp/curl && \
    autoreconf -fi && \
    ./configure --prefix=/usr/local/curl \
    --with-openssl=/usr/local/openssl \
    --enable-shared \
    --disable-static \
    --with-ca-bundle=/etc/ssl/certs/ca-certificates.crt \
    --with-nghttp2 \
    --with-zlib && \
    make -j$(nproc) && \
    make install && \
    echo "/usr/local/curl/lib" > /etc/ld.so.conf.d/curl.conf && \
    ldconfig

# Remove system curl after building custom version
RUN apt-get remove -y curl && \
    apt-get autoremove -y

# Clone Open5GS and build with custom curl/openssl
RUN git clone --recursive https://github.com/open5gs/open5gs /open5gs && \
    cd /open5gs && \
    git checkout 8e286b67f1ccdd1d6bc31d36b553991337583f33 && \
    meson build --prefix=`pwd`/install \
    -Dpkg_config_path="/usr/local/curl/lib/pkgconfig:/usr/local/openssl/lib64/pkgconfig" && \
    ninja -C build && \
    cd build && ninja install && \
    mkdir -p /open5gs/install/include

# Build WebUI
RUN cd /open5gs/webui && npm ci

# Clean up build artifacts to reduce image size
RUN rm -rf /tmp/openssl /tmp/curl && \
    apt-get remove -y \
    build-essential \
    cmake \
    autotools-dev \
    automake \
    autoconf \
    libtool \
    git \
    python3-pip \
    python3-setuptools \
    python3-wheel \
    flex \
    bison && \
    apt-get autoremove -y && \
    rm -rf /var/lib/apt/lists/*

# Build final runtime image
FROM ubuntu:jammy

ENV DEBIAN_FRONTEND=noninteractive
ENV NODE_MAJOR=18
ENV PATH="/usr/local/curl/bin:/usr/local/openssl/bin:$PATH"
ENV LD_LIBRARY_PATH="/usr/local/curl/lib:/usr/local/openssl/lib64"

# Install minimal runtime dependencies
RUN apt-get update && apt-get install -y \
    ca-certificates \
    gnupg \
    iproute2 \
    iputils-ping \
    libsctp1 \
    libgnutls30 \
    libgcrypt20 \
    libidn2-0 \
    libidn12 \
    libmongoc-1.0-0 \
    libbson-1.0-0 \
    libyaml-0-2 \
    libmicrohttpd12 \
    libnghttp2-14 \
    libtins4.0 \
    libtalloc2 \
    libpsl5 \
    net-tools \
    python3 \
    python3-pip \
    zlib1g \
    && pip3 install click \
    && rm -rf /var/lib/apt/lists/*

# Install Node.js in final image
RUN mkdir -p /etc/apt/keyrings && \
    apt-get update && apt-get install -y curl && \
    curl -fsSL https://deb.nodesource.com/gpgkey/nodesource-repo.gpg.key | gpg --dearmor -o /etc/apt/keyrings/nodesource.gpg && \
    echo "deb [signed-by=/etc/apt/keyrings/nodesource.gpg] https://deb.nodesource.com/node_$NODE_MAJOR.x nodistro main" | tee /etc/apt/sources.list.d/nodesource.list && \
    apt-get update && apt-get install nodejs -y && \
    apt-get remove -y curl && \
    apt-get autoremove -y && \
    rm -rf /var/lib/apt/lists/*

# Copy custom OpenSSL and curl
COPY --from=builder /usr/local/openssl /usr/local/openssl
COPY --from=builder /usr/local/curl /usr/local/curl
COPY --from=builder /etc/ld.so.conf.d/openssl.conf /etc/ld.so.conf.d/
COPY --from=builder /etc/ld.so.conf.d/curl.conf /etc/ld.so.conf.d/

# Copy Open5GS installation
COPY --from=builder /open5gs/install /open5gs/install
COPY --from=builder /open5gs/webui /open5gs/webui
COPY --from=builder /open5gs/misc/db /open5gs/misc/db

# Update library cache and certificates
RUN ldconfig && update-ca-certificates

WORKDIR /open5gs

COPY open5gs_init.sh /
CMD ["/open5gs_init.sh"]
