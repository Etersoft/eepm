"""Report this child pipeline before merging its artifacts with past results."""

import argparse
from pathlib import Path
from xml.etree import ElementTree as ET


def row(name, passed, failed, skipped, missing):
    print(f"{name:<24} {passed:>6} {failed:>6} {skipped:>8} {missing:>8}")


def report_suite(report, name, apps, success, failure, problems, skipped=()):
    suite = ET.SubElement(report, "testsuite", name=name, tests=str(len(apps)))
    passed = failed = omitted = missing = 0
    for app in apps:
        case = ET.SubElement(suite, "testcase", classname=name, name=app)
        ok, error = Path(success.format(app)), Path(failure.format(app))
        if app in skipped:
            omitted += 1
            ET.SubElement(case, "skipped", message="p11 download failed")
            continue
        if error.is_file():
            failed += 1
            message = str(error)
        elif ok.is_file():
            passed += 1
            continue
        else:
            missing += 1
            message = "No result: check the job and its artifacts"
        ET.SubElement(case, "failure", message=message).text = message
        problems.append(f"{name} / {app}: {message}")
    suite.set("failures", str(failed + missing))
    suite.set("skipped", str(omitted))
    row(name, passed, failed, omitted, missing)
    return passed, failed, omitted, missing


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("images")
    parser.add_argument("--download", action="store_true")
    parser.add_argument("apps", nargs="+")
    args = parser.parse_args()
    report = ET.Element("testsuites")
    problems = []
    skipped = set()
    missing = 0
    row("Check", "Passed", "Failed", "Skipped", "Missing")
    if args.download:
        _, _, _, missing = report_suite(report, "Download (p11)", args.apps,
                                        "ipfs/logs/{}-download.log", "ipfs/errors/{}-download.log", problems)
        if Path("ipfs/failed").is_file():
            skipped = set(Path("ipfs/failed").read_text().splitlines())

    systems = sorted(p for p in Path("epm-results").glob("*") if p.is_dir())
    installs = []
    images = []
    for system in systems:
        image = system / "image"
        images.append(image.read_text().strip() if image.is_file() else f"unknown ({system.name})")
        counts = report_suite(report, system.name, args.apps,
                              f"{system}/epm-logs/{{}}.log", f"{system}/epm-errors/{{}}.log",
                              problems, skipped)
        installs.append(counts)
        missing += counts[3]
    if len(installs) > 1:
        row("All installations", *map(sum, zip(*installs)))
    if sorted(images) != sorted(args.images.split()):
        missing += 1
        message = f"Expected images: {args.images}; received results: " + ", ".join(images)
        suite = ET.SubElement(report, "testsuite", name="Artifacts", tests="1", failures="1")
        case = ET.SubElement(suite, "testcase", classname="Artifacts", name="System coverage")
        ET.SubElement(case, "failure", message=message).text = message
        problems.append(message)
    for problem in problems:
        print(problem)
    ET.ElementTree(report).write("summary.xml", encoding="utf-8", xml_declaration=True)
    # GitLab still collects JUnit on failure. Only missing evidence blocks publication.
    if missing:
        raise SystemExit(1)


if __name__ == "__main__":
    main()
