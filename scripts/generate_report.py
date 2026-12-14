"""Turn pytest's JUnit XML into reports/test-report.json (standard library only)."""
import datetime
import json
import os
import xml.etree.ElementTree as ET

JUNIT_FILE = "reports/junit.xml"
REPORT_FILE = "reports/test-report.json"


def read_tests():
    tests = []
    for case in ET.parse(JUNIT_FILE).getroot().iter("testcase"):
        result, message = "PASS", ""
        for child in case:
            if child.tag in ("failure", "error", "skipped"):
                result = {"failure": "FAIL", "error": "ERROR", "skipped": "SKIPPED"}[child.tag]
                message = child.get("message", "")
                break
        tests.append({"name": case.get("name"), "result": result, "message": message})
    return tests


def main():
    note = ""
    try:
        tests = read_tests()
    except (OSError, ET.ParseError) as error:
        tests, note = [], f"Tests did not produce a result file: {error}"

    passed = sum(t["result"] == "PASS" for t in tests)
    failed = sum(t["result"] in ("FAIL", "ERROR") for t in tests)
    report = {
        "job_name": os.getenv("JOB_NAME", "local"),
        "build_number": os.getenv("BUILD_NUMBER", "0"),
        "agent_name": os.getenv("NODE_NAME", "local"),
        "commit_sha": os.getenv("GIT_COMMIT", "unknown"),
        "timestamp": datetime.datetime.now(datetime.timezone.utc).isoformat(),
        "total_tests": len(tests),
        "passed_tests": passed,
        "failed_tests": failed,
        "overall_status": "PASS" if tests and failed == 0 else "FAIL",
        "note": note,
        "tests": tests,
    }
    os.makedirs("reports", exist_ok=True)
    with open(REPORT_FILE, "w", encoding="utf-8") as handle:
        json.dump(report, handle, indent=4)
    print(json.dumps(report, indent=4))


if __name__ == "__main__":
    main()
