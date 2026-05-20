---
name: Bug report
about: Something isn't working as expected
labels: bug
---

**Describe the bug**
A clear, concise description.

**Environment**
- Host OS / distro:
- Docker version (`docker version`):
- Docker Compose version (`docker compose version`):
- Image: built locally / pulled from ghcr.io (tag: ____)
- Networking: `network_mode: host` / bridge with ports / other
- SERVER_PASSWORD set: yes / no

**Steps to reproduce**
1. ...
2. ...
3. ...

**Expected behavior**

**Actual behavior**

**Logs**
Paste the relevant portion of container logs and the UE5 log:

```
# docker compose logs --tail=200
```

```
# docker exec windrose tail -n 200 /home/steam/windrose/R5/Saved/Logs/R5.log
```

**Additional context**
Anything else that might help (firewall, VPN, UPnP status, host resource limits, etc.).
