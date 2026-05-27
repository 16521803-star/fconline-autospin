"""
spin.py - Auto Spin Script for FC Online EPL Event
Paste your curl (CMD) command copied from browser DevTools to spin n times.
"""
import urllib.request
import urllib.error
import json
import time
import sys
import shlex


# ─────────────────────────────────────────────
#  CMD curl parser
# ─────────────────────────────────────────────

def join_continuation_lines(text: str) -> str:
    """Join CMD-style line continuations (lines ending with bare ^)."""
    lines = text.splitlines()
    result = []
    pending = ""
    for line in lines:
        rstripped = line.rstrip()
        if rstripped.endswith("^"):
            # Remove trailing ^ (and any space before it) and accumulate
            pending += rstripped[:-1].rstrip() + " "
        else:
            result.append(pending + line.strip())
            pending = ""
    if pending:
        result.append(pending.strip())
    return " ".join(result)


def unescape_cmd(text: str) -> str:
    """
    Unescape CMD escape sequences character-by-character.
    In CMD, ^ is the escape character: ^X -> X for any character X.
    So ^" -> ", ^^ -> ^, ^$ -> $, ^{ -> {, etc.
    """
    result = []
    i = 0
    while i < len(text):
        if text[i] == "^" and i + 1 < len(text):
            result.append(text[i + 1])  # append the escaped char literally
            i += 2
        else:
            result.append(text[i])
            i += 1
    return "".join(result)


def parse_curl(curl_cmd: str):
    """
    Parse a (already unescaped) curl command string.
    Returns: (url, headers_dict, body_bytes, method_str)
    """
    try:
        tokens = shlex.split(curl_cmd)
    except ValueError as e:
        # Fallback: naive split (may break on quoted values with spaces)
        print(f"  [warn] shlex parse failed ({e}), using fallback split.")
        tokens = curl_cmd.split()

    url = None
    headers = {}
    body = "{}"
    method = None

    i = 0
    while i < len(tokens):
        tok = tokens[i]

        if tok.lower() == "curl":
            i += 1

        elif tok in ("-H", "--header") and i + 1 < len(tokens):
            header_str = tokens[i + 1]
            if ": " in header_str:
                key, val = header_str.split(": ", 1)
                headers[key.lower()] = val
            i += 2

        elif tok in ("-b", "--cookie") and i + 1 < len(tokens):
            headers["cookie"] = tokens[i + 1]
            i += 2

        elif tok in ("--data-raw", "--data", "-d", "--data-binary") and i + 1 < len(tokens):
            body = tokens[i + 1]
            i += 2

        elif tok in ("-X", "--request") and i + 1 < len(tokens):
            method = tokens[i + 1].upper()
            i += 2

        elif tok in ("-L", "--location", "--compressed", "-k", "--insecure",
                     "--silent", "-s", "--no-keepalive", "--http1.1"):
            i += 1  # skip flags that take no value

        elif not tok.startswith("-") and tok.startswith("http"):
            url = tok
            i += 1

        else:
            i += 1

    if method is None:
        method = "POST" if body else "GET"

    return url, headers, body.encode("utf-8"), method


# ─────────────────────────────────────────────
#  Input helpers
# ─────────────────────────────────────────────

def read_curl_from_stdin() -> str:
    """
    Prompt the user to paste a multi-line CMD curl command.
    Reading stops when the user submits an empty line after content.
    """
    print("=" * 60)
    print("  FC Online Auto-Spin")
    print("=" * 60)
    print()
    print("Paste your curl (CMD) command below.")
    print("When finished, press Enter on an empty line:")
    print("-" * 60)

    lines = []
    while True:
        try:
            line = input()
        except EOFError:
            break
        # Stop on blank line after we have some content
        if line.strip() == "" and lines:
            break
        lines.append(line)

    # Strip trailing blank lines
    while lines and lines[-1].strip() == "":
        lines.pop()

    return "\n".join(lines)


