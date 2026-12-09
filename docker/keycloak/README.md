# Keycloak image customisations

Files in `providers/` and `themes/` are baked into the Keycloak image by the root `Dockerfile`, together with the providers built from `interopify/extensions/`.
After any change to them, build and deploy a new image: providers and themes are not loaded from the host at runtime.
`import/` is the exception: `docker-compose.yml` mounts it into the container.

## `providers/`

Prebuilt provider JARs (authenticators, event listeners, user storage, protocol mappers and other SPI implementations), together with every library they need that Keycloak does not already ship.
They are copied to `/opt/keycloak/providers/`, and `kc.sh build` then registers them in the optimized image.
Providers whose source is in this repository go in `interopify/extensions/` instead (see below).

- Build providers against the Keycloak version of this repository (`999.0.0-SNAPSHOT` on `main`), and mark Keycloak dependencies as `provided`.
- JARs in this directory are committed (`.gitignore` has an exception for them), so CI can build the image from the repository alone.
- A provider that adds build-time configuration or needs a feature flag also needs the build args in `docker-compose.yml` updated.
- Runtime options of a provider go in `env/keycloak.env` on the server, in the form `KC_SPI_<SPI>__<PROVIDER>__<OPTION>` (see `env/keycloak.env.example`).

## `interopify/extensions/` (in the repository root)

Maven project with the Interopify providers.
The `extensions-build` stage of the `Dockerfile` compiles it against the Keycloak version built from this repository and copies each module's JAR to `/opt/keycloak/providers/`.
To add a provider, add a module to `interopify/extensions/pom.xml`.

### `mfa-policy`: Interopify MFA policy

An authentication step, "Interopify MFA policy" (`interopify-mfa-policy`), that decides who must sign in with an authenticator app (TOTP: Google Authenticator, Microsoft Authenticator, FreeOTP and similar).
The authenticator app itself is Keycloak's built-in one-time code support; the step only enforces it.

- Users who already have an authenticator app are asked for a code by the OTP step that comes before it in the flow, and can use a recovery code instead.
- Users who must have one but have not set it up are taken to the authenticator app setup page after their password, and then to the recovery codes page.
  The setup cannot be skipped, and a user who removes the authenticator app in the account console has to set it up again at the next sign-in.
- Its configuration selects the users: everyone (the default), holders of given realm or client roles (`client-id.role-name`), or members of an enabled organization with the attribute `mfa-required` set to `true`.
  Turn off "Require for all users" to use roles and organizations.
- It fails closed: if the realm has disabled the "Configure OTP" required action, users the policy selects cannot sign in.

The policy applies to the browser flow only.
Keep "Direct access grants" off for clients, because the password grant skips the browser flow, and add a second factor to the first broker login flow if users sign in through an identity provider.

## `themes/`

Directory-based themes, copied to `/opt/keycloak/themes/`.
Each theme is a directory with one subdirectory per theme type.
Themes packaged as JARs go in `providers/` instead.

Themes can also be developed in the repository's `themes` module, which is compiled into the server distribution itself.

Theme files are served under `/resources/<tag>/`, where the tag changes only when the Keycloak version does.
Browsers that already have a file keep it for `KEYCLOAK_THEME_MAX_AGE` seconds (one day by default, set in `.env`), so a new image that only changes a theme takes up to that long to reach them.

### `interopify_cath`

The design of Interopify Surgical (`Interopify.Surgical/src/index.css`): its colour tokens, the heart brand mark, Inter / Segoe UI type, rounded cards, inputs and buttons.
Dark is the default, as in the Surgical app; each `theme.properties` explains how to follow the browser's light or dark preference instead.

- `login/` extends `keycloak.v3` and covers every page shown during sign-in: sign in, registration, forgot password, update password, email verification, authenticator app setup and code entry, recovery codes, terms, required actions, errors and logout.
  `css/interopify.css` maps the Surgical tokens onto the PatternFly 6 tokens, so every page follows them.
  `header.ftl` shows the brand (the realm's display name, or `interopifyBrandName`), and `footer.ftl` the authorized-use notice.
- `account/` extends `keycloak.v4`: the account console (personal info, signing in, device activity, linked accounts, applications).
- `email/` extends `keycloak`: a branded layout around every email (password reset, email verification, required actions, invitations, security notices).

Wording is in each type's `messages/messages_en.properties`.

## `import/`

Realm files that Keycloak imports at startup (`--import-realm`).
A realm is imported only if it does not exist yet: an existing realm is never changed, so edit it in the admin console after the first start.

`interopify-realm.json` creates the `interopify` realm with:

- the `interopify_cath` login, account and email themes;
- self-registration, email verification and forgot password, which need the realm's SMTP server (Realm settings → Email) before they work;
- an `interopify browser` flow: password, then the authenticator app (or a recovery code) for users who have one, then the Interopify MFA policy, which requires it from everyone;
- a TOTP policy that every common authenticator app supports (6 digits, 30 seconds, SHA-1);
- a 12-character password policy, brute-force lockout, 30-minute idle and 12-hour maximum sessions, and 90 days of login and admin events.

## Admin access

`KC_BOOTSTRAP_ADMIN_USERNAME` and `KC_BOOTSTRAP_ADMIN_PASSWORD` in `.env` create a temporary admin in the `master` realm only when Keycloak starts on an empty database.
Changing them later has no effect.
Sign in with that admin at `<KC_HOSTNAME>/admin`, create a permanent admin, and delete the temporary one.

To add a temporary admin to an existing database (for example when no admin was created, or its password is lost), run the Jenkins job with `BOOTSTRAP_ADMIN` ticked (Build with Parameters).
Without Jenkins, stop Keycloak and run the `bootstrap-admin` command with the stack's configuration, from the directory with `docker-compose.yml`:

```
docker stop interopify_keycloak
docker compose --env-file <path to .env> run --rm keycloak bootstrap-admin user --optimized --username:env KC_BOOTSTRAP_ADMIN_USERNAME --password:env KC_BOOTSTRAP_ADMIN_PASSWORD --no-prompt
docker start interopify_keycloak
```

Both create the admin from the two values in `.env`; the username must not exist in the `master` realm yet.
