"""Send the validated Compose release to the VM through Azure Managed Run Command."""

import base64
import io
import json
import os
from pathlib import Path
import re
import subprocess
import sys
import tarfile
import time
from urllib.error import HTTPError
from urllib.request import Request, urlopen


SERVICES = ("radio-service", "web-service", "discord-service")
ROOT = Path(__file__).resolve().parents[2]


def read_images(directory, repository, revision):
    images = {}
    for service in SERVICES:
        commit, ref = (directory / f"{service}.digest").read_text().splitlines()
        expected = f"ghcr.io/{repository.lower()}/{service}@sha256:"
        if commit != revision or not re.fullmatch(re.escape(expected) + r"[a-f0-9]{64}", ref):
            raise ValueError(f"Invalid CI digest for {service}.")
        images[service] = ref
    return images


def release_bundle(images):
    services = {service: {"restart": "unless-stopped"} for service in ("postgres", *SERVICES)}
    for service, image in images.items():
        services[service]["image"] = image
    override = json.dumps({"services": services}).encode()

    bundle = io.BytesIO()
    with tarfile.open(fileobj=bundle, mode="w:gz") as archive:
        for path in ("compose.yaml", "infra/compose.azure.yaml", "infra/Caddyfile"):
            archive.add(ROOT / path, arcname=path)
        member = tarfile.TarInfo("images.json")
        member.size = len(override)
        archive.addfile(member, io.BytesIO(override))
    return base64.b64encode(bundle.getvalue()).decode()


def arm_request(url, token, body=None):
    request = Request(url, headers={"Authorization": f"Bearer {token}"})
    if body is not None:
        request.method = "PUT"
        request.add_header("Content-Type", "application/json")
        request.data = json.dumps(body).encode()
    with urlopen(request, timeout=30) as response:
        content = response.read()
    return json.loads(content) if content else {}


def deploy(images, revision):
    environment = os.environ
    dns_label = environment.get("PUBLIC_DNS_LABEL", "")
    public_host = ""
    if dns_label:
        if not re.fullmatch(r"[a-z][a-z0-9-]{1,61}[a-z0-9]", dns_label):
            raise ValueError("Invalid H5_PUBLIC_DNS_LABEL.")
        public_host = f"{dns_label}.{environment['AZURE_LOCATION']}.cloudapp.azure.com"
    discord_enabled = environment.get("DISCORD_ENABLED", "")
    if discord_enabled not in ("", "true", "false"):
        raise ValueError("H4_DISCORD_ENABLED must be true or false.")
    secret_names = ["POSTGRES_PASSWORD", "SERVICE_TOKEN"]
    if discord_enabled == "true":
        secret_names.append("DISCORD_TOKEN")
    protected = []
    for name in secret_names:
        value = environment.get(name, "")
        if not value:
            raise ValueError(f"Missing deployment secret for {name}.")
        protected.append({"name": name, "value": value})

    prefix = environment["H4_NAME_PREFIX"]
    subscription = environment["AZURE_SUBSCRIPTION_ID"]
    run_id = environment["GITHUB_RUN_ID"]
    run_attempt = environment["GITHUB_RUN_ATTEMPT"]
    command = f"hito4-{run_id}-{run_attempt}"
    if not re.fullmatch(r"hito4-[0-9]+-[0-9]+", command):
        raise ValueError("Invalid GitHub Actions run identifier.")
    url = (
        f"https://management.azure.com/subscriptions/{subscription}/resourceGroups/{prefix}-rg"
        f"/providers/Microsoft.Compute/virtualMachines/{prefix}-vm/runCommands/{command}"
        "?api-version=2024-07-01"
    )
    script = (ROOT / "infra/cd/release.sh").read_text()
    body = {
        "location": environment["AZURE_LOCATION"],
        "properties": {
            "source": {"script": script},
            "parameters": [
                {"name": "RELEASE_SHA", "value": revision},
                {"name": "DISCORD_ENABLED", "value": discord_enabled or "false"},
                {"name": "PUBLIC_HOST", "value": public_host},
                {"name": "COMPOSE_BUNDLE", "value": release_bundle(images)},
            ],
            "protectedParameters": protected,
            "asyncExecution": True,
            "timeoutInSeconds": 600,
        },
    }
    token = subprocess.check_output(
        ["az", "account", "get-access-token", "--query", "accessToken", "-o", "tsv"],
        text=True,
    ).strip()
    arm_request(url, token, body)

    deadline = time.monotonic() + 660
    while time.monotonic() < deadline:
        try:
            result = arm_request(url + "&%24expand=instanceView", token)
        except HTTPError as error:
            if error.code not in (404, 429, 500, 502, 503, 504):
                raise
            time.sleep(8)
            continue
        properties = result.get("properties", {})
        view = properties.get("instanceView") or {}
        state = view.get("executionState")
        output = view.get("output") or ""
        if state == "Succeeded" and view.get("exitCode") == 0:
            if f"H4_READY {revision}" not in output.splitlines():
                raise RuntimeError("The VM did not confirm the requested release.")
            return public_host
        if state in ("Failed", "Canceled", "TimedOut") or properties.get("provisioningState") == "Failed":
            stages = re.findall(r"^H4_(?:STAGE|ERROR) [a-z-]+$", output, re.MULTILINE)
            raise RuntimeError("Deployment on the VM failed. " + " | ".join(stages[-4:]))
        time.sleep(8)
    raise TimeoutError("Azure did not confirm the deployment before the deadline.")


def main():
    revision = os.environ["RELEASE_SHA"]
    if not re.fullmatch(r"[a-f0-9]{40}", revision):
        raise ValueError("Invalid release commit.")
    repository = os.environ["GITHUB_REPOSITORY"]
    images = read_images(Path(sys.argv[1]), repository, revision)
    public_host = deploy(images, revision)
    summary = f"### Deployed `{revision}` in `{os.environ['AZURE_LOCATION']}`\n\n"
    summary += "PostgreSQL, API and web passed readiness checks.\n\n"
    if public_host:
        summary += f"Public HTTPS: https://{public_host}\n\n"
    summary += "".join(f"- `{image}`\n" for image in images.values())
    with open(os.environ["GITHUB_STEP_SUMMARY"], "a") as report:
        report.write(summary)
    print(f"Verified release {revision}")


if __name__ == "__main__":
    try:
        main()
    except HTTPError as error:
        sys.exit(f"Azure Managed Run Command returned HTTP {error.code}.")
    except (OSError, ValueError, RuntimeError) as error:
        sys.exit(str(error))
