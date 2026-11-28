# debAI-bc-250

AMD BC-250 on **Debian 13 stable** with the SkillFishOS fixes (40 CU, 8-core
unlock, GPU governor), without SkillFishOS's Debian sid base. Repo:
https://github.com/cyryllo/debAI-bc-250 (branch `main`).

**Read `docs/STATUS.pl.md` first**: findings, decisions, what is verified and
what is not, next steps. Update it when any of that changes.

- The user writes Polish; answer in Polish.
- This laptop (Ryzen 8700G, Debian 13) is NOT a BC-250: build and simulate
  here, hardware tests only on the board via the user.
- Upstream source: MTSistemi/SkillFishOS @ `fafa656`, read-only copy in
  `~/Projekty/debai-250-trixie` (`kernel-build/`, `system/usr/local/bin/`,
  `packages/skillfish-vf-governor/`, `apps/control-center/`, `iso/`,
  `docs/OPTIMIZATIONS.md`). Don't edit it; copy what we need here and say
  where it came from. `kernel/patches/` is such a copy — keep it verbatim.
- Kernel build work dir (outside the repo): `~/debai-250-kernel-build`.
- Install path for users is apt only: `packaging/build.sh` (debs, docker),
  `apt-repo/publish.sh` (flat repo in the GitHub release `apt`). Signing key
  (private, no passphrase) in `~/.local/share/debai-apt/gnupg`; never commit
  it. Build output: `~/debai-250-build/{debs,repo}`.
- Docs come in pairs: Polish (`README.md`, `docs/INSTALACJA.md`,
  `docs/NARZEDZIA.md`) and English (`README.en.md`, `docs/INSTALL.en.md`,
  `docs/TOOLS.en.md`); change both. Screenshots only real ones, labelled if
  not from a BC-250 (`docs/img/README.md`).
- Never push, force-push or publish the `apt` release without asking.
