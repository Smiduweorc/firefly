#!/usr/bin/env bash
#
# Runs lint and tests, bumps the version in package.json, regenerates CHANGELOG.md
# from the commit history, commits, and creates an annotated tag whose message
# is the changelog for the new version.
#
# Usage: ./release.sh v[X.Y.Z]
#   e.g. ./release.sh v1.2.0
#
# Env: RELEASE_BRANCH    branch releases must be cut from (default: master)
#
# Afterwards, push with: git push && git push --tags

set -euo pipefail

RELEASE_BRANCH="${RELEASE_BRANCH:-master}"

if [ -z "${1:-}" ]; then
	echo "Please provide a tag."
	echo "Usage: ./release.sh v[X.Y.Z]"
	exit 1
fi

tag="$1"
version="${tag#v}"

if ! [[ "$tag" =~ ^v[0-9]+\.[0-9]+\.[0-9]+(-[0-9A-Za-z.-]+)?$ ]]; then
	echo "Error: tag must be of the form v[X.Y.Z] (got '$tag')."
	exit 1
fi

branch="$(git rev-parse --abbrev-ref HEAD)"
if [ "$branch" != "$RELEASE_BRANCH" ]; then
	echo "Error: must release from '$RELEASE_BRANCH' (on '$branch')."
	exit 1
fi

# Refuse to release from a dirty tree so the version bump is the only change.
if [ -n "$(git status --porcelain)" ]; then
	echo "Error: working tree is not clean. Commit or stash changes first."
	exit 1
fi

if git rev-parse "$tag" >/dev/null 2>&1; then
	echo "Error: tag '$tag' already exists."
	exit 1
fi

echo "Preparing $tag..."

bun run lint
bun run typecheck
bun run test

# This script owns the commit and tag, so bun must not create its own.
bun pm version "$version" --no-git-tag-version --allow-same-version >/dev/null

bunx git-cliff --config cliff.toml --tag "$tag" --output CHANGELOG.md

git add package.json CHANGELOG.md
if [ -f bun.lock ]; then
	git add bun.lock
fi
git commit -m "chore(release): prepare for $tag"

# The release commit itself is skipped by the cliff.toml commit parsers, so
# --unreleased yields exactly the commits going into this tag.
export GIT_CLIFF_TEMPLATE="\
	{% for group, commits in commits | group_by(attribute=\"group\") %}
	{{ group | upper_first }}\
	{% for commit in commits %}
		- {% if commit.breaking %}(breaking) {% endif %}{{ commit.message | upper_first }} ({{ commit.id | truncate(length=7, end=\"\") }})\
	{% endfor %}
	{% endfor %}"
changelog="$(bunx git-cliff --config cliff.toml --unreleased --strip all)"
git tag -a "$tag" -m "Release $tag" -m "$changelog"

echo "Tagged $tag. Push with: git push && git push --tags"
# The template ships publish.yml commented out, so look for a live trigger.
if grep -qs '^on:' .github/workflows/publish.yml; then
	echo "Then stage it: gh workflow run publish.yml -f tag=$tag, and approve on npmjs.com with 2FA"
fi
