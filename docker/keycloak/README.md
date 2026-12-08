# Keycloak image customisations

Files in this directory are baked into the Keycloak image by the root `Dockerfile`.
After any change here, build and deploy a new image: providers and themes are not loaded from the host at runtime.

## `providers/`

Custom provider JARs (authenticators, event listeners, user storage, protocol mappers and other SPI implementations), together with every library they need that Keycloak does not already ship.
They are copied to `/opt/keycloak/providers/`, and `kc.sh build` then registers them in the optimized image.

- Build providers against the Keycloak version of this repository (`999.0.0-SNAPSHOT` on `main`), and mark Keycloak dependencies as `provided`.
- JARs in this directory are committed (`.gitignore` has an exception for them), so CI can build the image from the repository alone.
- A provider that adds build-time configuration or needs a feature flag also needs the build args in `docker-compose.yml` updated.
- Runtime options of a provider go in `env/keycloak.env` on the server, in the form `KC_SPI_<SPI>__<PROVIDER>__<OPTION>` (see `env/keycloak.env.example`).

## `themes/`

Directory-based themes, copied to `/opt/keycloak/themes/`.
Each theme is a directory with one subdirectory per theme type, for example `themes/interopify/login/theme.properties`.
Themes packaged as JARs go in `providers/` instead.

Themes can also be developed in the repository's `themes` module, which is compiled into the server distribution itself.
