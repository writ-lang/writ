# Contributing to ***Writ***

Bug reports, questions and patches are welcome. For anything bigger than a
fix, open an issue first, so we agree on the shape before the code exists.

## Before your first pull request: sign the CLA

Contributions are accepted under the Contributor License Agreement in
[CLA.md](CLA.md). Open a pull request and a bot comments with a link. Signing
is one click and covers everything you contribute from then on.

What it means:

- You keep the copyright in what you write.
- You grant the project's owner a licence to ship your patch under the current
  licence, and to change that licence later without asking every past
  contributor.
- It is not a copyright assignment. It gives nobody rights to your other work,
  and you can still use your contribution anywhere else.
- If your employer owns what you write at work, you need their sign-off
  (section 4).

## Sending a patch

- Work on a branch; one concern per pull request.
- Run `make test` and `make lint` before you open it.
- New source files need the two-line header every other file carries: a
  copyright line and an `SPDX-License-Identifier`. Copy them from a neighbour.
- Write the commit message for someone reading it in a year: what changed, and
  why.

## Releasing

The version lives in one place: `(version …)` in `dune-project`. The tag only
starts the release workflows. Bump first, then tag:

```sh
$EDITOR dune-project                       # (version 0.5.0)
make build                                 # regenerates writ.opam
sh scripts/check-versions.sh               # the plugin's copies must agree
git commit -am "writ 0.5.0"
sh scripts/check-release-tag.sh v0.5.0
git tag -a v0.5.0 -m "what this release is for, in one line"
git push origin main v0.5.0
```

The tag builds and tests the tarballs (x86_64, aarch64), publishes them as a
GitHub release, and pushes the image to `ghcr.io/writ-lang/writ`.
