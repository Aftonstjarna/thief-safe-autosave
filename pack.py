#!/usr/bin/env python3
"""Pack src/ into a .kpf archive (and optionally install into the game folder)."""

import argparse
import shutil
import zipfile
from pathlib import Path

MOD_NAME = 'safe_autosave'
README_NAME = 'safe_autosave-README.txt'


def build_kpf(repo_root: Path, output_path: Path) -> Path:
    src_dir = repo_root / "src"
    if not src_dir.is_dir():
        raise FileNotFoundError(f"Missing src/ directory at {src_dir}")

    output_path.parent.mkdir(parents=True, exist_ok=True)
    files = sorted(p for p in src_dir.rglob("*") if p.is_file())
    with zipfile.ZipFile(output_path, "w", compression=zipfile.ZIP_STORED) as zf:
        for file_path in files:
            arcname = file_path.relative_to(src_dir).as_posix()
            zf.write(file_path, arcname)
    return output_path


def install_to_game(repo_root: Path, kpf_path: Path, game_dir: Path) -> None:
    mods_dir = game_dir / "mods"
    mods_dir.mkdir(parents=True, exist_ok=True)
    shutil.copy2(kpf_path, mods_dir / f"{MOD_NAME}.kpf")

    readme_path = repo_root / "README.txt"
    if readme_path.is_file():
        shutil.copy2(readme_path, mods_dir / README_NAME)

    local_dir = repo_root / "local"
    if local_dir.is_dir():
        for src_file in sorted(p for p in local_dir.rglob("*") if p.is_file()):
            rel = src_file.relative_to(local_dir)
            dest = game_dir / "local" / rel
            dest.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(src_file, dest)


def main() -> None:
    repo_root = Path(__file__).resolve().parent
    parser = argparse.ArgumentParser(description=f"Build {MOD_NAME}.kpf from src/")
    parser.add_argument(
        "--output",
        type=Path,
        default=repo_root / "dist" / f"{MOD_NAME}.kpf",
        help="Output .kpf path (default: dist/<mod>.kpf)",
    )
    parser.add_argument(
        "--install",
        type=Path,
        default=None,
        help="Optional Thief game directory to copy the built .kpf, README, and local/ files into",
    )
    args = parser.parse_args()

    out = build_kpf(repo_root, args.output.resolve())
    print(f"Built {out}")

    if args.install is not None:
        install_to_game(repo_root, out, args.install.resolve())
        print(f"Installed {MOD_NAME} into {args.install.resolve()}")


if __name__ == "__main__":
    main()
