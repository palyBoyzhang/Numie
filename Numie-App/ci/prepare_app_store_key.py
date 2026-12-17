"""Prepare the CI API key without logging its contents."""
import base64
import os
import pathlib
import shlex


def prepare_key(encoded, directory, bash_env):
    key = base64.b64decode(encoded, validate=True)
    if b"-----BEGIN PRIVATE KEY-----" not in key or b"-----END PRIVATE KEY-----" not in key:
        raise ValueError("ASC_KEY_CONTENT_BASE64 must contain the Base64-encoded .p8 file")
    directory.mkdir(mode=0o700, exist_ok=True)
    path = directory / "AuthKey.p8"
    descriptor = os.open(path, os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600)
    with os.fdopen(descriptor, "wb") as handle:
        handle.write(key)
    path.chmod(0o600)
    with open(bash_env, "a") as handle:
        handle.write("export ASC_KEY_FILEPATH=" + shlex.quote(str(path)) + "\n")
    return path


if __name__ == "__main__":
    encoded = os.environ.get("ASC_KEY_CONTENT_BASE64", "").strip()
    if encoded:
        prepare_key(encoded, pathlib.Path.home() / ".numie-ci", os.environ["BASH_ENV"])
        print("App Store Connect API key file prepared (contents hidden)")
