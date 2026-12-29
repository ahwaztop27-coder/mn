import hashlib
import json
import os
import re
from pathlib import Path
import requests
from google.oauth2 import service_account
from google.auth.transport.requests import Request

BASE = os.environ["NOBAT_BASE_URL"].rstrip("/") + "/"
USERNAME = os.environ["NOBAT_ADMIN_USER"]
PASSWORD = os.environ["NOBAT_ADMIN_PASSWORD"]
PROJECT_ID = os.environ["FIREBASE_PROJECT_ID"]
DEVICE_TOKEN = os.environ["FIREBASE_MANAGER_FCM_TOKEN"]
SERVICE_ACCOUNT = json.loads(os.environ["FIREBASE_SERVICE_ACCOUNT_JSON"])
STATE_FILE = Path(".notifier_state.json")

def load_state():
    try:
        return json.loads(STATE_FILE.read_text(encoding="utf-8"))
    except Exception:
        return {"initialized": False, "known_ids": []}

def save_state(state):
    STATE_FILE.write_text(json.dumps(state, ensure_ascii=False), encoding="utf-8")

def booking_key(row):
    # Include the server record ID and creation data so ID reuse after clearing logs
    # does not suppress notifications for a genuinely new booking.
    raw = "|".join(str(row.get(k, "")) for k in ("id", "time", "date_only", "msg"))
    return hashlib.sha256(raw.encode("utf-8")).hexdigest()

def access_token():
    credentials = service_account.Credentials.from_service_account_info(
        SERVICE_ACCOUNT,
        scopes=["https://www.googleapis.com/auth/firebase.messaging"],
    )
    credentials.refresh(Request())
    return credentials.token

def send_notification(token, row):
    msg = str(row.get("msg", ""))
    match = re.search(r"نام\s*[:：]\s*([^\n]+)", msg)
    customer = match.group(1).strip() if match else "مشتری جدید"
    date = str(row.get("date_only", ""))
    body = customer + ((" • " + date) if date else "")
    payload = {"message": {
        "token": DEVICE_TOKEN,
        "notification": {"title": "نوبت جدید ثبت شد", "body": body},
        "data": {"appointment_id": str(row.get("id", "")), "queue_no": str(row.get("queue_no", "")), "date": date},
        "android": {"priority": "high"},
    }}
    response = requests.post(
        "https://fcm.googleapis.com/v1/projects/" + PROJECT_ID + "/messages:send",
        headers={"Authorization": "Bearer " + token, "Content-Type": "application/json"},
        json=payload, timeout=25,
    )
    if response.status_code >= 300:
        raise RuntimeError("FCM error " + str(response.status_code) + ": " + response.text[:400])

def main():
    if not all([USERNAME, PASSWORD, PROJECT_ID, SERVICE_ACCOUNT, DEVICE_TOKEN]):
        raise SystemExit("Required GitHub Actions secrets are missing.")
    session = requests.Session()
    login = session.post(BASE + "auth.php?action=login",
        json={"username": USERNAME, "password": PASSWORD}, timeout=25)
    login.raise_for_status()
    if login.json().get("status") != "ok":
        raise RuntimeError("Manager login was rejected.")
    response = session.get(BASE + "admin_data.php?action=appointments", timeout=25)
    response.raise_for_status()
    rows = response.json()
    if not isinstance(rows, list):
        raise RuntimeError("Unexpected appointments API response.")
    current = {booking_key(r): r for r in rows if isinstance(r, dict) and r.get("id") is not None}
    state = load_state()
    if not state.get("initialized"):
        state["known_ids"] = sorted(current.keys())
        state["initialized"] = True
        save_state(state)
        print("Initialized with " + str(len(current)) + " existing appointments; historical alerts skipped.")
        return
    known = set(state.get("known_ids", []))
    unseen = [r for key, r in current.items() if key not in known]
    if not unseen:
        print("No new appointments.")
        return
    token = access_token()
    for row in sorted(unseen, key=lambda x: int(x.get("id", 0))):
        send_notification(token, row)
        known.add(booking_key(row))
        state["known_ids"] = sorted(known)[-5000:]
        save_state(state)
        print("Push notification sent for booking id " + str(row["id"]))

if __name__ == "__main__":
    main()
