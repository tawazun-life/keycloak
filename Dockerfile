# syntax=docker/dockerfile:1
# ═══════════════════════════════════════════════════════════════════════
# Interopify Keycloak — production image built from this repository's sources
# ═══════════════════════════════════════════════════════════════════════
#
# Stages:
#   dist-build        Compiles the server distribution with Maven, so the machine running
#                     `docker compose build` only needs Docker (no JDK, Maven or Node).
#   extensions-build  Compiles the Interopify providers in interopify/extensions/ against the
#                     Keycloak version built in dist-build.
#   ubi-micro-build   Package the distribution like the upstream image
#   keycloak-base     (quarkus/container/Dockerfile); keep them in sync when merging upstream.
#   final             Adds the providers and the themes from docker/keycloak/ and runs
#                     `kc.sh build`, so the container starts with `start --optimized`.
#
# Build-time configuration (database vendor, health, metrics, features) and provider JARs
# are fixed in the image: changing any of them means building a new image.
#
# Build:  docker compose build keycloak
# ═══════════════════════════════════════════════════════════════════════

# ── 1. Build the server distribution from source ──
FROM eclipse-temurin:21-jdk AS dist-build
WORKDIR /src

# The JS build generates the admin client with Kiota, a .NET tool that aborts when the
# ICU library is missing, as it is in this image. Code generation needs no culture data.
ENV DOTNET_SYSTEM_GLOBALIZATION_INVARIANT=1

# docker/ holds runtime assets (providers, themes, nginx and PostgreSQL files) and interopify/
# the Interopify extensions, built in their own stage. Excluding them, and the Docker build
# files, keeps a theme, extension or packaging change from re-running this slow stage.
COPY --exclude=docker --exclude=interopify --exclude=Dockerfile --exclude=.dockerignore . .

# Git for Windows (core.autocrlf=true) checks mvnw out with CRLF line endings,
# which breaks it on Linux. *.sh files are already forced to LF by .gitattributes.
RUN sed -i 's/\r$//' mvnw && chmod +x mvnw

# The Maven repository and pnpm store are cache mounts, so later builds do not download
# every dependency again. The Keycloak artifacts built here are also copied into the image
# (/kc-repo), so extensions-build finds them even after the build cache has been pruned.
RUN --mount=type=cache,target=/root/.m2 \
    --mount=type=cache,target=/root/.local/share/pnpm/store \
    ./mvnw -B -ntp -pl quarkus/deployment,quarkus/dist -am -DskipTests -DskipProtoLock=true install \
    && mkdir /dist \
    && cp quarkus/dist/target/keycloak-*.tar.gz /dist/ \
    && mkdir -p /kc-repo/org \
    && cp -r /root/.m2/repository/org/keycloak /kc-repo/org/ \
    && find /kc-repo -type f \( -name '*.zip' -o -name '*.tar.gz' \) -delete \
    && sed -n '/<artifactId>keycloak-parent<\/artifactId>/{n;s:.*<version>\(.*\)</version>.*:\1:p;q}' pom.xml > /kc-repo/keycloak.version

# ── 2. Build the Interopify extensions (custom providers) ──
FROM eclipse-temurin:21-jdk AS extensions-build
WORKDIR /src
COPY --from=dist-build /src/mvnw /src/mvnw
COPY --from=dist-build /src/.mvn/ /src/.mvn/
COPY --from=dist-build /kc-repo/ /kc-repo/
COPY interopify/extensions/ interopify/extensions/
RUN --mount=type=cache,target=/root/.m2 \
    mkdir -p /root/.m2/repository/org \
    && cp -r /kc-repo/org/. /root/.m2/repository/org/ \
    && ./mvnw -B -ntp -f interopify/extensions/pom.xml -Dkeycloak.version="$(cat /kc-repo/keycloak.version)" package \
    && mkdir /providers \
    && cp interopify/extensions/*/target/*.jar /providers/

# ── 3. Unpack the distribution and assemble a minimal JDK root filesystem ──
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

# ── 4. Keycloak runtime image (same as upstream) ──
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

# ── 5. Interopify customisations and optimized build ──
FROM keycloak-base

# Interopify extensions built from source, prebuilt provider JARs (with the libraries they
# depend on) and directory-based themes. See docker/keycloak/README.md.
COPY --from=extensions-build --chown=1000:0 /providers/ /opt/keycloak/providers/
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
