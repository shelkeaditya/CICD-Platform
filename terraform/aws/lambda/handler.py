"""SNS -> Discord forwarder. Webhook URL lives in SSM Parameter Store (SecureString)."""
import json
import os
import time
import urllib.request

import boto3

_MAX_RETRIES = 3
_BACKOFF_BASE = 1.5  # seconds

_ssm = boto3.client("ssm")
_webhook = None


def _get_webhook():
    global _webhook
    if _webhook is None:
        _webhook = _ssm.get_parameter(
            Name=os.environ["WEBHOOK_PARAM"], WithDecryption=True
        )["Parameter"]["Value"]
    return _webhook


def _post_to_discord(webhook_url: str, content: str, attempt: int = 0) -> bool:
    """POST to Discord webhook with exponential backoff retries."""
    req = urllib.request.Request(
        webhook_url,
        data=json.dumps({"content": content}).encode(),
        headers={"Content-Type": "application/json", "User-Agent": "cicd-platform-notifier"},
    )
    try:
        urllib.request.urlopen(req, timeout=10)
        return True
    except Exception as exc:
        if attempt < _MAX_RETRIES:
            wait = _BACKOFF_BASE ** (attempt + 1)
            print(f"Discord POST failed (attempt {attempt + 1}/{_MAX_RETRIES}): {exc}; retrying in {wait}s")
            time.sleep(wait)
            return _post_to_discord(webhook_url, content, attempt + 1)
        print(f"failed to forward SNS message to Discord after {_MAX_RETRIES} retries: {exc}")
        return False


def handler(event, context):
    for record in event["Records"]:
        sns = record["Sns"]
        content = f"**{sns.get('Subject') or 'Notification'}\n{sns['Message']}"[:1900]
        _post_to_discord(_get_webhook(), content)
    return {"ok": True}