def ask_int(prompt: str, default: int = None) -> int:
    while True:
        raw = input(prompt).strip()
        if raw == "" and default is not None:
            return default
        try:
            return int(raw)
        except ValueError:
            print("  Please enter a valid integer.")


def ask_float(prompt: str, default: float = 0.0) -> float:
    raw = input(prompt).strip()
    if raw == "":
        return default
    try:
        return float(raw)
    except ValueError:
        print(f"  Invalid value, using default {default}.")
        return default


# ─────────────────────────────────────────────
#  Spin logic
# ─────────────────────────────────────────────

def do_spin(spin_num: int, url: str, headers: dict, body: bytes, method: str) -> str:
    """
    Perform one spin request.
    Returns: 'success' | 'no_score' | 'fail'
    """
    req = urllib.request.Request(url, data=body, headers=headers, method=method)
    try:
        with urllib.request.urlopen(req) as resp:
            raw = resp.read().decode("utf-8")
        try:
            data = json.loads(raw)
        except json.JSONDecodeError:
            print(f"  [{spin_num:>4}] ✓  HTTP 200 | {raw[:120]}")
            return "success"

        status = data.get("status", "")
        error_code = data.get("error_code", "")

        if status == "successful":
            payload = data.get("payload", {})
            spins_left = payload.get("user", {}).get("spin_times", "?")
            reward = payload.get("reward", {})
            product = reward.get("product_name", "Unknown")
            # Fix garbled UTF-8 if needed (the API sometimes returns mojibake)
            print(f"  [{spin_num:>4}] ✓  Reward: {product:<45}  | Spins left: {spins_left}")
            return "success"

        elif error_code == "score_not_enough":
            print(f"  [{spin_num:>4}] ✗  score_not_enough — no spins left.")
            return "no_score"

        else:
            print(f"  [{spin_num:>4}] ✗  Unexpected response: {raw[:120]}")
            return "fail"

    except urllib.error.HTTPError as e:
        err_body = e.read().decode("utf-8", errors="replace")
        print(f"  [{spin_num:>4}] ✗  HTTP {e.code}: {err_body[:120]}")
        return "fail"

    except Exception as e:
        print(f"  [{spin_num:>4}] ✗  Error: {e}")
        return "fail"


# ─────────────────────────────────────────────
#  Main
# ─────────────────────────────────────────────

def main():
    # 1. Read curl from user
    curl_raw = read_curl_from_stdin()

    if not curl_raw.strip():
        print("No curl command provided. Exiting.")
        sys.exit(1)

    # 2. Parse curl
    print("\nParsing curl command...", end=" ", flush=True)
    joined   = join_continuation_lines(curl_raw)
    unescaped = unescape_cmd(joined)

    try:
        url, headers, body, method = parse_curl(unescaped)
    except Exception as e:
        print(f"\nFailed to parse curl: {e}")
        sys.exit(1)

    if not url:
        print("\nCould not find a URL in the curl command. Exiting.")
        sys.exit(1)

    print("OK")
    print(f"  URL    : {url}")
    print(f"  Method : {method}")
    print(f"  Headers: {len(headers)} found")

    # 3. Ask for n and delay
    print()
    n     = ask_int("Number of spins (n): ")
    delay = ask_float("Delay between spins in seconds [default 0, press Enter]: ", default=0.0)

    print()
    print(f"Starting {n} spin(s) | Delay: {delay}s | URL: {url}")
    print("=" * 60)

    success = 0
    failed  = 0
    stopped_at = n

    for i in range(1, n + 1):
        result = do_spin(i, url, headers, body, method)

        if result == "success":
            success += 1
        elif result == "no_score":
            stopped_at = i
            break
        else:
            failed += 1

        if delay > 0 and i < n:
            time.sleep(delay)

    print("=" * 60)
    print(f"Done! ✓ Success: {success}  ✗ Failed: {failed}  (out of {stopped_at} attempts)")


if __name__ == "__main__":
    main()
