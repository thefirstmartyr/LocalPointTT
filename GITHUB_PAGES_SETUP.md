# GitHub Pages Setup (Flutter Web)

This project is configured to follow the workflow from:
https://codewithandrea.com/articles/flutter-web-github-pages/

## 1. Create a deployment repo on GitHub

Create an empty GitHub repository that will host your built web files.

Example:
- Source repo: `local_point_tt` (this repo)
- Deploy repo: `local_point_tt_web` (new empty repo)

## 2. Update `Makefile`

Open `Makefile` and set:

- `GITHUB_USER` to your GitHub username.

The deploy target uses:
- `OUTPUT` as the deploy repo name
- `--base-href /<OUTPUT>/` for proper asset loading on GitHub Pages

## 3. Run deploy

From project root:

```bash
make deploy OUTPUT=<deploy_repo_name>
```

Example:

```bash
make deploy OUTPUT=local_point_tt_web
```

This command will:
- clean and fetch packages
- build web output with the correct base href
- force-push `build/web` contents to the deploy repo `main` branch

## 4. Enable GitHub Pages in the deploy repo

In the deploy repo on GitHub:
- Go to `Settings` -> `Pages`
- Source: `Deploy from a branch`
- Branch: `main` and `/ (root)`
- Save

Your app URL will be:

```text
https://<github-username>.github.io/<deploy_repo_name>/
```

## Notes

- If your deploy repo is private, GitHub Pages may require a paid GitHub plan.
- Re-run the same `make deploy OUTPUT=...` command whenever you want to publish updates.
