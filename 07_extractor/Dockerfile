FROM python:3.12-slim
RUN pip install --no-cache-dir psycopg2-binary pymongo
WORKDIR /app
COPY extractor.py .
CMD ["python", "-u", "extractor.py"]
