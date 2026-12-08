# syntax=docker/dockerfile:1
# ═══════════════════════════════════════════════════════════════════════
# Interopify Keycloak — production image built from this repository's sources
# ═══════════════════════════════════════════════════════════════════════
#
# Stages:
#   dist-build       Compiles the server distribution with Maven, so the machine running
#                    `docker compose build` only needs Docker (no JDK, Maven or Node).
#   ubi-micro-build  Package the distribution like the upstream image
#   keycloak-base    (quarkus/container/Dockerfile); keep them in sync when merging upstream.
#   final            Adds custom providers and themes from docker/keycloak/ and runs
#                    `kc.sh build`, so the container starts with `start --optimized`.
#
# Build-time configuration (database vendor, health, metrics, features) and provider JARs
# are fixed in the image: changing any of them means building a new image.
#
# Build:  docker compose build keycloak
# ═══════════════════════════════════════════════════════════════════════

# ── 1. Build the server distribution from source ──
FROM eclipse-temurin:21-jdk AS dist-build
WORKDIR /src

# docker/ only holds runtime assets (providers, themes, nginx and PostgreSQL files).
# Excluding it keeps a provider or theme change from re-running this slow stage.
COPY --exclude=docker . .

# Git for Windows (core.autocrlf=true) checks mvnw out with CRLF line endings,
# which breaks it on Linux. *.sh files are already forced to LF by .gitattributes.
RUN sed -i 's/\r$//' mvnw && chmod +x mvnw

# The Maven repository and pnpm store are cache mounts, so later builds do not
# download every dependency again.
RUN --mount=type=cache,target=/root/.m2 \
    --mount=type=cache,target=/root/.local/share/pnpm/store \
    ./mvnw -B -ntp -pl quarkus/deployment,quarkus/dist -am -DskipTests -DskipProtoLock=true install \
    && mkdir /dist \
    && cp quarkus/dist/target/keycloak-*.tar.gz /dist/

# ── 2. Unpack the distribution and assemble a minimal JDK root filesystem ──
FROM registry.access.redhat.com/ubi9 AS ubi-micro-build
RUN dnf install -y tar gzip

COPY --from=dist-build /dist/ /tmp/keycloak/
RUN cd /tmp/keycloak \
    && tar -xzf keycloak-*.tar.gz \
    && rm keycloak-*.tar.gz \
    && mv /tmp/keycloak/keycloak-* /opt/keycloak \
    && mkdir -p /opt/keycloak/data \
    && chmod -R g+rwX /opt/keycloak

COPY quarkus/container/ubi-null.sh /tmp/
RUN bash /tmp/ubi-null.sh java-21-openjdk-headless glibc-langpack-en findutils

# ── 3. Keycloak runtime image (same as upstream) ──
FROM registry.access.redhat.com/ubi9-micro AS keycloak-base
ENV LANG=en_US.UTF-8
ENV KC_RUN_IN_CONTAINER=true

COPY --from=ubi-micro-build /tmp/null/rootfs/ /
COPY --from=ubi-micro-build --chown=1000:0 /opt/keycloak /opt/keycloak

RUN echo "keycloak:x:0:root" >> /etc/group && \
    echo "keycloak:x:1000:0:keycloak user:/opt/keycloak:/sbin/nologin" >> /etc/passwd

USER 1000

EXPOSE 8080
EXPOSE 8443
EXPOSE 9000

ENTRYPOINT [ "/opt/keycloak/bin/kc.sh" ]

# ── 4. Interopify customisations and optimized build ──
FROM keycloak-base

# Custom provider JARs (with the libraries they depend on) and directory-based themes.
# See docker/keycloak/README.md.
COPY --chown=1000:0 docker/keycloak/providers/ /opt/keycloak/providers/
COPY --chown=1000:0 docker/keycloak/themes/ /opt/keycloak/themes/

# Build-time options, set from the build args in docker-compose.yml. The names avoid the KC_
# prefix, which Keycloak would otherwise read as configuration options.
ARG KEYCLOAK_DB=postgres
ARG KEYCLOAK_FEATURES=""
ARG KEYCLOAK_FEATURES_DISABLED=""
RUN /opt/keycloak/bin/kc.sh build \
      --db="${KEYCLOAK_DB}" \
      --health-enabled=true \
      --metrics-enabled=true \
      ${KEYCLOAK_FEATURES:+--features="${KEYCLOAK_FEATURES}"} \
      ${KEYCLOAK_FEATURES_DISABLED:+--features-disabled="${KEYCLOAK_FEATURES_DISABLED}"}

CMD [ "start", "--optimized" ]

LABEL org.opencontainers.image.title="Interopify Keycloak" \
      org.opencontainers.image.description="Keycloak server built from the Interopify fork"
