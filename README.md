# Paperless Uploader

Automatically watches an `upload/` directory and uploads new files to a [Paperless-ngx](https://docs.paperless-ngx.com/) instance, deleting each file after a successful upload. Designed to run as a `systemd` service (including on Synology DSM).

## Setup

1. Create your credentials file from the template:
   ```bash
   cp credentials.env.example credentials.env
   chmod 600 credentials.env
   ```
   Edit `credentials.env` and set `PAPERLESS_URL`, `PAPERLESS_TOKEN`, and optionally `CF_ACCESS_CLIENT_ID` / `CF_ACCESS_CLIENT_SECRET` if your instance sits behind Cloudflare Access.

2. Ensure the `upload/` directory exists and the scripts are executable:
   ```bash
   mkdir -p upload
   chmod +x monitorUpload.sh upload.sh
   ```

3. Install and enable the `systemd` service (adjust `ExecStart` in `paperless-upload.service` if your installation path differs from `/volume1/Documents/paperless`):
   ```bash
   sudo cp paperless-upload.service /etc/systemd/system/
   sudo systemctl daemon-reload
   sudo systemctl enable --now paperless-upload.service
   ```

4. Check logs:
   ```bash
   journalctl -u paperless-upload.service -f
   ```

## Notes

- Synology `@eaDir` directories and hidden dotfiles (e.g. `.DS_Store`) are automatically ignored.
- Before uploading, `upload.sh` waits until the file is no longer open using `lsof` (checking Synology's `DiagnosisTool` path first, then `PATH`), falling back to checking file size stability if `lsof` is unavailable.
- Files that fail to upload are left in `upload/` and retried on the next polling cycle.
