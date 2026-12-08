// ═══════════════════════════════════════════════════════════════════════
// Interopify Keycloak — Build & Push Pipeline
// ═══════════════════════════════════════════════════════════════════════
//
// Builds the Keycloak image from this repository's sources (see Dockerfile)
// and pushes it to Docker Hub as mfaisal6592/interopify:<IMAGE_TAG>.
//
// Jenkins credentials required (configure in Manage Jenkins → Credentials):
//
//   ID                        Type              Description
//   ──────────────────────────────────────────────────────────────────────
//   dockerhub-creds           Username/Password  DockerHub login
//
// The Jenkins machine only needs Docker: the Maven/JDK/Node build runs inside
// the image build. The first build downloads all dependencies and takes a long
// time; later builds reuse the BuildKit cache.
//
// Custom providers and themes in docker/keycloak/ are baked into the image.
//
// docker-compose.yml requires the runtime secrets from .env. Building and pushing
// never use them, so Compose reads the placeholder values from .env.example here.
//
// NOTE: Jenkins runs on Windows → all local commands use `bat`, not `sh`.
// ═══════════════════════════════════════════════════════════════════════

pipeline {
    agent any

    parameters {
        string(
            name:         'IMAGE_TAG',
            defaultValue: 'keycloak_staging',
            description:  'Tag to push to mfaisal6592/interopify'
        )
    }

    environment {
        // Read by docker-compose.yml for the image name of the keycloak service.
        KEYCLOAK_IMAGE = "mfaisal6592/interopify:${params.IMAGE_TAG ?: 'keycloak_staging'}"
    }

    options {
        timestamps()
        buildDiscarder(logRotator(numToKeepStr: '10'))
        timeout(time: 120, unit: 'MINUTES')
        disableConcurrentBuilds()
    }

    stages {

        // ── 1. Build ─────────────────────────────────────────────────────
        stage('Build Image') {
            steps {
                echo "Building ${env.KEYCLOAK_IMAGE} ..."
                bat 'docker compose --env-file .env.example build keycloak'
            }
        }

        // ── 2. Push ──────────────────────────────────────────────────────
        stage('Push Image') {
            steps {
                echo "Pushing ${env.KEYCLOAK_IMAGE} to DockerHub ..."
                withCredentials([usernamePassword(
                    credentialsId: 'dockerhub-creds',
                    usernameVariable: 'DOCKER_USERNAME',
                    passwordVariable: 'DOCKER_PASSWORD'
                )]) {
                    // Windows cmd: env vars use %VAR% syntax
                    bat 'echo %DOCKER_PASSWORD%| docker login -u %DOCKER_USERNAME% --password-stdin'
                    bat 'docker compose --env-file .env.example push keycloak'
                }
            }
        }
    }

    post {
        always {
            bat 'docker logout'
        }
        success {
            echo "Pushed ${env.KEYCLOAK_IMAGE}."
        }
        failure {
            echo "Build failed — review stage logs above."
        }
    }
}
