# Contributing

Thanks for your interest in improving this project.

## Reporting bugs

File an [issue](https://github.com/systematiq-one/windrose-server/issues) with:

- Host OS, Docker version (`docker version`)
- Full container logs (`docker compose logs > windrose.log`)
- Whether anonymous SteamCMD install succeeded
- The contents of `R5/Saved/Logs/R5.log` around the failure

## Local development

```bash
git clone https://github.com/systematiq-one/windrose-server.git
cd windrose-server
cp .env.example .env
docker compose build
docker compose up -d
docker compose logs -f
```

The container's own log is far more detailed than stdout:

```bash
docker exec windrose tail -f /home/steam/windrose/R5/Saved/Logs/R5.log
```

## Pull requests

- Keep changes focused; one feature or fix per PR.
- Update `README.md` if user-facing behavior changes.
- Run `docker build .` locally before submitting — CI will run the same check.
- For Dockerfile changes, mention tested Wine / Ubuntu / SteamCMD versions in the PR description.

## Scope

This repo's purpose is narrow: ship a reliable, hands-off Docker container for the Windrose dedicated server. Features that belong here:

- Wine / SteamCMD / entrypoint reliability improvements
- Config surface for legitimate server knobs Windrose exposes
- Docs and troubleshooting for common host setups

Out of scope:

- Game mods, trainers, or anything altering gameplay
- Support for unofficial forks of Windrose
- Kubernetes / Helm charts (a separate project if there's demand)
