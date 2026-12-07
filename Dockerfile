ARG RUBY_VERSION=3.4

FROM --platform=linux/amd64 instructure/ruby-passenger:${RUBY_VERSION}-resolute

LABEL maintainer="Instructure"

ARG DEV_BUILD=false
ARG POSTGRES_CLIENT=18
ARG BUNDLER_VERSION=2.4.16
ARG GECKODRIVER_VERSION=0.36.0

USER root

# Install common build dependencies.
RUN apt-get update \
    && apt-get install -y --no-install-recommends \
        build-essential \
        bzip2 \
        ca-certificates \
        curl \
        git \
        gpg \
        libxml2-dev \
        libxslt1-dev \
        nodejs \
        patch \
        wget \
        xz-utils \
        zlib1g-dev \
    && apt-get clean \
    && rm -rf /var/lib/apt/lists/* /tmp/* /var/tmp/*

# Add the official PostgreSQL PGDG repository and install PostgreSQL 18 client.
RUN install -d /usr/share/postgresql-common/pgdg \
    && curl --fail --silent --show-error \
        -o /usr/share/postgresql-common/pgdg/apt.postgresql.org.asc \
        https://www.postgresql.org/media/keys/ACCC4CF8.asc \
    && . /etc/os-release \
    && printf '%s\n' \
        "Types: deb" \
        "URIs: https://apt.postgresql.org/pub/repos/apt" \
        "Suites: ${VERSION_CODENAME}-pgdg" \
        "Components: main" \
        "Signed-By: /usr/share/postgresql-common/pgdg/apt.postgresql.org.asc" \
        > /etc/apt/sources.list.d/pgdg.sources \
    && apt-get update \
    && apt-get install -y --no-install-recommends \
        postgresql-client-${POSTGRES_CLIENT} \
    && apt-get clean \
    && rm -rf /var/lib/apt/lists/* /tmp/* /var/tmp/*

# Browser packages are installed only in development/test images.
RUN if [ "${DEV_BUILD}" = "true" ]; then \
        apt-get update \
        && apt-get install -y --no-install-recommends \
            firefox \
            xvfb \
        && wget -q \
            "https://github.com/mozilla/geckodriver/releases/download/v${GECKODRIVER_VERSION}/geckodriver-v${GECKODRIVER_VERSION}-linux64.tar.gz" \
            -O /tmp/geckodriver.tar.gz \
        && tar -xzf /tmp/geckodriver.tar.gz -C /usr/local/bin \
        && chmod +x /usr/local/bin/geckodriver \
        && rm -f /tmp/geckodriver.tar.gz \
        && echo "docker ALL=(ALL) NOPASSWD: SETENV: /usr/sbin/update-ca-certificates" \
            >> /etc/sudoers \
        && apt-get clean \
        && rm -rf /var/lib/apt/lists/* /tmp/* /var/tmp/*; \
    fi

COPY config/nginx/location.conf \
    /usr/src/nginx/location.d/location.conf

WORKDIR /usr/src/app

USER docker

# Copy dependency files first to preserve the Docker build cache.
COPY --chown=docker:docker Gemfile Gemfile.lock ./

RUN gem install bundler --version "${BUNDLER_VERSION}" \
    && bundle lock --add-platform ruby \
    && bundle lock --add-platform x86_64-linux \
    && bundle config set build.nokogiri --use-system-libraries \
    && if [ "${DEV_BUILD}" = "false" ]; then \
        bundle config set without "development test"; \
    else \
        bundle config unset without || true; \
    fi \
    && bundle install --jobs 8 --retry 3

COPY --chown=docker:docker . .

RUN mkdir -p tmp
