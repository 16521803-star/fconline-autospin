# FC Online Auto-Spin Script

Automatically spin N times on the [FC Online EPL Event](https://epl.fconline.garena.vn/) using a session copied directly from your browser — no code editing required.

---

## ✅ Requirements

- **Python 3.6+** (no external packages needed — uses only the standard library)
- A valid browser session on [epl.fconline.garena.vn](https://epl.fconline.garena.vn/)

Check your Python version:
```bash
python --version
```

---

## 🚀 How to Run

### Step 1 — Copy your curl command from the browser

1. Open **Chrome** and go to [https://epl.fconline.garena.vn/](https://epl.fconline.garena.vn/)
2. Log in to your account
3. Open **DevTools** → `F12` or `Ctrl+Shift+I`
4. Go to the **Network** tab
5. Click **Spin** once on the website (to trigger a real request)
6. In the Network tab, find the `spin` request
7. **Right-click** on it → **Copy** → **Copy as cURL (cmd)**

   > ⚠️ Make sure to choose **"Copy as cURL (cmd)"** (the Windows CMD version), **not** the bash version.

   ![How to copy as cURL (cmd) from Chrome DevTools](how_to_copy_curl.png)

---

### Step 2 — Run the script

Choose the option that fits your machine:

#### 🐍 Option A — Python (if Python is installed)
```bash
python spin.py
```

#### 🪟 Option B — PowerShell (no install needed, built into Windows)

Right-click `spin.ps1` → **"Run with PowerShell"**

Or from a terminal:
```powershell
powershell -ExecutionPolicy Bypass -File .\spin.ps1
```

> Both options have identical behavior — paste your curl, enter n, done.

---

### Step 3 — Paste your curl and enter inputs

The script will prompt you interactively:

```
============================================================
  FC Online Auto-Spin
============================================================

Paste your curl (CMD) command below.
When finished, press Enter on an empty line:
------------------------------------------------------------
curl "https://epl.fconline.garena.vn/api/user/spin" ^
  -H "accept: application/json" ^
  ...
  --data-raw "{}"
                          ← (press Enter one more time here)

Parsing curl command... OK
  URL    : https://epl.fconline.garena.vn/api/user/spin
  Method : POST
  Headers: 14 found

Number of spins (n): 180
Delay between spins in seconds [default 0, press Enter]:

Starting 180 spin(s) | Delay: 0s
============================================================
  [   1] ✓  Reward: Gói WS, DCB, CH, No.7 114+               | Spins left: 157
  [   2] ✓  Reward: Gói 25DP, WS, DCB, CH, No.7, LE 114+     | Spins left: 156
  ...
  [ 158] ✓  Reward: Gói FAC, 25DP, WS, DCB, CH, No.7 113+    | Spins left: 0
  [ 159] ✗  score_not_enough — no spins left.
============================================================
Done! ✓ Success: 158  ✗ Failed: 0  (out of 159 attempts)
```

---

## ⚙️ Script Behavior

| Feature | Details |
|---|---|
| **Input** | Paste a raw CMD curl command — no code editing needed |
| **Auto-stop** | Stops immediately when `score_not_enough` is returned |
| **Delay** | Configurable delay between requests (default: 0 seconds) |
| **Output** | Shows reward name and spins remaining for each spin |
| **Error handling** | Displays HTTP errors and unexpected responses clearly |

---

## 🔄 Updating Your Session (When Cookies Expire)

Your session cookies (`sessionid`, `csrftoken`) will expire after some time.  
When requests start returning errors (e.g., HTTP 403), simply:

1. Log in again on the website
2. Copy a fresh curl command from DevTools (repeat Step 1)
3. Paste the new curl when you next run the script

> No code editing required — the session is read from the curl you paste each run.

---

## 📁 Files

| File | Description |
|---|---|
| `spin.py` | Python script — requires Python 3.6+ |
| `spin.ps1` | PowerShell script — works on any Windows, no install needed |
| `how_to_copy_curl.png` | Screenshot guide for copying curl from Chrome |
| `README.md` | This file |
