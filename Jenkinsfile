pipeline {
    agent { label 'fa23-bse-011-linux' }

    options {
        skipDefaultCheckout()
        disableConcurrentBuilds()
        buildDiscarder(logRotator(numToKeepStr: '30'))
    }

    triggers {
        pollSCM('* * * * *')
    }

    environment {
        RECEIVER_URL = 'http://host.docker.internal:5001/report'
    }

    stages {
        stage('Checkout') {
            steps {
                script {
                    def scmInfo = checkout scm
                    env.GIT_COMMIT = scmInfo.GIT_COMMIT
                }
                sh 'rm -rf reports && mkdir -p reports && git log -1 --oneline'
            }
        }

        stage('Environment Check') {
            steps {
                sh '''
                    echo "Job name     : $JOB_NAME"
                    echo "Build number : $BUILD_NUMBER"
                    echo "Agent name   : $NODE_NAME"
                    echo "Workspace    : $WORKSPACE"
                    python3 --version
                '''
            }
        }

        stage('Install Dependencies') {
            steps {
                catchError(buildResult: 'FAILURE', stageResult: 'FAILURE') {
                    sh '''
                        rm -rf .venv
                        python3 -m venv .venv
                        .venv/bin/pip install --no-cache-dir -r requirements.txt
                    '''
                }
            }
        }

        stage('Test') {
            steps {
                catchError(buildResult: 'FAILURE', stageResult: 'FAILURE') {
                    sh '''
                        status=0
                        .venv/bin/python -m pytest tests -v --junitxml=reports/junit.xml > reports/test-output.txt 2>&1 || status=$?
                        cat reports/test-output.txt
                        exit $status
                    '''
                }
            }
        }

        stage('Generate Report') {
            steps {
                sh 'python3 scripts/generate_report.py'
            }
        }

        stage('Archive Artifacts') {
            steps {
                junit testResults: 'reports/junit.xml', allowEmptyResults: true
                archiveArtifacts artifacts: 'reports/**', fingerprint: true
            }
        }

        stage('Send Report') {
            steps {
                sh '''
                    curl --fail --silent --show-error --max-time 20 \
                        -X POST -H "Content-Type: application/json" \
                        --data-binary @reports/test-report.json "$RECEIVER_URL"
                '''
            }
        }
    }
}
