// ═══════════════════════════════════════════════════════════════════════
// Interopify Keycloak — Build, Push & Deploy Pipeline
// ═══════════════════════════════════════════════════════════════════════
//
// Builds the Keycloak image from this repository's sources (see Dockerfile), pushes it
// to Docker Hub as mfaisal6592/interopify:<IMAGE_TAG>, then starts or updates the stack
// in docker-compose.yml on this Jenkins machine with that image.
//
// Jenkins credentials required (configure in Manage Jenkins → Credentials):
//
//   ID                        Type               Description
//   ──────────────────────────────────────────────────────────────────────
//   dockerhub-creds           Username/Password  DockerHub login
//   keycloak-env              Secret file        The stack's .env: a copy of .env.example
//                                                with every "required" value set
//
// The Jenkins machine only needs Docker: the Maven/JDK/Node build runs inside
// the image build. The first build downloads all dependencies and takes a long
// time; later builds reuse the BuildKit cache.
//
// Custom providers and themes in docker/keycloak/ are baked into the image.
//
// Building and pushing need none of the runtime secrets, so Compose reads the placeholder
// values from .env.example for them. Only the Deploy stage reads the keycloak-env file.
//
// To add an admin to an existing database, run the job with BOOTSTRAP_ADMIN ticked (Build with
// Parameters); see "Admin access" in docker/keycloak/README.md.
//
// NOTE: Jenkins runs on Windows → all local commands use `bat`, not `sh`.
// Some Keycloak source paths are over 200 characters, which with the workspace path exceeds
// Windows' 260-character limit, so the Checkout stage enables Git's long path support first.
// ═══════════════════════════════════════════════════════════════════════

pipeline {
    agent any

    parameters {
        string(
            name:         'IMAGE_TAG',
            defaultValue: 'keycloak_staging',
            description:  'Tag to push to mfaisal6592/interopify'
        )
        booleanParam(
            name:         'BOOTSTRAP_ADMIN',
            defaultValue: false,
            description:  'Before starting Keycloak, add a temporary admin to the master realm from ' +
                          'KC_BOOTSTRAP_ADMIN_USERNAME and KC_BOOTSTRAP_ADMIN_PASSWORD in keycloak-env. ' +
                          'Use it when no admin exists or the admin password is lost; the username must ' +
                          'not exist yet. Keycloak is down for about a minute.'
        )
    }

    environment {
        // Read by docker-compose.yml for the image name of the keycloak service. In the Deploy
        // stage it overrides KEYCLOAK_IMAGE in the .env file, so the image just built is started.
        KEYCLOAK_IMAGE = "mfaisal6592/interopify:${params.IMAGE_TAG ?: 'keycloak_staging'}"
    }

    options {
        timestamps()
        buildDiscarder(logRotator(numToKeepStr: '10'))
        timeout(time: 120, unit: 'MINUTES')
        disableConcurrentBuilds()
        // The Checkout stage checks out the sources instead.
        skipDefaultCheckout()
    }

    stages {

        // ── 1. Checkout ──────────────────────────────────────────────────
        stage('Checkout') {
            steps {
                // Set core.longpaths in the workspace repository before checkout writes any file;
                // checkout then fetches into this repository instead of cloning a new one.
                bat 'git init --quiet . && git config core.longpaths true'
                checkout scm
            }
        }

        // ── 2. Build ─────────────────────────────────────────────────────
        stage('Build Image') {
            steps {
                echo "Building ${env.KEYCLOAK_IMAGE} ..."
                bat 'docker compose --env-file .env.example build keycloak'
            }
        }

        // ── 3. Push ──────────────────────────────────────────────────────
        stage('Push Image') {
            steps {
                echo "Pushing ${env.KEYCLOAK_IMAGE} to DockerHub ..."
                withCredentials([usernamePassword(
                    credentialsId: 'dockerhub-creds',
                    usernameVariable: 'DOCKER_USERNAME',
                    passwordVariable: 'DOCKER_PASSWORD'
                )]) {
                    script {
                        try {
                            // Windows cmd: env vars use %VAR% syntax
                            bat 'echo %DOCKER_PASSWORD%| docker login -u %DOCKER_USERNAME% --password-stdin'
                            bat 'docker compose --env-file .env.example push keycloak'
                        } finally {
                            // Here rather than in post, which also runs when no workspace was allocated.
                            bat 'docker logout'
                        }
                    }
                }
            }
        }

        // ── 4. Deploy ────────────────────────────────────────────────────
        // Starts or updates the "keycloak" Compose project on this machine. The database is in
        // the keycloak_postgres_data volume, so it survives updates; the realm in
        // docker/keycloak/import/ is only imported when it does not exist yet.
        stage('Deploy') {
            steps {
                echo "Starting ${env.KEYCLOAK_IMAGE} on this machine ..."
                // Shared network for the Interopify stacks, declared external in docker-compose.yml.
                bat 'docker network inspect interopify_tech >nul 2>&1 || docker network create interopify_tech'
                withCredentials([file(credentialsId: 'keycloak-env', variable: 'KEYCLOAK_ENV_FILE')]) {
                    script {
                        // KC_BOOTSTRAP_ADMIN_* only take effect when Keycloak starts on an empty
                        // database, so an admin for an existing database is added with the
                        // bootstrap-admin command, which needs Keycloak stopped. It also starts
                        // PostgreSQL when it is not running; the up below starts Keycloak again
                        // whether or not the command succeeds.
                        def bootstrapAdminStatus = 0
                        if (params.BOOTSTRAP_ADMIN) {
                            bat(script: 'docker stop interopify_keycloak', returnStatus: true)
                            bootstrapAdminStatus = bat(
                                script: 'docker compose --env-file "%KEYCLOAK_ENV_FILE%" run --rm keycloak bootstrap-admin user --optimized --username:env KC_BOOTSTRAP_ADMIN_USERNAME --password:env KC_BOOTSTRAP_ADMIN_PASSWORD --no-prompt',
                                returnStatus: true
                            )
                        }
                        try {
                            bat 'docker compose --env-file "%KEYCLOAK_ENV_FILE%" up -d --no-build'
                            // Fails the build unless Keycloak, and the PostgreSQL it depends on, become
                            // healthy. The backup image checks its health only every 5 minutes, so the
                            // stage does not wait for the whole stack.
                            bat 'docker compose --env-file "%KEYCLOAK_ENV_FILE%" up -d --no-build --wait --wait-timeout 600 keycloak'
                        } catch (err) {
                            bat(script: 'docker compose --env-file "%KEYCLOAK_ENV_FILE%" ps -a', returnStatus: true)
                            bat(script: 'docker logs --tail 200 interopify_keycloak', returnStatus: true)
                            throw err
                        }
                        if (bootstrapAdminStatus != 0) {
                            error 'bootstrap-admin failed (see its output above), so no admin was added. Keycloak is running again.'
                        }
                    }
                }
            }
        }
    }

    post {
        success {
            echo "Pushed and started ${env.KEYCLOAK_IMAGE}."
        }
        failure {
            echo "Build failed — review stage logs above."
        }
    }
}
