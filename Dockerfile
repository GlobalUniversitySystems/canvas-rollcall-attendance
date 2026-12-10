ARG RUBY_VERSION=3.4

FROM --platform=linux/amd64 instructure/ruby-passenger:${RUBY_VERSION}-resolute
LABEL maintainer="Instructure"
ARG DEV_BUILD=false
ARG POSTGRES_CLIENT=18
ARG BUNDLER_VERSION=2.4.16
ARG GECKODRIVER_VERSION=0.36.0
ENV APP_HOME /usr/src/app/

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
        && echo "docker ALL=(ALL) NOPASSWD: SETENV: /usr/sbin/update-ca-certificates" \
            >> /etc/sudoers \
        && apt-get clean \
        && rm -rf /var/lib/apt/lists/* /tmp/* /var/tmp/*; \
    fi

COPY config/nginx/location.conf /usr/src/nginx/location.d/location.conf

USER docker

COPY --chown=docker:docker Gemfile Gemfile.lock $APP_HOME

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

RUN mkdir -p tmp
COPY --chown=docker:docker . $APP_HOME

RUN RAILS_ENV=production \
  DATABASE_URL=postgres://user:pass@127.0.0.1/does_not_exist_dbname \
  LTI_KEY=12345 \
  LTI_SECRET=secret \
  CANVAS_KEY=1 \
  CANVAS_SECRET=secret \
  SECRET_KEY_BASE=fake \
  bundle exec rake assets:precompile

USER root
RUN rm /etc/nginx/modules-enabled/50-mod-http-lua.conf
ENTRYPOINT [ "/usr/src/app/docker-entrypoint.sh" ]
