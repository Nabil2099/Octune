# Octune Backend Deployment

## Vercel

From the repository root, link the backend to the Vercel project and deploy:

```bash
cd backend
vercel link --project octune-api
vercel --prod
```

The FastAPI preset serves `main.py` and routes requests to its `app` instance.
Use `GET /health` for liveness and `GET /health/details` for diagnostics.
The first recommendation request per instance loads the embedding model into
`/tmp/fastembed`. Subsequent requests on that instance reuse the loaded model.

## Docker

### Build locally

```bash
cd backend
docker build -t octune-backend .
docker run --rm -p 8000:8000 octune-backend
```

### Test locally

```bash
curl http://127.0.0.1:8000/health
curl http://127.0.0.1:8000/docs
```

Expected health response:

```json
{"status":"ok"}
```

### SnapDeploy settings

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

### Recommendation model cache

The embedding model downloads on the first recommendation request. The cache
defaults to `/tmp/fastembed` on Linux. Mount a writable volume and set
`FASTEMBED_CACHE_DIR` to its path to reuse the model across container restarts.

```bash
docker run --rm -p 8000:8000 \
  -v octune-fastembed:/models \
  -e FASTEMBED_CACHE_DIR=/models octune-backend
```
