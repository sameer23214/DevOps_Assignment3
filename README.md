# CSC418 Assignment 3: Jenkins Pipeline and Controller-Agent Architecture

Registration number: FA23-BSE-011

An Assignment Submission Portal (Flask) with a Jenkins CI pipeline. The controller only
schedules work (0 executors). All build steps run on a separate agent container.

## Requirements
Docker Desktop (WSL 2 backend), Git, Python 3 on the host, and about 6 GB of free disk space.

## Setup (Windows)
1. Create an empty public GitHub repository.
2. Start Docker Desktop.
3. Double-click `1-SETUP.bat`. It asks for a Jenkins admin password and the repository URL,
   pushes the code, starts the report receiver, builds both containers, connects the agent
   and starts the first build.
4. Open http://localhost:8080 and sign in as `admin`.

## Run the application and tests without Jenkins
```bash
pip install -r requirements.txt
python -m app.server                 # http://localhost:5000
python -m pytest tests -v
```

## Local report receiver
```bash
python receiver/receiver.py          # listens on 0.0.0.0:5001
```
The agent posts to `http://host.docker.internal:5001/report`. Reports are saved in
`received-reports/` as `build-<number>-<PASS|FAIL>.json` and `latest.json`.

## Jenkins resources
| Component | Name | Limits |
|---|---|---|
| Controller container | fa23-bse-011-jenkins-controller | 1.5 GB, 1.5 CPU |
| Agent container | fa23-bse-011-jenkins-agent | 1 GB, 1 CPU |
| Agent node and label | fa23-bse-011-linux | 1 executor |
| Pipeline job | fa23-bse-011-assignment-pipeline | |
| Controller volume | fa23-bse-011-jenkins-home | |
| Agent workspace volume | fa23-bse-011-agent-workspace | |
| Network | fa23-bse-011-jenkins-network | |

The controller, node and job are defined in `jenkins/controller/casc.yaml`
(Jenkins Configuration as Code and Job DSL), so the setup can be repeated exactly.

## Pipeline
Checkout, Environment Check, Install Dependencies, Test, Generate Report, Archive Artifacts,
Send Report. SCM polling (every minute) starts a build after a push. A failed test marks the
build FAILED, and the report is still generated, archived and sent.

## Demonstration
`2-DEMO.bat` gives a menu to push a deliberate defect, push the fix, stop and start the
agent, and collect Docker evidence including `docker stats`.
