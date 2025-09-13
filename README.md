# Jenkins on a Single-Node Kubernetes Cluster Using Minikube

This repository provides a local development environment by deploying Jenkins on a single-node Kubernetes cluster using Minikube.

---

## Table of Contents

- [Project Structure](#project-structure)
- [Prerequisites](#prerequisites)
- [Deployment Instructions](#deployment-instructions)
- [Jenkins Setup](#jenkins-setup)
  - [Plugins](#1-plugins)
  - [Credentials](#2-credentials)
  - [Kubernetes Server Certificate Key](#3-kubernetes-server-certificate-key)
  - [Credentials for Service Account](#4-credentials-for-service-account)
  - [Kubernetes Cloud Configurations](#5-kubernetes-cloud-configurations)
  - [Jenkins Agents](#6-jenkins-agents)
    - [Docker Agent](#docker-agent)
    - [Terraform Agent](#terraform-agent)
- [Security Considerations](#security-considerations)

---

## Project Structure

```
.
├── k8s-manifests/                    # Kubernetes manifest files directory
│   ├── deploy.yaml                   # Deployment for Jenkins master node
│   ├── pv.yaml                       # Persistent Volume and Persistent Volume Claim
│   ├── sa.yaml                       # Service Account, ClusterRole, and ClusterRoleBinding for Jenkins
│   ├── svc-internal.yaml             # ClusterIP service for internal Jenkins communication
│   └── svc-nodeport.yaml             # NodePort service to expose Jenkins UI outside the cluster
├── deploy.sh                         # Deployment script
└── README.md                         # Project documentation
```

---

## Prerequisites

Ensure the following tools are installed:

- [Docker](https://docs.docker.com/engine/install/)
- [kubectl](https://kubernetes.io/docs/tasks/tools/)
- [Minikube](https://minikube.sigs.k8s.io/docs/start)

---

## Deployment Instructions

> **Note:** The deployment script creates the `jenkins` namespace and deploys Jenkins into it. Ensure Minikube is running before executing the script.

```bash
# 1. Make the deployment script executable
chmod +x deploy.sh

# 2. Run the deployment script
./deploy.sh
```

---

## Jenkins Setup

> **Note:** Run `minikube ip` in your terminal to retrieve minikube exposed IP address. To access Jenkins UI use `http://<minikube_ip>:32000/`

The following instructions describe how to configure Jenkins.

### 1. Plugins

After accessing the Jenkins UI in your browser and completing the initial setup, go to:

`Manage Jenkins` → `Plugins`

Install the following plugins:

- Docker
- Kubernetes

---

### 2. Credentials

Navigate to `Manage Jenkins` → `Credentials` → `Global` → `Add Credentials`.

Add the following credentials in Jenkins:

- **GitHub:**
  - **Kind:** SSH Username with private key
  - **Username:** `git`

- **DockerHub:**
  - **Kind:** Username with password
  - **Username:** _Docker Hub username_
  - **Password:** _Docker Hub access token_

---

### 3. Kubernetes Server Certificate Key

To retrieve the Kubernetes server certificate key, run:

```bash
kubectl get secret -n jenkins $(kubectl get sa jenkins-controller -n jenkins -o jsonpath="{.secrets[0].name}") -o jsonpath="{.data['ca\.crt']}"
```

---

### 4. Credentials for Service Account

For Kubernetes v1.24 and later, the default ServiceAccount token is not auto-created. To allow Jenkins to authenticate with the Kubernetes API:

1. Generate a token:
   ```bash
   kubectl create token jenkins-controller -n jenkins --duration=8760h
   ```

2. In Jenkins, navigate to:
   `Manage Jenkins` → `Credentials` → `Global` → `Add Credentials`

3. Create new credentials:
   - **Kind:** Secret text
   - **Secret:** Paste the token generated above

> **Note:** The token is valid for 1 year. Rotate it before expiration and store it securely.

> **Security Warning:** The token provides cluster access. Treat it as sensitive and never expose it in logs or code.

---

### 5. Kubernetes Cloud Configurations

1. In Jenkins, navigate to:  
   `Manage Jenkins` → `Clouds` → `Add a new cloud` → `Kubernetes`

2. Fill in the following:
   - **Kubernetes URL:** `https://kubernetes.default`
   - **Kubernetes server certificate key:** Paste the [certificate key](#3-kubernetes-server-certificate-key)
   - **Kubernetes Namespace:** `jenkins`
   - **Credentials:** Use the [created service account token](#4-credentials-for-service-account)

---

### 6. Jenkins Agents

Configure Jenkins agent pod templates as follows:

- **Namespace:** `jenkins`
- **Containers:**
  - **Name:** `jnlp`
  - **Docker Image:** _docker image_
  - **Working Directory:** `/home/jenkins/agent`
  - **Arguments to pass to the command:** `${JENKINS_URL}`
  - **Environment Variables:**
    - **Key:** `JENKINS_URL`
    - **Value:** `http://jenkins-internal.jenkins.svc.cluster.local:8080`
- **Service Account:** `jenkins-controller`
- **Workspace Volume:** `EmptyDir`

> **Note:** You can find a suitable JNLP-compatible Jenkins agent image in the list of official DockerHub repositories maintained by Jenkins.

> **Note:** Use a SHA digest in the Docker image tag to ensure consistent builds.

---

#### Docker Agent

To enable Docker-in-Docker functionality, add the following volume:

- **Volumes:**
  - **Host Path Volume:**
    - **Host Path:** `/var/run/docker.sock`
    - **Mount Path:** `/var/run/docker.sock`

---

#### Terraform Agent

Additional configuration for a Terraform-specific agent will be added in the future updates.

---

## Cleanup

To remove Jenkins and all associated resources:

```bash
# Delete the Jenkins namespace (removes all resources)
kubectl delete namespace jenkins

# Clean up the persistent volume data (optional)
minikube ssh
sudo rm -rf /mnt/data/jenkins
exit
```

---

## Troubleshooting

### Common Issues

**Jenkins pod stuck in Pending state:**
- Check if the persistent volume directory exists: `minikube ssh` then `ls -la /mnt/data/jenkins`
- Ensure proper permissions: `sudo chown docker:1000 /mnt/data/jenkins`

**Cannot access Jenkins UI:**
- Verify Minikube IP: `minikube ip`
- Check service status: `kubectl get svc -n jenkins`
- Ensure NodePort service is running: `kubectl get svc jenkins -n jenkins`

**Jenkins agent connection issues:**
- Verify internal service: `kubectl get svc jenkins-internal -n jenkins`
- Check Jenkins URL in agent configuration matches: `http://jenkins-internal.jenkins.svc.cluster.local:8080`

**Token authentication failures:**
- Generate new token: `kubectl create token jenkins-controller -n jenkins --duration=8760h`
- Verify ServiceAccount exists: `kubectl get sa jenkins-controller -n jenkins`

---

## Security Considerations

This setup is intended for **local development only** using Minikube and is **not hardened for production**.

- Jenkins runs as a non-root user (`runAsUser`, `fsGroup`) to avoid privilege escalation.
- A dedicated ServiceAccount is used with RBAC permissions to manage Kubernetes resources.
- Persistent data is stored using a `hostPath` volume on the local node.
