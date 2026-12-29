"""Updates without anybody opening the Store: the recovery stick, Homebrew itself, and its screen that is open or runs unseen. See part_background.py."""
import part_background


def run(certs):
    part_background.run(certs, "backself")
