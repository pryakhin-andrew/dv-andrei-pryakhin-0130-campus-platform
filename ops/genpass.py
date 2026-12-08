"""Generates a password that satisfies the variant policy: >= 12 chars, upper, lower, digit, symbol."""

import secrets
import string
import sys

SYMBOLS = "!@%^*-_=+"
ALPHABET = string.ascii_letters + string.digits + SYMBOLS


def generate(length: int = 24) -> str:
    while True:
        password = "".join(secrets.choice(ALPHABET) for _ in range(length))
        if (
            any(c.islower() for c in password)
            and any(c.isupper() for c in password)
            and any(c.isdigit() for c in password)
            and any(c in SYMBOLS for c in password)
        ):
            return password


if __name__ == "__main__":
    print(generate(int(sys.argv[1]) if len(sys.argv) > 1 else 24))
