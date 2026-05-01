# Octune Backend Docker Deployment

## Build locally

```bash
cd backend
docker build -t octune-backend .
docker run --rm -p 8000:8000 octune-backend
```

## Test locally

```bash
curl http://127.0.0.1:8000/
curl http://127.0.0.1:8000/docs
```

Expected health response:

```json
{"status":"ok","service":"octune-api"}
```

## SnapDeploy settings

Use these settings:

```txt
Repository: Nabil2099/Octune
Branch: main
Root Directory: /backend or backend
Dockerfile Path: Dockerfile
Build Context: .
Port: 8000
Start Command: leave empty
```

If the deployed URL shows `Welcome to nginx`, the wrong image/template was deployed. Recreate the container using this Dockerfile.

## YouTube bot-check cookies

If `/stream` returns a message like `Sign in to confirm you're not a bot`,
YouTube is challenging the deployed server IP. Export YouTube cookies in
Netscape `cookies.txt` format, base64-encode the file, and set this SnapDeploy
environment variable:

```txt
YTDLP_COOKIES_B64=<base64 cookies.txt content>
```

You can also mount/provide a cookie file path and set:

```txt
YTDLP_COOKIE_FILE=/path/to/cookies.txt
```

Do not commit cookie files to the repository.
