FROM python:3.13-slim
WORKDIR /app
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt
COPY main.py social.py rules.py store.py economy.py admin.py catalogue.json blocked_words.txt ./
RUN useradd --system --uid 10001 afterhours && mkdir /data && chown afterhours /data
USER afterhours
VOLUME /data
ENV AFTERHOURS_DB=/data/afterhours.sqlite3 AFTERHOURS_HOST=0.0.0.0 AFTERHOURS_PORT=8765 PYTHONUNBUFFERED=1
EXPOSE 8765
HEALTHCHECK --interval=30s --timeout=4s CMD ["python", "-c", "import os,urllib.request as r; r.urlopen('http://127.0.0.1:'+os.environ['AFTERHOURS_PORT']+'/healthz', timeout=3)"]
CMD ["python", "main.py"]
