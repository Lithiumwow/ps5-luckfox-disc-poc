# upstream.lock.json

| Field | Meaning |
|--------|---------|
| `track` | `latest` = use GitHub **latest release** tag; `pinned` = use `tag` only (set `track` to pin in script if needed). |
| `tag` | Last resolved / committed release tag. |
| `dest` | Repo-relative path for the binary (stable name; content updates when upstream releases). |
| `sha256` | Filled by sync script after download. |
| `size` | Byte size of `dest`. |

Bundled **fix-disc-drive.py** comes from PS5-Tools / this fork — not auto-synced here.