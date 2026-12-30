#!/usr/bin/env python3
"""Lab 04-15: generate the demo service 'orders-api' as handed over (faulty) or as it should be (final).

  make_project.py <outdir> --variant faulty|final
The faulty variant contains EIGHT pipeline/software-asset faults. The fake token is assembled at run time so this
repository itself never contains a secret-looking string. Nothing here is deployed anywhere.
"""
import argparse
import os

FILES = {
    "faulty": {
        "app/orders.py": (
            "import hashlib\nimport subprocess\n\n\n"
            "def export(order_id):\n"
            "    subprocess.call(\"pdf-export --order \" + order_id, shell=True)\n"
            "    return hashlib.md5(order_id.encode()).hexdigest()\n"),
        "requirements.txt": "fastjsonx==2.3.0\ntinyhttpd-lab>=1.9\npdfgen-copyleft==1.2.0\n",
        "config/settings.ini": "[api]\nendpoint = https://api.corp.example.com\napi_token = \"{token}\"\n",
        "Dockerfile": "FROM python:3.8\nCOPY . /srv/orders\nRUN pip install -r /srv/orders/requirements.txt\n"
                      "CMD [\"python\", \"/srv/orders/app/orders.py\"]\n",
        "pipeline.yml": (
            "stages:\n  - {name: secrets, run: secrets_scan}\n"
            "  - {name: sast, run: bandit, continue-on-error: true}\n"
            "  - {name: dependencies, run: dep_check}\n  - {name: sbom, run: cyclonedx}\n"
            "  - {name: build, run: package}\n  - {name: sign, run: ed25519_sign, enabled: false}\n"),
    },
    "final": {
        "app/orders.py": (
            "import hashlib\nimport subprocess\n\n\n"
            "def export(order_id):\n"
            "    if not order_id.isdigit():\n"
            "        raise ValueError(\"order id must be numeric\")\n"
            "    subprocess.run([\"pdf-export\", \"--order\", order_id], check=True)\n"
            "    return hashlib.sha256(order_id.encode()).hexdigest()\n"),
        "requirements.txt": "fastjsonx==2.4.1\ntinyhttpd-lab==1.9.2\npdfgen-permissive==1.4.0\n",
        "config/settings.ini": "[api]\nendpoint = https://api.corp.example.com\n# api_token comes from the API_TOKEN environment variable (secret store)\n",
        "Dockerfile": "FROM python:3.12-slim\nRUN useradd --system --uid 10001 app\nCOPY --chown=app:app . /srv/orders\n"
                      "RUN pip install --no-cache-dir -r /srv/orders/requirements.txt\nUSER app\n"
                      "CMD [\"python\", \"/srv/orders/app/orders.py\"]\n",
        "pipeline.yml": (
            "stages:\n  - {name: secrets, run: secrets_scan}\n  - {name: sast, run: bandit}\n"
            "  - {name: dependencies, run: dep_check}\n  - {name: sbom, run: cyclonedx}\n"
            "  - {name: build, run: package}\n  - {name: sign, run: ed25519_sign}\n"),
    },
}


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("outdir")
    ap.add_argument("--variant", choices=FILES, required=True)
    a = ap.parse_args()
    token = "lab" + "tok" + "_" + "Q7v2Lm9Xc4Rt8Wn1Zp6Ks3Hd5Fj0Bg"
    for rel, text in FILES[a.variant].items():
        p = os.path.join(a.outdir, rel)
        os.makedirs(os.path.dirname(p) or ".", exist_ok=True)
        with open(p, "w", encoding="utf-8") as fh:
            fh.write(text.replace("{token}", token))
    print(f"{a.variant} project written to {a.outdir}")


if __name__ == "__main__":
    main()
