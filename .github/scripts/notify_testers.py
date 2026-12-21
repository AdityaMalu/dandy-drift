"""Email testers a direct APK download link for a GitHub release.

Run by .github/workflows/notify-testers.yml. Uses only the Python standard
library. Testers are sent as BCC so they never see each other's addresses.
"""

import html
import json
import os
import re
import smtplib
import ssl
import sys
import time
import urllib.request
from email.message import EmailMessage

API = "https://api.github.com"


def env(name: str, required: bool = True) -> str:
    value = os.environ.get(name, "").strip()
    if required and not value:
        sys.exit(f"Missing {name}. Add it under Settings -> Secrets and variables -> Actions.")
    return value


def get_release(repo: str, tag: str, token: str) -> dict:
    path = f"/repos/{repo}/releases/tags/{tag}" if tag else f"/repos/{repo}/releases/latest"
    req = urllib.request.Request(API + path, headers={
        "Authorization": f"Bearer {token}",
        "Accept": "application/vnd.github+json",
        "User-Agent": "release-notifier",
    })
    with urllib.request.urlopen(req, timeout=30) as resp:
        return json.load(resp)


def find_apk(release: dict):
    for asset in release.get("assets", []):
        if asset["name"].lower().endswith(".apk") and asset.get("state") == "uploaded":
            return asset
    return None


def main() -> None:
    repo = env("REPO")
    token = env("GITHUB_TOKEN")
    tag = env("TAG", required=False)
    dry = os.environ.get("DRY_RUN") == "1"
    username = env("SMTP_USERNAME", required=not dry) or "sender@example.com"
    password = env("SMTP_PASSWORD", required=not dry)
    server = env("SMTP_SERVER", required=False) or "smtp.gmail.com"
    port = int(env("SMTP_PORT", required=False) or "465")
    testers = [e.strip() for e in re.split(r"[,;\s]+", env("TESTER_EMAILS")) if e.strip()]
    if not testers:
        sys.exit("TESTER_EMAILS is empty.")

    # The APK may still be uploading when the release is published: wait up to ~10 min.
    release, apk = None, None
    for attempt in range(20):
        release = get_release(repo, tag, token)
        apk = find_apk(release)
        if apk:
            break
        print(f"No APK on release yet (attempt {attempt + 1}/20), waiting 30 s...")
        time.sleep(30)
    if not apk:
        sys.exit("The release has no .apk asset, so no email was sent.")

    name = release.get("name") or release["tag_name"]
    version = release["tag_name"]
    page = release["html_url"]
    link = apk["browser_download_url"]
    size_mb = apk["size"] / (1024 * 1024)
    notes = (release.get("body") or "").strip()

    subject = f"New test version: {name}"
    text = (
        f"Hi!\n\nA new version of Dandy Drift ({version}) is ready to test.\n\n"
        f"Download the APK ({size_mb:.0f} MB) by opening this link on your Android phone:\n{link}\n\n"
        "Then open the downloaded file and tap Install. The first time, Android asks you to allow\n"
        "installs from your browser (\"Install unknown apps\"). Installing over the old version keeps your scores.\n\n"
        f"Release notes: {page}\n\nThanks for testing!\n"
    )
    notes_html = f"<pre style='white-space:pre-wrap;font-family:inherit'>{html.escape(notes[:3000])}</pre>" if notes else ""
    body_html = f"""\
<html><body style="font-family:Arial,sans-serif;line-height:1.5;color:#222">
<h2 style="color:#2e7d32">Dandy Drift {html.escape(version)} is ready to test!</h2>
<p><a href="{html.escape(link)}" style="display:inline-block;background:#2ecc71;color:#fff;padding:12px 22px;
border-radius:8px;text-decoration:none;font-weight:bold">Download the APK ({size_mb:.0f} MB)</a></p>
<p>Open this email on your <b>Android phone</b>, tap the button, then open the downloaded file and tap
<b>Install</b>. The first time, Android asks you to allow installs from your browser ("Install unknown apps").
Installing over the old version keeps your scores.</p>
{notes_html}
<p><a href="{html.escape(page)}">Full release page</a></p>
<p>Thanks for testing!</p>
</body></html>"""

    msg = EmailMessage()
    msg["Subject"] = subject
    msg["From"] = username
    msg["To"] = username  # testers go in BCC only (never written to headers)
    msg.set_content(text)
    msg.add_alternative(body_html, subtype="html")

    if os.environ.get("DRY_RUN") == "1":
        print(f"DRY RUN: would send '{subject}' to {len(testers)} tester(s) via {server}:{port}")
        print(f"APK: {apk['name']} ({size_mb:.1f} MB) -> {link}")
        print(text)
        return

    context = ssl.create_default_context()
    if port == 465:
        with smtplib.SMTP_SSL(server, port, context=context, timeout=60) as smtp:
            smtp.login(username, password)
            smtp.send_message(msg, to_addrs=[username] + testers)
    else:
        with smtplib.SMTP(server, port, timeout=60) as smtp:
            smtp.starttls(context=context)
            smtp.login(username, password)
            smtp.send_message(msg, to_addrs=[username] + testers)
    print(f"Sent '{subject}' to {len(testers)} tester(s) (BCC). APK: {apk['name']}")


if __name__ == "__main__":
    main()
