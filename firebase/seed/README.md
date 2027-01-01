# Sample Firestore Seeding

Seeds `store_config/public`, `public_stock_meta/current`, and `public_stock_chunks/chunk_0` from `sample_data.json` for testing the customer website (`web/`).

## Usage

Install dependencies once:
```bash
cd firebase/seed && npm install
```

Run against the live Firebase project (using a service account key or OAuth access token):
```bash
GOOGLE_APPLICATION_CREDENTIALS=/path/to/service-account.json node firebase/seed/seed_sample.mjs
```
Or with a short-lived OAuth2 access token (`gcloud auth print-access-token`):
```bash
FIRESTORE_ACCESS_TOKEN="$(gcloud auth print-access-token)" node firebase/seed/seed_sample.mjs
```
Or against the local Firestore Emulator:
```bash
FIRESTORE_EMULATOR_HOST=127.0.0.1:8080 node firebase/seed/seed_sample.mjs
```

> Never commit service-account JSON keys or tokens to Git.

