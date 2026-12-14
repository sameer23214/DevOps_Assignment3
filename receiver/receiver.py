"""Local report receiver. Run on the host computer, outside Docker."""
import json
import os
import re

from flask import Flask, jsonify, request

app = Flask(__name__)
FOLDER = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "received-reports")


@app.get("/")
def health():
    return jsonify({"service": "report receiver", "endpoint": "POST /report"})


@app.post("/report")
def receive_report():
    data = request.get_json(force=True, silent=True)
    if not isinstance(data, dict):
        return jsonify({"error": "Invalid JSON"}), 400

    os.makedirs(FOLDER, exist_ok=True)
    build = re.sub(r"\D", "", str(data.get("build_number", ""))) or "0"
    status = "PASS" if data.get("overall_status") == "PASS" else "FAIL"
    for name in (f"build-{build}-{status}.json", "latest.json"):
        with open(os.path.join(FOLDER, name), "w", encoding="utf-8") as handle:
            json.dump(data, handle, indent=4)

    print(f"[saved] build #{build} {status}: passed={data.get('passed_tests')} failed={data.get('failed_tests')}", flush=True)
    return jsonify({"status": "success"}), 200


if __name__ == "__main__":
    app.run(host="0.0.0.0", port=5001)
