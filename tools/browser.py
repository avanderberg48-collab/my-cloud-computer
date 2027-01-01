#!/usr/bin/env python3
"""A real headless browser for My Cloud: log in, register, fill forms, download.

Usage: python3 tools/browser.py '<json>'
JSON: {"url": "...", "steps": [...], "out": "files", "timeout": 30000}
Steps: {"fill": {"label": "Username", "value": "x"}}, {"click": "Sign in"},
       {"press": "Enter"}, {"goto": "https://..."}, {"wait": 1000},
       {"text": true}, {"screenshot": "files/page.png"},
       {"download": "link text"}, {"save_state": "browser/state.json"},
       {"load_state": "browser/state.json"}
Prints a JSON report with ok, per step results, page title, page text and downloads.
"""
import json
import os
import sys

def main():
    if len(sys.argv) < 2:
        print(json.dumps({"ok": False, "error": "give a JSON script"}))
        return 2
    raw = sys.argv[1]
    if os.path.isfile(raw):
        with open(raw, "r", encoding="utf-8") as fh:
            spec = json.load(fh)
    else:
        spec = json.loads(raw)

    out_dir = spec.get("out", "files")
    os.makedirs(out_dir, exist_ok=True)
    timeout = int(spec.get("timeout", 30000))
    headless = bool(spec.get("headless", True))
    report = {"ok": True, "steps": [], "downloads": []}

    try:
        from playwright.sync_api import sync_playwright
    except Exception as exc:
        print(json.dumps({"ok": False, "error": "playwright is missing: %s" % exc}))
        return 3

    with sync_playwright() as pw:
        browser = pw.chromium.launch(headless=headless, args=["--no-sandbox", "--disable-dev-shm-usage"])
        context = browser.new_context(accept_downloads=True, viewport={"width": 1280, "height": 900})
        page = context.new_page()
        page.set_default_timeout(timeout)

        def finder(scope, label):
            tries = []
            tries.append(lambda: scope.get_by_label(label, exact=False))
            tries.append(lambda: scope.get_by_placeholder(label, exact=False))
            tries.append(lambda: scope.locator("input[name='%s']" % label))
            tries.append(lambda: scope.locator("#%s" % label))
            for make in tries:
                try:
                    loc = make()
                    if loc.count() > 0:
                        return loc.first
                except Exception:
                    continue
            return None

        try:
            if spec.get("url"):
                page.goto(spec["url"], wait_until="domcontentloaded")
                report["url"] = page.url
            if spec.get("load_state"):
                try:
                    context.storage_state(path=spec["load_state"])
                except Exception:
                    pass

            for step in spec.get("steps", []):
                if "goto" in step:
                    page.goto(step["goto"], wait_until="domcontentloaded")
                    report["steps"].append({"goto": page.url})
                elif "fill" in step:
                    spec_fill = step["fill"]
                    loc = finder(page, spec_fill.get("label", ""))
                    if loc is None:
                        report["steps"].append({"fill": spec_fill.get("label"), "ok": False, "why": "field not found"})
                    else:
                        loc.fill(str(spec_fill.get("value", "")))
                        report["steps"].append({"fill": spec_fill.get("label"), "ok": True})
                elif "click" in step:
                    text = step["click"]
                    clicked = False
                    for maker in (
                        lambda: page.get_by_role("button", name=text, exact=False),
                        lambda: page.get_by_text(text, exact=False),
                        lambda: page.locator("[value='%s']" % text),
                        lambda: page.locator("input[type=submit]"),
                    ):
                        try:
                            loc = maker()
                            if loc.count() > 0:
                                loc.first.click()
                                clicked = True
                                break
                        except Exception:
                            continue
                    page.wait_for_load_state("domcontentloaded")
                    report["steps"].append({"click": text, "ok": clicked})
                elif "press" in step:
                    page.keyboard.press(step["press"])
                    page.wait_for_load_state("domcontentloaded")
                    report["steps"].append({"press": step["press"]})
                elif "wait" in step:
                    page.wait_for_timeout(int(step["wait"]))
                    report["steps"].append({"wait": step["wait"]})
                elif "download" in step:
                    label = step["download"]
                    saved = None
                    for maker in (
                        lambda: page.get_by_text(label, exact=False),
                        lambda: page.locator("a[href*='%s']" % label),
                        lambda: page.locator("a[download]"),
                    ):
                        try:
                            loc = maker()
                            if loc.count() == 0:
                                continue
                            with page.expect_download(timeout=timeout) as dl:
                                loc.first.click()
                            d = dl.value
                            target = os.path.join(out_dir, d.suggested_filename)
                            d.save_as(target)
                            saved = target
                            break
                        except Exception:
                            continue
                    if saved:
                        report["downloads"].append({"file": saved, "bytes": os.path.getsize(saved)})
                        report["steps"].append({"download": label, "ok": True, "file": saved})
                    else:
                        report["steps"].append({"download": label, "ok": False, "why": "no download started"})
                elif "screenshot" in step:
                    path = step["screenshot"]
                    os.makedirs(os.path.dirname(path) or ".", exist_ok=True)
                    page.screenshot(path=path, full_page=True)
                    report["steps"].append({"screenshot": path})
                elif "save_state" in step:
                    path = step["save_state"]
                    os.makedirs(os.path.dirname(path) or ".", exist_ok=True)
                    context.storage_state(path=path)
                    report["steps"].append({"save_state": path})
                elif "text" in step:
                    report["steps"].append({"text": True})

            report["url"] = page.url
            report["title"] = page.title()
            try:
                body = page.inner_text("body")
            except Exception:
                body = ""
            report["page_text"] = body[:3000]
            if spec.get("save_state"):
                context.storage_state(path=spec["save_state"])
        except Exception as exc:
            report["ok"] = False
            report["error"] = str(exc)[:400]
        finally:
            try:
                browser.close()
            except Exception:
                pass

    print(json.dumps(report)[:6000])
    return 0 if report.get("ok") else 1

if __name__ == "__main__":
    sys.exit(main())
