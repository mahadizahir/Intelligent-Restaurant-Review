# Intelligent Restaurant Review

Aspect-based sentiment analysis for restaurant reviews — a Flutter app for customers and
restaurant owners, backed by a Flask service that scores reviews per aspect (food, service,
price, cleanliness) and generates AI summaries.

Built as a final-year capstone project.

## The idea

A single "positive / negative" score hides what a reviewer actually said. This system
scores each aspect separately, so a mixed review like *"makanan sedap tapi service lambat"*
returns `food = positive, service = negative` instead of averaging the two into noise.

## How it works

```
reviews dataset (~30k rows)
   │  clean_dataset.py — cleaning, normalisation, labelling
   ▼
cleaned_reviews_labeled.csv (~6k labelled rows)
   │  train_model.py — TF-IDF + Logistic Regression → joblib
   ▼
sentiment_model.pkl + vectorizer.pkl
   │  flask_api.py — /predict + /groq/summary
   ▼
Flutter app ──▶ MySQL (my_restaurant_clean)
```

- **`clean_dataset.py`** — cleans the raw export, drops unusable rows (including neutral
  labels), writes the labelled training set.
- **`train_model.py`** — TF-IDF vectoriser + Logistic Regression, train/test split,
  `classification_report`, joblib export.
- **`aspect_analyzer.py`** — clause-level aspect extraction: each clause is scanned for
  aspect keywords, and only the detected aspect gets scored (aspect vocab lives in
  `_ASPECT_KEYWORDS`).
- **`flask_api.py`** — loads the model once at startup and serves prediction plus
  LLM-generated review summaries.
- **Flutter app** — customer browse/review flow and an owner dashboard, with MySQL for
  accounts, restaurants, menus and reviews.

## API

| Method | Endpoint | Purpose |
|---|---|---|
| GET | `/` | Health check |
| POST | `/predict` | Aspect-based sentiment for a review |
| GET | `/test_db` | Database connectivity check |
| POST | `/login` | Account login |
| GET | `/restaurants` | Restaurant list |
| GET | `/menu_items` | Menu items for a restaurant |
| GET | `/reviews/<restaurant_id>` | Reviews for a restaurant |
| POST | `/add_review` | Submit a review (scored on write) |
| GET | `/restaurant_rating/<restaurant_id>` | Aggregated aspect ratings |
| GET | `/uploads/<filename>` | Served menu images |
| POST | `/groq/summary` | LLM summary of a restaurant's reviews |

## Data

| File | Rows | What it is |
|---|---|---|
| `IRR-with-sentiment-score.csv` | ~30k | Raw review export with sentiment scores |
| `cleaned_reviews_labeled.csv` | ~6k | Cleaned, labelled training set |
| `restaurantdatasetenglish.csv` | — | English dataset used for training/testing |

## Running it

**Model + API**

```bash
pip install -r requirements.txt
python train_model.py          # regenerates the .pkl artifacts

# create groq.env with GROQ_API_KEY=...   (git-ignored)
python flask_api.py            # http://127.0.0.1:5000
```

**Flutter app**

```bash
flutter pub get
flutter run
```

**Database** — MySQL schema `my_restaurant_clean`; connection details in `lib/db_connect.py`.
Import the SQL dump before starting the app.

## Structure

```
lib/                     Flutter app
  screens/auth/          login, register
  screens/customer/      restaurant browse + detail
  screens/owner/         owner dashboard
  widgets/               review analytics, sentiment word cloud, role toggle
  data/                  app state, aspect analysis helpers, DB bridge
flask_api.py             prediction, CRUD and summary endpoints
aspect_analyzer.py       clause-level aspect sentiment
train_model.py           model training
clean_dataset.py         dataset cleaning and labelling
```

## Stack

Python · Flask · scikit-learn (TF-IDF, Logistic Regression) · joblib · Groq API ·
Flutter/Dart · MySQL

## Notes

- `groq.env` is git-ignored; create your own with a Groq API key.
- Uploaded menu images live in `uploads/` at runtime.
